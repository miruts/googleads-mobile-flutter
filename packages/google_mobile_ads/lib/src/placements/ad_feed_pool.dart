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

import 'package:flutter/material.dart';

import '../ad_containers.dart';
import '../ad_listeners.dart';
import '../diagnostics/ad_debug_overlay.dart';
import '../diagnostics/ad_exceptions.dart';
import '../diagnostics/ad_format.dart';
import '../dx/ad_results.dart';
import '../dx/async_ad_extensions.dart';
import '../dx/declarative_widgets.dart';
import '../dx/native_ad_style.dart';
import '../nativetemplates/native_template_style.dart';
import '../nativetemplates/template_type.dart';

/// Supported inline ad formats for [AdFeedPool].
enum AdFeedSlotType {
  /// Inline adaptive [BannerAd].
  inlineBanner,

  /// Styled cross-platform [NativeAd] template.
  nativeTemplate,
}

class _PooledAdEntry {
  _PooledAdEntry({
    required this.ad,
    required this.height,
    required this.width,
    required this.latency,
  });

  final AdWithView ad;
  double height;
  double width;
  Duration latency;
  bool isLoaded = false;
  bool isDisposed = false;
  int? leasedBySlot;
  DateTime lastReleasedAt = DateTime.now();
}

/// Bounded pool of inline banner or native template ads for smooth `ListView` recycling.
///
/// Guarantees a single [AdWithView] is never mounted in two [AdWidget]s at once,
/// eliminating `"This AdWidget is already in the Widget tree"` crashes while capping
/// native PlatformView memory to [maxActiveAds].
class AdFeedPool extends ChangeNotifier {
  /// Creates an [AdFeedPool].
  AdFeedPool({
    required this.adUnitId,
    this.type = AdFeedSlotType.nativeTemplate,
    this.template = TemplateType.compactRow,
    this.nativeTemplateStyle,
    this.nativeAdOptions,
    this.request = const AdRequest(),
    this.maxActiveAds = 4,
    this.inlineBannerMaxHeight,
    this.useTestIdsInDebug = false,
    this.onPaid,
    this.onFailed,
  }) : assert(maxActiveAds > 0);

  /// String ad unit ID or [AdUnitId].
  final Object adUnitId;

  /// Inline format managed by this pool.
  final AdFeedSlotType type;

  /// Native template used when [type] is [AdFeedSlotType.nativeTemplate].
  final TemplateType template;

  /// Optional explicit [NativeTemplateStyle]; defaults to theme-derived style.
  final NativeTemplateStyle? nativeTemplateStyle;

  /// Optional [NativeAdOptions] for native template ads.
  final NativeAdOptions? nativeAdOptions;

  /// Targeting request options.
  final AdRequest request;

  /// Maximum live native ads retained simultaneously in this pool.
  final int maxActiveAds;

  /// Optional maximum height when [type] is [AdFeedSlotType.inlineBanner].
  final int? inlineBannerMaxHeight;

  /// Substitutes official Google test IDs automatically in debug mode.
  final bool useTestIdsInDebug;

  /// Invoked when any pooled ad records revenue.
  final void Function(AdPaidValue value)? onPaid;

  /// Invoked when any pooled ad fails to load.
  final void Function(AdLoadException error)? onFailed;

  final List<_PooledAdEntry> _entries = <_PooledAdEntry>[];
  final Map<int, _PooledAdEntry> _slotAssignments = <int, _PooledAdEntry>{};
  bool _disposed = false;

  /// Number of live ad instances currently owned by the pool.
  int get activeAdCount => _entries.length;

  /// Number of pooled ads currently mounted in visible [AdFeedSlot] widgets.
  int get leasedAdCount => _slotAssignments.length;

  /// Resolved unit ID for the configured format.
  String get resolvedAdUnitId => resolveAdUnitIdInput(
    adUnitId,
    format: type == AdFeedSlotType.inlineBanner
        ? AdFormat.inlineBanner
        : AdFormat.native,
    useTestIdsInDebug: useTestIdsInDebug,
  );

