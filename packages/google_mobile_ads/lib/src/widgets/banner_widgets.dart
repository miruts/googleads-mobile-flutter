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
import 'ad_debug_overlay.dart';

/// Declarative, self-managing anchored adaptive banner widget.
///
/// Automatically computes the width via `LayoutBuilder`, resolves the native
/// large anchored adaptive size (synchronously on Frame 1 when Option 6
/// `SyncCapabilities` is available), cancels stale loads on orientation/width
/// changes, reserves space cleanly to avoid layout shift, and disposes native
/// resources on unmount.
class AnchoredBannerAd extends StatefulWidget {
  const AnchoredBannerAd({
    super.key,
    required this.adUnitId,
    this.request = const AdRequest(),
    this.orientation = AdOrientation.current,
    this.sizeOverride,
    this.reserveSpace = true,
    this.placeholder = const SizedBox.shrink(),
    this.onLoaded,
    this.onFailedToLoad,
    this.onImpression,
    this.onClicked,
    this.onPaid,
    this.onAppEvent,
  });

  final AdUnitId adUnitId;
  final AdRequest request;
  final AdOrientation orientation;
  final AdSize? sizeOverride;
  final bool reserveSpace;
  final Widget placeholder;
  final void Function(ResponseInfo? responseInfo, AdSize size)? onLoaded;
  final void Function(AdLoadException error)? onFailedToLoad;
  final void Function()? onImpression;
  final void Function()? onClicked;
  final void Function(AdValue value)? onPaid;
  final void Function(String name, String data)? onAppEvent;

  @override
  State<AnchoredBannerAd> createState() => _AnchoredBannerAdState();
}

class _AnchoredBannerAdState extends State<AnchoredBannerAd> {
  BannerAdHandle? _handle;
  StreamSubscription<AdLifecycleEvent>? _eventSub;
  AdSize? _reservedSize;
  int? _lastLoadedWidth;
  int _loadGeneration = 0;

