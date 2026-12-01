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
import 'native_ad_style.dart';

/// Declarative, OMID-compliant Native Ad widget backed by genuine Decagon
/// `NativeAdView` (Android) and Nonagon `NativeAdView` (iOS) with native
/// intrinsic height measurement and automatic `Theme.of(context)` styling.
class NativeTemplateAd extends StatefulWidget {
  const NativeTemplateAd({
    super.key,
    required this.adUnitId,
    this.template = NativeAdTemplate.cardMediaTop,
    this.style,
    this.request = const AdRequest(),
    this.options = const NativeAdOptions(),
    this.placeholder = const SizedBox.shrink(),
    this.onLoaded,
    this.onFailedToLoad,
    this.onImpression,
    this.onClicked,
    this.onPaid,
  })  : factoryId = null,
        customOptions = null;

  /// Escape hatch for bespoke Android/iOS `NativeAdFactory` layouts.
  const NativeTemplateAd.custom({
    super.key,
    required this.adUnitId,
    required String this.factoryId,
    this.customOptions,
    this.request = const AdRequest(),
    this.options = const NativeAdOptions(),
    this.placeholder = const SizedBox.shrink(),
    this.onLoaded,
    this.onFailedToLoad,
    this.onImpression,
    this.onClicked,
    this.onPaid,
  })  : template = null,
        style = null;

  final AdUnitId adUnitId;
  final NativeAdTemplate? template;
  final NativeAdStyle? style;
  final String? factoryId;
  final Map<String, Object?>? customOptions;
  final AdRequest request;
  final NativeAdOptions options;
  final Widget placeholder;
  final void Function(ResponseInfo? responseInfo, double height)? onLoaded;
  final void Function(AdLoadException error)? onFailedToLoad;
  final void Function()? onImpression;
  final void Function()? onClicked;
  final void Function(AdValue value)? onPaid;

  @override
  State<NativeTemplateAd> createState() => _NativeTemplateAdState();
}

class _NativeTemplateAdState extends State<NativeTemplateAd> {
  NativeAdHandle? _handle;
  StreamSubscription<AdLifecycleEvent>? _eventSub;
  double? _measuredHeight;
  double? _lastWidth;
  int _generation = 0;

  @override
  void didUpdateWidget(covariant NativeTemplateAd oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.adUnitId != widget.adUnitId ||
        oldWidget.template != widget.template ||
        oldWidget.factoryId != widget.factoryId ||
        oldWidget.style?.isDarkMode != widget.style?.isDarkMode) {
      _lastWidth = null;
      _disposeCurrent();
    }
  }

  @override
  void dispose() {
    _generation++;
    _disposeCurrent();
    super.dispose();
  }

  void _disposeCurrent() {
    final NativeAdHandle? old = _handle;
    _handle = null;
    final StreamSubscription<AdLifecycleEvent>? sub = _eventSub;
    _eventSub = null;
    if (sub != null) unawaited(sub.cancel());
    if (old != null) {
      GoogleAds.instance.diagnostics.unregisterActiveAd(old.instanceId);
      unawaited(old.dispose());
    }
  }

  double _fallbackHeightFor(NativeAdTemplate? template) {
    return switch (template) {
      NativeAdTemplate.bannerStrip => 72,
      NativeAdTemplate.compactRow => 96,
      NativeAdTemplate.horizontalSplit => 140,
      NativeAdTemplate.cardMediaTop => 310,
      NativeAdTemplate.cardMediaBottom => 310,
      NativeAdTemplate.videoSpotlight => 340,
      null => 280,
    };
  }

  Future<void> _loadForWidth(double width) async {
    if (width <= 0) return;
    if (_handle != null && _lastWidth != null && (width - _lastWidth!).abs() > 1) {
      _lastWidth = width;
      final double? updated = await _handle!.measureHeight(width);
      if (mounted && updated != null && updated != _measuredHeight) {
        setState(() {
          _measuredHeight = updated;
        });
      }
      return;
    }

    if (_lastWidth != null) return;
    _lastWidth = width;
    final int gen = ++_generation;

    final NativeAdStyle effectiveStyle =
        widget.style ?? NativeAdStyle.fromTheme(context);
    await GoogleAds.instance.ensureReadyIfStarting();
    if (!mounted || gen != _generation) return;

    final String unitId = GoogleAds.instance.resolveAdUnitId(
      widget.adUnitId,
      format: AdFormat.native,
    );

    final AdLoadResult<NativeAdHandle> result =
        await GoogleAdsPlatform.instance.loadNative(
      adUnitId: unitId,
      request: widget.request,
      options: widget.options,
      template: widget.template,
      style: widget.factoryId == null ? effectiveStyle.toPlatformData() : null,
      factoryId: widget.factoryId,
      customOptions: widget.customOptions,
      initialWidth: width,
    );

    if (!mounted || gen != _generation) {
      if (result case AdLoaded<NativeAdHandle>(:final NativeAdHandle ad)) {
        unawaited(ad.dispose());
      }
      return;
    }

    switch (result) {
      case AdLoaded<NativeAdHandle>(
          :final NativeAdHandle ad,
          :final ResponseInfo? responseInfo,
          :final Duration latency,
        ):
        _disposeCurrent();
        _handle = ad;
        final double height = ad.intrinsicHeight ??
            await ad.measureHeight(width) ??
            _fallbackHeightFor(widget.template);
        if (!mounted || gen != _generation) return;
        _measuredHeight = height;

        GoogleAds.instance.diagnostics.registerActiveAd(
          TrackedAdSnapshot(
            instanceId: ad.instanceId,
            adUnitId: unitId,
            format: AdFormat.native,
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
          format: AdFormat.native,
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
                format: AdFormat.native,
                value: value,
                responseInfo: responseInfo,
              );
              widget.onPaid?.call(value);
            default:
              break;
          }
        });
        AdDebugInfoNotification(
          AdDebugBadgeInfo(
            adUnitId: unitId,
            format: AdFormat.native,
            latency: latency,
            responseInfo: responseInfo,
            sizeLabel: '${width.round()}×${height.round()}',
          ),
        ).dispatch(context);
        widget.onLoaded?.call(responseInfo, height);
        setState(() {});

      case AdLoadFailed<NativeAdHandle>(:final AdLoadException error):
        GoogleAds.instance.diagnostics.recordLoadFailure(error);
        AdDebugInfoNotification(
          AdDebugBadgeInfo(
            adUnitId: unitId,
            format: AdFormat.native,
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
        final double width = constraints.maxWidth.isFinite
            ? constraints.maxWidth
            : MediaQuery.sizeOf(context).width;
        if (width > 0 &&
            (_lastWidth == null || (_handle != null && (width - _lastWidth!).abs() > 1))) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted) unawaited(_loadForWidth(width));
          });
        }

        final NativeAdHandle? handle = _handle;
        if (handle == null) {
          return widget.placeholder;
        }
        final double height =
            _measuredHeight ?? _fallbackHeightFor(widget.template);
        return AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          curve: Curves.easeOutCubic,
          width: width,
          height: height,
          child: handle.buildPlatformView(
            context,
            key: ValueKey<String>(handle.instanceId),
          ),
        );
      },
    );
  }
}