  /// Acquires an ad entry for [slotIndex], reusing an idle pooled ad or loading a new one.
  _PooledAdEntry? _acquire({
    required int slotIndex,
    required double width,
    required BuildContext context,
  }) {
    if (_disposed) return null;

    final _PooledAdEntry? existing = _slotAssignments[slotIndex];
    if (existing != null && !existing.isDisposed) {
      return existing;
    }

    // Reuse an already-loaded, unmounted entry if available.
    _PooledAdEntry? recyclable;
    for (final _PooledAdEntry entry in _entries) {
      if (entry.leasedBySlot == null && entry.isLoaded && !entry.isDisposed) {
        if (recyclable == null ||
            entry.lastReleasedAt.isBefore(recyclable.lastReleasedAt)) {
          recyclable = entry;
        }
      }
    }
    if (recyclable != null) {
      recyclable.leasedBySlot = slotIndex;
      _slotAssignments[slotIndex] = recyclable;
      return recyclable;
    }

    // Evict oldest unmounted entry if pool reached maxActiveAds.
    if (_entries.length >= maxActiveAds) {
      _PooledAdEntry? evictCandidate;
      for (final _PooledAdEntry entry in _entries) {
        if (entry.leasedBySlot == null) {
          if (evictCandidate == null ||
              entry.lastReleasedAt.isBefore(evictCandidate.lastReleasedAt)) {
            evictCandidate = entry;
          }
        }
      }
      if (evictCandidate == null) {
        // All slots are actively mounted in viewport; wait for one to unmount.
        return null;
      }
      _evictEntry(evictCandidate);
    }

    final _PooledAdEntry created = _createAndLoadEntry(
      slotIndex: slotIndex,
      width: width,
      context: context,
    );
    _entries.add(created);
    _slotAssignments[slotIndex] = created;
    return created;
  }

  /// Releases the lease held by [slotIndex] so the ad can be recycled by other slots.
  void _release(int slotIndex) {
    final _PooledAdEntry? entry = _slotAssignments.remove(slotIndex);
    if (entry != null && entry.leasedBySlot == slotIndex) {
      entry.leasedBySlot = null;
      entry.lastReleasedAt = DateTime.now();
    }
  }

  void _evictEntry(_PooledAdEntry entry) {
    _entries.remove(entry);
    entry.isDisposed = true;
    if (entry.leasedBySlot != null) {
      _slotAssignments.remove(entry.leasedBySlot);
      entry.leasedBySlot = null;
    }
    unawaited(entry.ad.dispose());
  }

  _PooledAdEntry _createAndLoadEntry({
    required int slotIndex,
    required double width,
    required BuildContext context,
  }) {
    final String unitId = resolvedAdUnitId;
    final Stopwatch stopwatch = Stopwatch()..start();
    late final _PooledAdEntry entry;

    if (type == AdFeedSlotType.inlineBanner) {
      final int intWidth = width.truncate().clamp(1, 4096);
      final InlineAdaptiveSize size = inlineBannerMaxHeight != null
          ? AdSize.getInlineAdaptiveBannerAdSize(
              intWidth,
              inlineBannerMaxHeight!,
            )
          : AdSize.getCurrentOrientationInlineAdaptiveBannerAdSize(intWidth);
      final BannerAd banner = BannerAd(
        adUnitId: unitId,
        size: size,
        request: request,
        listener: BannerAdListener(
          onAdLoaded: (Ad ad) async {
            stopwatch.stop();
            final BannerAd loadedBanner = ad as BannerAd;
            final AdSize? actualSize = await loadedBanner.getPlatformAdSize();
            if (_disposed || entry.isDisposed) {
              unawaited(loadedBanner.dispose());
              return;
            }
            entry.isLoaded = true;
            entry.latency = stopwatch.elapsed;
            if (actualSize != null && actualSize.height > 0) {
              entry.width = actualSize.width.toDouble();
              entry.height = actualSize.height.toDouble();
            }
            notifyListeners();
          },
          onAdFailedToLoad: (Ad ad, LoadAdError error) {
            stopwatch.stop();
            final AdLoadException ex = error.toAdException(
              adUnitId: unitId,
              format: AdFormat.inlineBanner,
              latency: stopwatch.elapsed,
            );
            _evictEntry(entry);
            onFailed?.call(ex);
            if (!_disposed) {
              notifyListeners();
            }
          },
          onPaidEvent: (
            Ad ad,
            double valueMicros,
            PrecisionType precision,
            String currencyCode,
          ) {
            onPaid?.call(
              AdPaidValue(
                valueMicros: valueMicros.round(),
                precision: precision,
                currencyCode: currencyCode,
                responseInfo: ad.responseInfo,
              ),
            );
          },
        ),
      );
      entry = _PooledAdEntry(
        ad: banner,
        width: intWidth.toDouble(),
        height: 100,
        latency: Duration.zero,
      )..leasedBySlot = slotIndex;
      unawaited(banner.load());
      return entry;
    }

    final NativeTemplateStyle style =
        nativeTemplateStyle ??
        NativeAdStyle.fromTheme(context, template: template);
    final NativeAdListener listener = NativeAdListener(
      onAdLoaded: (Ad ad) async {
        stopwatch.stop();
        final NativeAd native = ad as NativeAd;
        double? intrinsicHeight;
        try {
          intrinsicHeight = await native.getIntrinsicHeight(width);
        } catch (_) {
          intrinsicHeight = null;
        }
        if (_disposed || entry.isDisposed) {
          unawaited(native.dispose());
          return;
        }
        entry.isLoaded = true;
        entry.latency = stopwatch.elapsed;
        if (intrinsicHeight != null && intrinsicHeight > 0) {
          entry.height = intrinsicHeight;
        }
        notifyListeners();
      },
      onAdFailedToLoad: (Ad ad, LoadAdError error) {
        stopwatch.stop();
        final AdLoadException ex = error.toAdException(
          adUnitId: unitId,
          format: AdFormat.native,
          latency: stopwatch.elapsed,
        );
        _evictEntry(entry);
        onFailed?.call(ex);
        if (!_disposed) {
          notifyListeners();
        }
      },
      onPaidEvent: (
        Ad ad,
        double valueMicros,
        PrecisionType precision,
        String currencyCode,
      ) {
        onPaid?.call(
          AdPaidValue(
            valueMicros: valueMicros.round(),
            precision: precision,
            currencyCode: currencyCode,
            responseInfo: ad.responseInfo,
          ),
        );
      },
    );
    final NativeAd nativeAd = request is AdManagerAdRequest
        ? NativeAd.fromAdManagerRequest(
            adUnitId: unitId,
            listener: listener,
            adManagerRequest: request as AdManagerAdRequest,
            nativeAdOptions: nativeAdOptions,
            nativeTemplateStyle: style,
          )
        : NativeAd(
            adUnitId: unitId,
            listener: listener,
            request: request,
            nativeAdOptions: nativeAdOptions,
            nativeTemplateStyle: style,
          );
    entry = _PooledAdEntry(
      ad: nativeAd,
      width: width,
      height: NativeTemplateAdWidget.defaultHeightForTemplate(
        style.templateType,
      ),
      latency: Duration.zero,
    )..leasedBySlot = slotIndex;
    unawaited(nativeAd.load());
    return entry;
  }