  @override
  void didUpdateWidget(covariant AnchoredBannerAd oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.adUnitId != widget.adUnitId ||
        oldWidget.orientation != widget.orientation ||
        oldWidget.sizeOverride != widget.sizeOverride) {
      _lastLoadedWidth = null;
      _disposeCurrent();
    }
  }

  @override
  void dispose() {
    _loadGeneration++;
    _disposeCurrent();
    super.dispose();
  }

  void _disposeCurrent() {
    final BannerAdHandle? oldHandle = _handle;
    _handle = null;
    final StreamSubscription<AdLifecycleEvent>? oldSub = _eventSub;
    _eventSub = null;
    if (oldSub != null) {
      unawaited(oldSub.cancel());
    }
    if (oldHandle != null) {
      GoogleAds.instance.diagnostics.unregisterActiveAd(oldHandle.instanceId);
      unawaited(oldHandle.dispose());
    }
  }

  void _scheduleLoad(int width) {
    if (width <= 0 || _lastLoadedWidth == width) return;
    _lastLoadedWidth = width;
    final int generation = ++_loadGeneration;

    // Option 6 synchronous Frame-1 sizing fast-path when available.
    final SyncCapabilities? sync = GoogleAdsPlatform.instance.syncCapabilities;
    if (widget.sizeOverride != null) {
      _reservedSize = widget.sizeOverride;
    } else if (sync != null) {
      _reservedSize = sync.resolveLargeAnchoredAdaptiveBannerSizeSync(
        width: width,
        orientation: widget.orientation,
      );
    }

    unawaited(_loadForWidth(width, generation));
  }

  Future<void> _loadForWidth(int width, int generation) async {
    final AdSize resolvedSize = widget.sizeOverride ??
        _reservedSize ??
        await GoogleAdsPlatform.instance.resolveLargeAnchoredAdaptiveBannerSize(
          width: width,
          orientation: widget.orientation,
        );

    if (!mounted || generation != _loadGeneration) return;
    if (_reservedSize != resolvedSize) {
      setState(() {
        _reservedSize = resolvedSize;
      });
    }

    await GoogleAds.instance.ensureReadyIfStarting();
    if (!mounted || generation != _loadGeneration) return;

    final String unitId = GoogleAds.instance.resolveAdUnitId(
      widget.adUnitId,
      format: AdFormat.banner,
    );
    final AdLoadResult<BannerAdHandle> result =
        await GoogleAdsPlatform.instance.loadBanner(
      adUnitId: unitId,
      sizes: <AdSize>[resolvedSize],
      request: widget.request,
    );

    if (!mounted || generation != _loadGeneration) {
      if (result case AdLoaded<BannerAdHandle>(:final BannerAdHandle ad)) {
        unawaited(ad.dispose());
      }
      return;
    }

    switch (result) {
      case AdLoaded<BannerAdHandle>(
          :final BannerAdHandle ad,
          :final ResponseInfo? responseInfo,
          :final Duration latency,
        ):
        _disposeCurrent();
        _handle = ad;
        _reservedSize = ad.size;
        GoogleAds.instance.diagnostics.registerActiveAd(
          TrackedAdSnapshot(
            instanceId: ad.instanceId,
            adUnitId: unitId,
            format: AdFormat.banner,
            createdAt: DateTime.now(),
            isMounted: true,
            winningAdapter:
                responseInfo?.loadedAdapterResponseInfo?.displayName,
            latencyMs: latency.inMilliseconds,
          ),
        );
        GoogleAds.instance.diagnostics.recordLoadSuccess(
          instanceId: ad.instanceId,
          adUnitId: unitId,
          format: AdFormat.banner,
          latency: latency,
          responseInfo: responseInfo,
        );
        _eventSub = ad.events.listen((AdLifecycleEvent event) {
          switch (event) {
            case AdImpressionEvent():
              widget.onImpression?.call();
            case AdClickedEvent():
              widget.onClicked?.call();
            case AdPaidEvent(:final AdValue value):
              GoogleAds.instance.diagnostics.recordPaid(
                adUnitId: unitId,
                format: AdFormat.banner,
                value: value,
                responseInfo: responseInfo,
              );
              widget.onPaid?.call(value);
            case AdAppEvent(:final String name, :final String data):
              widget.onAppEvent?.call(name, data);
            default:
              break;
          }
        });
        AdDebugInfoNotification(
          AdDebugBadgeInfo(
            adUnitId: unitId,
            format: AdFormat.banner,
            latency: latency,
            responseInfo: responseInfo,
            sizeLabel: '${ad.size.width}×${ad.size.height}',
          ),
        ).dispatch(context);
        widget.onLoaded?.call(responseInfo, ad.size);
        setState(() {});

      case AdLoadFailed<BannerAdHandle>(:final AdLoadException error):
        GoogleAds.instance.diagnostics.recordLoadFailure(error);
        AdDebugInfoNotification(
          AdDebugBadgeInfo(
            adUnitId: unitId,
            format: AdFormat.banner,
            latency: error.latency,
            error: error,
          ),
        ).dispatch(context);
        widget.onFailedToLoad?.call(error);
    }
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints constraints) {
        final double maxWidth = constraints.maxWidth.isFinite
            ? constraints.maxWidth
            : MediaQuery.sizeOf(context).width;
        final int widthInt = maxWidth.truncate();
        if (widthInt > 0 && _lastLoadedWidth != widthInt) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted) _scheduleLoad(widthInt);
          });
        }

        final BannerAdHandle? handle = _handle;
        final AdSize? size = handle?.size ?? _reservedSize;

        if (handle != null) {
          final double w =
              size != null && size.width > 0 ? size.width.toDouble() : maxWidth;
          final double h =
              size != null && size.height > 0 ? size.height.toDouble() : 50;
          return SizedBox(
            width: w,
            height: h,
            child: handle.buildPlatformView(
              context,
              key: ValueKey<String>(handle.instanceId),
            ),
          );
        }

        if (widget.reserveSpace && size != null && size.height > 0) {
          return SizedBox(
            width: size.width > 0 ? size.width.toDouble() : maxWidth,
            height: size.height.toDouble(),
            child: widget.placeholder,
          );
        }
        return widget.placeholder;
      },
    );
  }
}

/// Declarative inline adaptive banner widget for scrollable feeds and articles.
class InlineBannerAd extends StatefulWidget {
  const InlineBannerAd({
    super.key,
    required this.adUnitId,
    this.request = const AdRequest(),
    this.maxHeight,
    this.orientation = AdOrientation.current,
    this.placeholder = const SizedBox.shrink(),
    this.onLoaded,
    this.onFailedToLoad,
    this.onPaid,
  });

  final AdUnitId adUnitId;
  final AdRequest request;
  final int? maxHeight;
  final AdOrientation orientation;
  final Widget placeholder;
  final void Function(ResponseInfo? responseInfo, AdSize size)? onLoaded;
  final void Function(AdLoadException error)? onFailedToLoad;
  final void Function(AdValue value)? onPaid;

