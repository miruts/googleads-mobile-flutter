// Copyright 2026 Google LLC
//
// Licensed under the Apache License, Version 2.0 (the "License");
// you may not use this file except in compliance with the License.
// You may obtain a copy of the License at
//
// https://www.apache.org/licenses/LICENSE-2.0
//
// Unless required by applicable law or agreed to in writing, software
// distributed under the License is distributed on an "AS IS" BASIS,
// WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied.
// See the License for the specific language governing permissions and
// limitations under the License.

import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:google_mobile_ads_platform_interface/google_mobile_ads_platform_interface.dart';

import '../ad_unit_id.dart';
import '../diagnostics.dart';
import '../google_ads.dart';
import 'native_ad_style.dart';

class _PooledSlotEntry {
  _PooledSlotEntry(this.handle);

  final AdHandle handle;
  int? boundSlotIndex;
}

/// Bounded PlatformView pool for `ListView.builder` / `SliverList` feeds.
///
/// Caps live native PlatformViews to [maxActiveViews] (preventing OOM/jank)
/// and guarantees each handle is mounted in at most one [AdFeedSlot] at a time.
class AdFeedPool extends ChangeNotifier {
  AdFeedPool.native({
    required this.adUnitId,
    this.template = NativeAdTemplate.compactRow,
    this.style,
    this.request = const AdRequest(),
    this.nativeOptions = const NativeAdOptions(),
    this.maxActiveViews = 4,
  })  : format = AdFormat.native,
        inlineBannerMaxHeight = null;

  AdFeedPool.inlineBanner({
    required this.adUnitId,
    this.request = const AdRequest(),
    this.maxActiveViews = 4,
    this.inlineBannerMaxHeight,
  })  : format = AdFormat.banner,
        template = null,
        style = null,
        nativeOptions = const NativeAdOptions();

  final AdUnitId adUnitId;
  final AdFormat format;
  final NativeAdTemplate? template;
  final NativeAdStyle? style;
  final AdRequest request;
  final NativeAdOptions nativeOptions;
  final int maxActiveViews;
  final int? inlineBannerMaxHeight;

  final List<_PooledSlotEntry> _entries = <_PooledSlotEntry>[];
  final Map<int, _PooledSlotEntry> _slotAssignments = <int, _PooledSlotEntry>{};
  int _inFlightLoads = 0;
  bool _disposed = false;

  int get loadedCount => _entries.length;
  int get activeMountedSlots => _slotAssignments.length;

  /// Acquires an ad handle for [slotIndex], reusing an idle pooled handle or
  /// loading a fresh one while staying strictly within [maxActiveViews].
  AdHandle? acquireForSlot(
    int slotIndex, {
    required double width,
    NativeAdStyle? fallbackStyle,
  }) {
    if (_disposed) return null;

    final _PooledSlotEntry? existing = _slotAssignments[slotIndex];
    if (existing != null && !existing.handle.isDisposed) {
      return existing.handle;
    }

    for (final _PooledSlotEntry entry in _entries) {
      if (entry.boundSlotIndex == null && !entry.handle.isDisposed) {
        entry.boundSlotIndex = slotIndex;
        _slotAssignments[slotIndex] = entry;
        GoogleAds.instance.diagnostics.markAdMounted(
          entry.handle.instanceId,
          isMounted: true,
        );
        return entry.handle;
      }
    }

    if (_entries.length + _inFlightLoads < maxActiveViews) {
      unawaited(
        _loadNewEntry(
          slotIndex: slotIndex,
          width: width,
          effectiveStyle: style ?? fallbackStyle,
        ),
      );
    }
    return null;
  }

  /// Releases [slotIndex] so its underlying PlatformView can be recycled safely
  /// by another feed item without double-mounting.
  void releaseSlot(int slotIndex) {
    final _PooledSlotEntry? entry = _slotAssignments.remove(slotIndex);
    if (entry != null) {
      entry.boundSlotIndex = null;
      GoogleAds.instance.diagnostics.markAdMounted(
        entry.handle.instanceId,
        isMounted: false,
      );
    }
  }