  @override
  void dispose() {
    _disposed = true;
    for (final _PooledAdEntry entry in List<_PooledAdEntry>.of(_entries)) {
      entry.isDisposed = true;
      unawaited(entry.ad.dispose());
    }
    _entries.clear();
    _slotAssignments.clear();
    super.dispose();
  }
}

/// Feed item widget that safely leases and recycles a pooled ad from [AdFeedPool].
class AdFeedSlot extends StatefulWidget {
  /// Creates an [AdFeedSlot].
  const AdFeedSlot({
    super.key,
    required this.pool,
    required this.slotIndex,
    this.placeholder = const SizedBox.shrink(),
    this.showDebugOverlay = false,
  });

  /// Pool owning the bounded set of inline ads.
  final AdFeedPool pool;

  /// Unique index of this slot within the scrollable feed.
  final int slotIndex;

  /// Placeholder rendered while the leased ad is loading.
  final Widget placeholder;

  /// Displays [AdDebugOverlay] in `kDebugMode`.
  final bool showDebugOverlay;

  @override
  State<AdFeedSlot> createState() => _AdFeedSlotState();
}

class _AdFeedSlotState extends State<AdFeedSlot> {
  _PooledAdEntry? _entry;

  @override
  void initState() {
    super.initState();
    widget.pool.addListener(_onPoolUpdated);
  }

  @override
  void didUpdateWidget(AdFeedSlot oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.pool != widget.pool) {
      oldWidget.pool.removeListener(_onPoolUpdated);
      oldWidget.pool._release(oldWidget.slotIndex);
      _entry = null;
      widget.pool.addListener(_onPoolUpdated);
    } else if (oldWidget.slotIndex != widget.slotIndex) {
      oldWidget.pool._release(oldWidget.slotIndex);
      _entry = null;
    }
  }

  @override
  void dispose() {
    widget.pool.removeListener(_onPoolUpdated);
    widget.pool._release(widget.slotIndex);
    _entry = null;
    super.dispose();
  }

  void _onPoolUpdated() {
    if (mounted) {
      setState(() {});
    }
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints constraints) {
        final double width = constraints.hasBoundedWidth
            ? constraints.maxWidth
            : MediaQuery.sizeOf(context).width;
        if ((_entry == null || _entry!.isDisposed) && width > 0) {
          _entry = widget.pool._acquire(
            slotIndex: widget.slotIndex,
            width: width,
            context: context,
          );
        }

        final _PooledAdEntry? current = _entry;
        final Widget content =
            (current != null && current.isLoaded && !current.isDisposed)
            ? SizedBox(
                width: width.isFinite ? width : current.width,
                height: current.height,
                child: AdWidget(ad: current.ad),
              )
            : widget.placeholder;

        return AdDebugOverlay(
          enabled: widget.showDebugOverlay,
          format: widget.pool.type == AdFeedSlotType.inlineBanner
              ? AdFormat.inlineBanner
              : AdFormat.native,
          adUnitId: widget.pool.resolvedAdUnitId,
          latency: current?.latency,
          sizeLabel: (current != null && current.isLoaded)
              ? 'slot#${widget.slotIndex} • ${current.height.truncate()}dp'
              : null,
          responseInfo: current?.ad.responseInfo,
          child: content,
        );
      },
    );
  }
}