  @override
  State<InlineBannerAd> createState() => _InlineBannerAdState();
}

class _InlineBannerAdState extends State<InlineBannerAd> {
  BannerAdHandle? _handle;
  StreamSubscription<AdLifecycleEvent>? _eventSub;
  int? _lastWidth;
  int _generation = 0;

  @override
  void dispose() {
    _generation++;
    _disposeCurrent();
    super.dispose();
  }

  void _disposeCurrent() {
    final BannerAdHandle? old = _handle;
    _handle = null;
    final StreamSubscription<AdLifecycleEvent>? sub = _eventSub;
    _eventSub = null;
    if (sub != null) unawaited(sub.cancel());
    if (old != null) {
      GoogleAds.instance.diagnostics.unregisterActiveAd(old.instanceId);
      unawaited(old.dispose());
    }
  }

  Future<void> _load(int width) async {
    if (width <= 0 || _lastWidth == width) return;
    _lastWidth = width;
    final int gen = ++_generation;

    final AdSize inlineSize =
        await GoogleAdsPlatform.instance.resolveInlineAdaptiveBannerSize(
      width: width,
      orientation: widget.orientation,
      maxHeight: widget.maxHeight,
    );
    await GoogleAds.instance.ensureReadyIfStarting();
    if (!mounted || gen != _generation) return;

    final String unitId = GoogleAds.instance.resolveAdUnitId(
      widget.adUnitId,
      format: AdFormat.banner,
    );
    final AdLoadResult<BannerAdHandle> result =
        await GoogleAdsPlatform.instance.loadBanner(
      adUnitId: unitId,
      sizes: <AdSize>[inlineSize],
      request: widget.request,
    );
    if (!mounted || gen != _generation) {
      if (result case AdLoaded<BannerAdHandle>(:final BannerAdHandle ad)) {
        unawaited(ad.dispose());
      }
      return;
    }

    switch (result) {
      case AdLoaded<BannerAdHandle>(
          :final BannerAdHandle ad,
          :final ResponseInfo? responseInfo,
          :final Duration latency,
        ):
        _disposeCurrent();
        _handle = ad;
        GoogleAds.instance.diagnostics.registerActiveAd(
          TrackedAdSnapshot(
            instanceId: ad.instanceId,
            adUnitId: unitId,
            format: AdFormat.banner,
            createdAt: DateTime.now(),
            isMounted: true,
            winningAdapter:
                responseInfo?.loadedAdapterResponseInfo?.displayName,
            latencyMs: latency.inMilliseconds,
          ),
        );
        GoogleAds.instance.diagnostics.recordLoadSuccess(
          instanceId: ad.instanceId,
          adUnitId: unitId,
          format: AdFormat.banner,
          latency: latency,
          responseInfo: responseInfo,
        );
        _eventSub = ad.events.listen((AdLifecycleEvent event) {
          if (event case AdPaidEvent(:final AdValue value)) {
            GoogleAds.instance.diagnostics.recordPaid(
              adUnitId: unitId,
              format: AdFormat.banner,
              value: value,
              responseInfo: responseInfo,
            );
            widget.onPaid?.call(value);
          }
        });
        AdDebugInfoNotification(
          AdDebugBadgeInfo(
            adUnitId: unitId,
            format: AdFormat.banner,
            latency: latency,
            responseInfo: responseInfo,
            sizeLabel: '${ad.size.width}×${ad.size.height}',
          ),
        ).dispatch(context);
        widget.onLoaded?.call(responseInfo, ad.size);
        setState(() {});

      case AdLoadFailed<BannerAdHandle>(:final AdLoadException error):
        GoogleAds.instance.diagnostics.recordLoadFailure(error);
        widget.onFailedToLoad?.call(error);
    }
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints constraints) {
        final double maxWidth = constraints.maxWidth.isFinite
            ? constraints.maxWidth
            : MediaQuery.sizeOf(context).width;
        final int widthInt = maxWidth.truncate();
        if (widthInt > 0 && _lastWidth != widthInt) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted) unawaited(_load(widthInt));
          });
        }
        final BannerAdHandle? handle = _handle;
        if (handle == null) return widget.placeholder;
        return SizedBox(
          width: handle.size.width > 0 ? handle.size.width.toDouble() : maxWidth,
          height: handle.size.height > 0 ? handle.size.height.toDouble() : 250,
          child: handle.buildPlatformView(
            context,
            key: ValueKey<String>(handle.instanceId),
          ),
        );
      },
    );
  }
}