  Future<void> _loadNewEntry({
    required int slotIndex,
    required double width,
    NativeAdStyle? effectiveStyle,
  }) async {
    _inFlightLoads++;
    try {
      await GoogleAds.instance.ensureReadyIfStarting();
      if (_disposed) return;

      final String unitId = GoogleAds.instance.resolveAdUnitId(
        adUnitId,
        format: format,
      );
      if (format == AdFormat.native) {
        final AdLoadResult<NativeAdHandle> result =
            await GoogleAdsPlatform.instance.loadNative(
          adUnitId: unitId,
          request: request,
          options: nativeOptions,
          template: template ?? NativeAdTemplate.compactRow,
          style: effectiveStyle?.toPlatformData(),
          initialWidth: width,
        );
        if (_disposed) {
          if (result case AdLoaded<NativeAdHandle>(:final NativeAdHandle ad)) {
            await ad.dispose();
          }
          return;
        }
        switch (result) {
          case AdLoaded<NativeAdHandle>(
              :final NativeAdHandle ad,
              :final ResponseInfo? responseInfo,
              :final Duration latency,
            ):
            _registerHandle(ad, slotIndex, responseInfo, latency);
          case AdLoadFailed<NativeAdHandle>(:final AdLoadException error):
            GoogleAds.instance.diagnostics.recordLoadFailure(error);
        }
      } else {
        final AdSize size =
            await GoogleAdsPlatform.instance.resolveInlineAdaptiveBannerSize(
          width: width.truncate(),
          maxHeight: inlineBannerMaxHeight,
        );
        final AdLoadResult<BannerAdHandle> result =
            await GoogleAdsPlatform.instance.loadBanner(
          adUnitId: unitId,
          sizes: <AdSize>[size],
          request: request,
        );
        if (_disposed) {
          if (result case AdLoaded<BannerAdHandle>(:final BannerAdHandle ad)) {
            await ad.dispose();
          }
          return;
        }
        switch (result) {
          case AdLoaded<BannerAdHandle>(
              :final BannerAdHandle ad,
              :final ResponseInfo? responseInfo,
              :final Duration latency,
            ):
            _registerHandle(ad, slotIndex, responseInfo, latency);
          case AdLoadFailed<BannerAdHandle>(:final AdLoadException error):
            GoogleAds.instance.diagnostics.recordLoadFailure(error);
        }
      }
    } finally {
      _inFlightLoads--;
    }
  }

  void _registerHandle(
    AdHandle ad,
    int slotIndex,
    ResponseInfo? responseInfo,
    Duration latency,
  ) {
    final _PooledSlotEntry entry = _PooledSlotEntry(ad);
    _entries.add(entry);
    if (!_slotAssignments.containsKey(slotIndex)) {
      entry.boundSlotIndex = slotIndex;
      _slotAssignments[slotIndex] = entry;
    }
    GoogleAds.instance.diagnostics.registerActiveAd(
      TrackedAdSnapshot(
        instanceId: ad.instanceId,
        adUnitId: ad.adUnitId,
        format: ad.format,
        createdAt: DateTime.now(),
        isMounted: entry.boundSlotIndex != null,
        winningAdapter: responseInfo?.loadedAdapterResponseInfo?.displayName,
        latencyMs: latency.inMilliseconds,
      ),
    );
    GoogleAds.instance.diagnostics.recordLoadSuccess(
      instanceId: ad.instanceId,
      adUnitId: ad.adUnitId,
      format: ad.format,
      latency: latency,
      responseInfo: responseInfo,
    );
    notifyListeners();
  }

  @override
  Future<void> dispose() async {
    if (_disposed) return;
    _disposed = true;
    _slotAssignments.clear();
    for (final _PooledSlotEntry entry in _entries) {
      GoogleAds.instance.diagnostics.unregisterActiveAd(entry.handle.instanceId);
      await entry.handle.dispose();
    }
    _entries.clear();
    super.dispose();
  }
}

/// Widget placed inside `ListView.builder` / `SliverList` backed by an [AdFeedPool].
class AdFeedSlot extends StatefulWidget {
  const AdFeedSlot({
    super.key,
    required this.pool,
    required this.slotIndex,
    this.placeholder = const SizedBox.shrink(),
  });

  final AdFeedPool pool;
  final int slotIndex;
  final Widget placeholder;

  @override
  State<AdFeedSlot> createState() => _AdFeedSlotState();
}

class _AdFeedSlotState extends State<AdFeedSlot> {
  @override
  void initState() {
    super.initState();
    widget.pool.addListener(_onPoolChanged);
  }

  @override
  void didUpdateWidget(covariant AdFeedSlot oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.pool != widget.pool) {
      oldWidget.pool.removeListener(_onPoolChanged);
      oldWidget.pool.releaseSlot(oldWidget.slotIndex);
      widget.pool.addListener(_onPoolChanged);
    } else if (oldWidget.slotIndex != widget.slotIndex) {
      widget.pool.releaseSlot(oldWidget.slotIndex);
    }
  }

  @override
  void dispose() {
    widget.pool.removeListener(_onPoolChanged);
    widget.pool.releaseSlot(widget.slotIndex);
    super.dispose();
  }

  void _onPoolChanged() {
    if (mounted) setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints constraints) {
        final double width = constraints.maxWidth.isFinite
            ? constraints.maxWidth
            : MediaQuery.sizeOf(context).width;
        final AdHandle? handle = widget.pool.acquireForSlot(
          widget.slotIndex,
          width: width,
          fallbackStyle: widget.pool.format == AdFormat.native
              ? NativeAdStyle.fromTheme(context)
              : null,
        );

        if (handle == null) {
          return widget.placeholder;
        }
        if (handle is NativeAdHandle) {
          return SizedBox(
            width: width,
            height: handle.intrinsicHeight ?? 120,
            child: handle.buildPlatformView(
              context,
              key: ValueKey<String>(handle.instanceId),
            ),
          );
        }
        if (handle is BannerAdHandle) {
          return SizedBox(
            width: handle.size.width > 0 ? handle.size.width.toDouble() : width,
            height: handle.size.height > 0 ? handle.size.height.toDouble() : 250,
            child: handle.buildPlatformView(
              context,
              key: ValueKey<String>(handle.instanceId),
            ),
          );
        }
        return widget.placeholder;
      },
    );
  }
}
