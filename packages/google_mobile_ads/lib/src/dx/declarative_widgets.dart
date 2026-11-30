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
import '../nativetemplates/native_template_style.dart';
import '../nativetemplates/template_type.dart';
import 'ad_results.dart';
import 'async_ad_extensions.dart';
import 'native_ad_style.dart';

/// Declarative, self-managing anchored adaptive banner widget.
///
/// Uses [LayoutBuilder] to compute exact logical width, queries
/// [AdSize.getLargeAnchoredAdaptiveBannerAdSize], debounces orientation/width
/// changes while cancelling stale loads, and disposes the underlying [BannerAd]
/// automatically on unmount.
class AnchoredBannerAdWidget extends StatefulWidget {
  /// Creates an [AnchoredBannerAdWidget].
  const AnchoredBannerAdWidget({
    super.key,
    required this.adUnitId,
    this.request = const AdRequest(),
    this.useTestIdsInDebug = false,
    this.reserveSpace = true,
    this.placeholder = const SizedBox.shrink(),
    this.reloadDebounce = const Duration(milliseconds: 120),
    this.showDebugOverlay = false,
    this.onLoaded,
    this.onFailed,
    this.onPaid,
    this.onImpression,
    this.onClicked,
  });

  /// String ad unit ID or [AdUnitId].
  final Object adUnitId;

  /// Targeting request options.
  final AdRequest request;

  /// Substitutes official Google test banner IDs automatically in debug mode.
  final bool useTestIdsInDebug;

  /// Reserves the adaptive banner height while loading to avoid layout shift.
  final bool reserveSpace;

  /// Widget shown before an ad fills or after a failure.
  final Widget placeholder;

  /// Debounce duration for width/orientation resize reloads.
  final Duration reloadDebounce;

  /// Displays [AdDebugOverlay] in `kDebugMode`.
  final bool showDebugOverlay;

  /// Invoked when the banner loads successfully.
  final void Function(ResponseInfo? responseInfo)? onLoaded;

  /// Invoked when the banner fails to load.
  final void Function(AdLoadException error)? onFailed;

  /// Invoked when impression-level revenue is reported.
  final void Function(AdPaidValue value)? onPaid;

  /// Invoked when an impression is recorded.
  final VoidCallback? onImpression;

  /// Invoked when the banner is clicked.
  final VoidCallback? onClicked;

  @override
  State<AnchoredBannerAdWidget> createState() => _AnchoredBannerAdWidgetState();
}

class _AnchoredBannerAdWidgetState extends State<AnchoredBannerAdWidget> {
  BannerAd? _bannerAd;
  BannerAd? _pendingBannerAd;
  AdSize? _reservedSize;
  bool _isLoaded = false;
  int? _lastRequestedWidth;
  int _loadGeneration = 0;
  Timer? _debounceTimer;
  Duration? _lastLatency;
  AdLoadException? _lastError;

  String get _resolvedUnitId => resolveAdUnitIdInput(
    widget.adUnitId,
    format: AdFormat.banner,
    useTestIdsInDebug: widget.useTestIdsInDebug,
  );

  @override
  void didUpdateWidget(AnchoredBannerAdWidget oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.adUnitId != widget.adUnitId ||
        oldWidget.request != widget.request ||
        oldWidget.useTestIdsInDebug != widget.useTestIdsInDebug) {
      final int? width = _lastRequestedWidth;
      _lastRequestedWidth = null;
      if (width != null && width > 0) {
        _scheduleLoad(width, immediate: true);
      }
    }
  }

  @override
  void dispose() {
    _debounceTimer?.cancel();
    _loadGeneration++;
    final BannerAd? pending = _pendingBannerAd;
    _pendingBannerAd = null;
    if (pending != null && pending != _bannerAd) {
      unawaited(pending.dispose());
    }
    final BannerAd? ad = _bannerAd;
    _bannerAd = null;
    if (ad != null) {
      unawaited(ad.dispose());
    }
    super.dispose();
  }

  void _scheduleLoad(int width, {bool immediate = false}) {
    if (width <= 0 || width == _lastRequestedWidth) {
      return;
    }
    final bool isFirstLoad = _lastRequestedWidth == null;
    _lastRequestedWidth = width;
    _debounceTimer?.cancel();
    if (immediate || isFirstLoad || widget.reloadDebounce == Duration.zero) {
      unawaited(_loadForWidth(width));
    } else {
      _debounceTimer = Timer(widget.reloadDebounce, () {
        if (mounted) {
          unawaited(_loadForWidth(width));
        }
      });
    }
  }

  Future<void> _loadForWidth(int width) async {
    final int generation = ++_loadGeneration;
    final String unitId = _resolvedUnitId;

    final AnchoredAdaptiveBannerAdSize? adaptiveSize =
        await AdSize.getLargeAnchoredAdaptiveBannerAdSize(width);
    if (!mounted || generation != _loadGeneration) {
      return;
    }
    final AdSize targetSize = adaptiveSize ?? AdSize.banner;
    if (_reservedSize != targetSize) {
      setState(() {
        _reservedSize = targetSize;
      });
    }

    final Stopwatch stopwatch = Stopwatch()..start();
    final BannerAd ad = BannerAd(
      adUnitId: unitId,
      size: targetSize,
      request: widget.request,
      listener: BannerAdListener(
        onAdLoaded: (Ad loadedAd) {
          stopwatch.stop();
          if (_pendingBannerAd == loadedAd) {
            _pendingBannerAd = null;
          }
          if (!mounted || generation != _loadGeneration) {
            unawaited(loadedAd.dispose());
            return;
          }
          final BannerAd? previous = _bannerAd;
          setState(() {
            _bannerAd = loadedAd as BannerAd;
            _reservedSize = targetSize;
            _isLoaded = true;
            _lastLatency = stopwatch.elapsed;
            _lastError = null;
          });
          if (previous != null && previous != loadedAd) {
            unawaited(previous.dispose());
          }
          widget.onLoaded?.call(loadedAd.responseInfo);
        },
        onAdFailedToLoad: (Ad failedAd, LoadAdError error) {
          stopwatch.stop();
          if (_pendingBannerAd == failedAd) {
            _pendingBannerAd = null;
          }
          unawaited(failedAd.dispose());
          if (!mounted || generation != _loadGeneration) {
            return;
          }
          final AdLoadException exception = error.toAdException(
            adUnitId: unitId,
            format: AdFormat.banner,
            latency: stopwatch.elapsed,
          );
          setState(() {
            _lastLatency = stopwatch.elapsed;
            _lastError = exception;
          });
          widget.onFailed?.call(exception);
        },
        onPaidEvent: (
          Ad ad,
          double valueMicros,
          PrecisionType precision,
          String currencyCode,
        ) {
          widget.onPaid?.call(
            AdPaidValue(
              valueMicros: valueMicros.round(),
              precision: precision,
              currencyCode: currencyCode,
              responseInfo: ad.responseInfo,
            ),
          );
        },
        onAdImpression: (_) => widget.onImpression?.call(),
        onAdClicked: (_) => widget.onClicked?.call(),
      ),
    );

    _pendingBannerAd = ad;
    await ad.load();
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints constraints) {
        final double rawWidth = constraints.hasBoundedWidth
            ? constraints.maxWidth
            : MediaQuery.sizeOf(context).width;
        final int width = rawWidth.isFinite ? rawWidth.truncate() : 0;
        if (width > 0 && width != _lastRequestedWidth) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted) {
              _scheduleLoad(width);
            }
          });
        }

        Widget content;
        if (_isLoaded && _bannerAd != null) {
          final AdSize size = _reservedSize ?? _bannerAd!.size;
          content = SizedBox(
            width: size.width.toDouble(),
            height: size.height.toDouble(),
            child: AdWidget(ad: _bannerAd!),
          );
        } else if (widget.reserveSpace && _reservedSize != null) {
          content = SizedBox(
            width: _reservedSize!.width.toDouble(),
            height: _reservedSize!.height.toDouble(),
            child: widget.placeholder,
          );
        } else {
          content = widget.placeholder;
        }

        final AdSize? sizeForLabel = _reservedSize ?? _bannerAd?.size;
        return AdDebugOverlay(
          enabled: widget.showDebugOverlay,
          format: AdFormat.banner,
          adUnitId: _resolvedUnitId,
          latency: _lastLatency,
          sizeLabel: sizeForLabel == null
              ? null
              : '${sizeForLabel.width}x${sizeForLabel.height}',
          responseInfo: _bannerAd?.responseInfo,
          error: _lastError,
          child: content,
        );
      },
    );
  }
}

/// Declarative, self-managing inline adaptive banner widget for scrollable content.
class InlineBannerAdWidget extends StatefulWidget {
  /// Creates an [InlineBannerAdWidget].
  const InlineBannerAdWidget({
    super.key,
    required this.adUnitId,
    this.maxHeight,
    this.request = const AdRequest(),
    this.useTestIdsInDebug = false,
    this.placeholder = const SizedBox.shrink(),
    this.showDebugOverlay = false,
    this.onLoaded,
    this.onFailed,
    this.onPaid,
    this.onImpression,
    this.onClicked,
  });

  /// String ad unit ID or [AdUnitId].
  final Object adUnitId;

  /// Optional maximum height constraint in logical pixels.
  final int? maxHeight;

  /// Targeting request options.
  final AdRequest request;

  /// Substitutes official Google test banner IDs automatically in debug mode.
  final bool useTestIdsInDebug;

  /// Widget shown before an ad fills or after a failure.
  final Widget placeholder;

  /// Displays [AdDebugOverlay] in `kDebugMode`.
  final bool showDebugOverlay;

  /// Invoked when the banner loads successfully.
  final void Function(ResponseInfo? responseInfo, AdSize size)? onLoaded;

  /// Invoked when the banner fails to load.
  final void Function(AdLoadException error)? onFailed;

  /// Invoked when impression-level revenue is reported.
  final void Function(AdPaidValue value)? onPaid;

  /// Invoked when an impression is recorded.
  final VoidCallback? onImpression;

  /// Invoked when the banner is clicked.
  final VoidCallback? onClicked;

  @override
  State<InlineBannerAdWidget> createState() => _InlineBannerAdWidgetState();
}

class _InlineBannerAdWidgetState extends State<InlineBannerAdWidget> {
  BannerAd? _bannerAd;
  BannerAd? _pendingBannerAd;
  AdSize? _platformSize;
  int? _loadedWidth;
  int _loadGeneration = 0;
  Duration? _lastLatency;
  AdLoadException? _lastError;

  String get _resolvedUnitId => resolveAdUnitIdInput(
    widget.adUnitId,
    format: AdFormat.inlineBanner,
    useTestIdsInDebug: widget.useTestIdsInDebug,
  );

  @override
  void dispose() {
    _loadGeneration++;
    final BannerAd? pending = _pendingBannerAd;
    _pendingBannerAd = null;
    if (pending != null && pending != _bannerAd) {
      unawaited(pending.dispose());
    }
    final BannerAd? ad = _bannerAd;
    _bannerAd = null;
    if (ad != null) {
      unawaited(ad.dispose());
    }
    super.dispose();
  }

  Future<void> _loadForWidth(int width) async {
    if (width <= 0 || width == _loadedWidth) {
      return;
    }
    _loadedWidth = width;
    final int generation = ++_loadGeneration;
    final String unitId = _resolvedUnitId;
    final InlineAdaptiveSize requestedSize = widget.maxHeight != null
        ? AdSize.getInlineAdaptiveBannerAdSize(width, widget.maxHeight!)
        : AdSize.getCurrentOrientationInlineAdaptiveBannerAdSize(width);
    final Stopwatch stopwatch = Stopwatch()..start();

    final BannerAd ad = BannerAd(
      adUnitId: unitId,
      size: requestedSize,
      request: widget.request,
      listener: BannerAdListener(
        onAdLoaded: (Ad loadedAd) async {
          stopwatch.stop();
          final BannerAd banner = loadedAd as BannerAd;
          if (_pendingBannerAd == banner) {
            _pendingBannerAd = null;
          }
          final AdSize? actualSize = await banner.getPlatformAdSize();
          if (!mounted || generation != _loadGeneration) {
            unawaited(banner.dispose());
            return;
          }
          final AdSize resolvedSize =
              actualSize ?? AdSize(width: width, height: 100);
          final BannerAd? previous = _bannerAd;
          setState(() {
            _bannerAd = banner;
            _platformSize = resolvedSize;
            _lastLatency = stopwatch.elapsed;
            _lastError = null;
          });
          if (previous != null && previous != banner) {
            unawaited(previous.dispose());
          }
          widget.onLoaded?.call(banner.responseInfo, resolvedSize);
        },
        onAdFailedToLoad: (Ad failedAd, LoadAdError error) {
          stopwatch.stop();
          if (_pendingBannerAd == failedAd) {
            _pendingBannerAd = null;
          }
          unawaited(failedAd.dispose());
          if (!mounted || generation != _loadGeneration) {
            return;
          }
          final AdLoadException exception = error.toAdException(
            adUnitId: unitId,
            format: AdFormat.inlineBanner,
            latency: stopwatch.elapsed,
          );
          setState(() {
            _lastLatency = stopwatch.elapsed;
            _lastError = exception;
          });
          widget.onFailed?.call(exception);
        },
        onPaidEvent: (
          Ad ad,
          double valueMicros,
          PrecisionType precision,
          String currencyCode,
        ) {
          widget.onPaid?.call(
            AdPaidValue(
              valueMicros: valueMicros.round(),
              precision: precision,
              currencyCode: currencyCode,
              responseInfo: ad.responseInfo,
            ),
          );
        },
        onAdImpression: (_) => widget.onImpression?.call(),
        onAdClicked: (_) => widget.onClicked?.call(),
      ),
    );

    _pendingBannerAd = ad;
    await ad.load();
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints constraints) {
        final double rawWidth = constraints.hasBoundedWidth
            ? constraints.maxWidth
            : MediaQuery.sizeOf(context).width;
        final int width = rawWidth.isFinite ? rawWidth.truncate() : 0;
        if (width > 0 && width != _loadedWidth) {
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted) {
              unawaited(_loadForWidth(width));
            }
          });
        }

        final Widget content = (_bannerAd != null && _platformSize != null)
            ? SizedBox(
                width: _platformSize!.width.toDouble(),
                height: _platformSize!.height.toDouble(),
                child: AdWidget(ad: _bannerAd!),
              )
            : widget.placeholder;

        return AdDebugOverlay(
          enabled: widget.showDebugOverlay,
          format: AdFormat.inlineBanner,
          adUnitId: _resolvedUnitId,
          latency: _lastLatency,
          sizeLabel: _platformSize == null
              ? null
              : '${_platformSize!.width}x${_platformSize!.height}',
          responseInfo: _bannerAd?.responseInfo,
          error: _lastError,
          child: content,
        );
      },
    );
  }
}

/// Declarative, auto-themed, auto-sized Native Ad widget backed by genuine native views.
class NativeTemplateAdWidget extends StatefulWidget {
  /// Creates a [NativeTemplateAdWidget].
  const NativeTemplateAdWidget({
    super.key,
    required this.adUnitId,
    this.template = TemplateType.cardMediaTop,
    this.style,
    this.borderRadius,
    this.ctaStyle,
    this.request = const AdRequest(),
    this.nativeAdOptions,
    this.useTestIdsInDebug = false,
    this.placeholder = const SizedBox.shrink(),
    this.showDebugOverlay = false,
    this.onLoaded,
    this.onFailed,
    this.onPaid,
    this.onImpression,
    this.onClicked,
  });

  /// String ad unit ID or [AdUnitId].
  final Object adUnitId;

  /// Built-in cross-platform responsive layout template.
  final TemplateType template;

  /// Explicit [NativeTemplateStyle]; when omitted, derives from [NativeAdStyle.fromTheme].
  final NativeTemplateStyle? style;

  /// Optional corner radius override when using automatic theme styling.
  final BorderRadius? borderRadius;

  /// Optional CTA style preset when using automatic theme styling.
  final NativeCtaStyle? ctaStyle;

  /// Targeting request options.
  final AdRequest request;

  /// Optional native ad request options.
  final NativeAdOptions? nativeAdOptions;

  /// Substitutes official Google test native IDs automatically in debug mode.
  final bool useTestIdsInDebug;

  /// Widget shown before the native ad fills or on failure.
  final Widget placeholder;

  /// Displays [AdDebugOverlay] in `kDebugMode`.
  final bool showDebugOverlay;

  /// Invoked when the native ad loads.
  final void Function(ResponseInfo? responseInfo)? onLoaded;

  /// Invoked when the native ad fails to load.
  final void Function(AdLoadException error)? onFailed;

  /// Invoked when impression-level revenue is reported.
  final void Function(AdPaidValue value)? onPaid;

  /// Invoked when an impression is recorded.
  final VoidCallback? onImpression;

  /// Invoked when the native ad is clicked.
  final VoidCallback? onClicked;

  /// Returns a sensible fallback height in logical pixels for [template] if
  /// native measurement is unavailable.
  static double defaultHeightForTemplate(TemplateType template) {
    switch (template) {
      case TemplateType.small:
        return 110;
      case TemplateType.medium:
        return 355;
      case TemplateType.compactRow:
        return 84;
      case TemplateType.cardMediaTop:
        return 340;
      case TemplateType.cardMediaBottom:
        return 330;
      case TemplateType.horizontalSplit:
        return 152;
      case TemplateType.videoSpotlight:
        return 304;
      case TemplateType.bannerStrip:
        return 64;
    }
  }

  @override
  State<NativeTemplateAdWidget> createState() => _NativeTemplateAdWidgetState();
}

class _NativeTemplateAdWidgetState extends State<NativeTemplateAdWidget> {
  NativeAd? _nativeAd;
  NativeAd? _pendingNativeAd;
  bool _isLoaded = false;
  double? _measuredHeight;
  double? _lastWidth;
  Brightness? _lastBrightness;
  int _loadGeneration = 0;
  Duration? _lastLatency;
  AdLoadException? _lastError;

  String get _resolvedUnitId => resolveAdUnitIdInput(
    widget.adUnitId,
    format: AdFormat.native,
    useTestIdsInDebug: widget.useTestIdsInDebug,
  );

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final Brightness currentBrightness = Theme.of(context).brightness;
    if (_lastBrightness != null &&
        _lastBrightness != currentBrightness &&
        widget.style == null &&
        _lastWidth != null) {
      _lastBrightness = currentBrightness;
      unawaited(_loadAd(_lastWidth!));
    } else {
      _lastBrightness = currentBrightness;
    }
  }

  @override
  void didUpdateWidget(NativeTemplateAdWidget oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.adUnitId != widget.adUnitId ||
        oldWidget.template != widget.template ||
        oldWidget.style != widget.style ||
        oldWidget.borderRadius != widget.borderRadius ||
        oldWidget.ctaStyle != widget.ctaStyle ||
        oldWidget.request != widget.request) {
      if (_lastWidth != null && _lastWidth! > 0) {
        unawaited(_loadAd(_lastWidth!));
      }
    }
  }

  @override
  void dispose() {
    _loadGeneration++;
    final NativeAd? pending = _pendingNativeAd;
    _pendingNativeAd = null;
    if (pending != null && pending != _nativeAd) {
      unawaited(pending.dispose());
    }
    final NativeAd? ad = _nativeAd;
    _nativeAd = null;
    if (ad != null) {
      unawaited(ad.dispose());
    }
    super.dispose();
  }

  Future<void> _loadAd(double width) async {
    final int generation = ++_loadGeneration;
    final String unitId = _resolvedUnitId;
    final NativeTemplateStyle effectiveStyle =
        widget.style ??
        NativeAdStyle.fromTheme(
          context,
          template: widget.template,
          borderRadius: widget.borderRadius,
          ctaStyle: widget.ctaStyle,
        );
    final Stopwatch stopwatch = Stopwatch()..start();

    final NativeAdListener listener = NativeAdListener(
      onAdLoaded: (Ad loadedAd) async {
        stopwatch.stop();
        final NativeAd native = loadedAd as NativeAd;
        if (_pendingNativeAd == native) {
          _pendingNativeAd = null;
        }
        double? intrinsicHeight;
        try {
          intrinsicHeight = await native.getIntrinsicHeight(width);
        } catch (_) {
          intrinsicHeight = null;
        }
        if (!mounted || generation != _loadGeneration) {
          unawaited(native.dispose());
          return;
        }
        final NativeAd? previous = _nativeAd;
        setState(() {
          _nativeAd = native;
          _isLoaded = true;
          _measuredHeight = (intrinsicHeight != null && intrinsicHeight > 0)
              ? intrinsicHeight
              : NativeTemplateAdWidget.defaultHeightForTemplate(
                  effectiveStyle.templateType,
                );
          _lastLatency = stopwatch.elapsed;
          _lastError = null;
        });
        if (previous != null && previous != native) {
          unawaited(previous.dispose());
        }
        widget.onLoaded?.call(native.responseInfo);
      },
      onAdFailedToLoad: (Ad failedAd, LoadAdError error) {
        stopwatch.stop();
        if (_pendingNativeAd == failedAd) {
          _pendingNativeAd = null;
        }
        unawaited(failedAd.dispose());
        if (!mounted || generation != _loadGeneration) {
          return;
        }
        final AdLoadException exception = error.toAdException(
          adUnitId: unitId,
          format: AdFormat.native,
          latency: stopwatch.elapsed,
        );
        setState(() {
          _lastLatency = stopwatch.elapsed;
          _lastError = exception;
        });
        widget.onFailed?.call(exception);
      },
      onPaidEvent: (
        Ad ad,
        double valueMicros,
        PrecisionType precision,
        String currencyCode,
      ) {
        widget.onPaid?.call(
          AdPaidValue(
            valueMicros: valueMicros.round(),
            precision: precision,
            currencyCode: currencyCode,
            responseInfo: ad.responseInfo,
          ),
        );
      },
      onAdImpression: (_) => widget.onImpression?.call(),
      onAdClicked: (_) => widget.onClicked?.call(),
    );

    final NativeAd ad = widget.request is AdManagerAdRequest
        ? NativeAd.fromAdManagerRequest(
            adUnitId: unitId,
            listener: listener,
            adManagerRequest: widget.request as AdManagerAdRequest,
            nativeAdOptions: widget.nativeAdOptions,
            nativeTemplateStyle: effectiveStyle,
          )
        : NativeAd(
            adUnitId: unitId,
            listener: listener,
            request: widget.request,
            nativeAdOptions: widget.nativeAdOptions,
            nativeTemplateStyle: effectiveStyle,
          );

    _pendingNativeAd = ad;
    await ad.load();
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints constraints) {
        final double width = constraints.hasBoundedWidth
            ? constraints.maxWidth
            : MediaQuery.sizeOf(context).width;
        if (width > 0 && _lastWidth == null) {
          _lastWidth = width;
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted) {
              unawaited(_loadAd(width));
            }
          });
        } else if (width > 0) {
          _lastWidth = width;
        }

        final double targetHeight =
            _measuredHeight ??
            NativeTemplateAdWidget.defaultHeightForTemplate(widget.template);

        final Widget content = (_isLoaded && _nativeAd != null)
            ? AnimatedSize(
                duration: const Duration(milliseconds: 180),
                curve: Curves.easeOut,
                child: SizedBox(
                  width: width.isFinite ? width : double.infinity,
                  height: targetHeight,
                  child: AdWidget(ad: _nativeAd!),
                ),
              )
            : widget.placeholder;

        return AdDebugOverlay(
          enabled: widget.showDebugOverlay,
          format: AdFormat.native,
          adUnitId: _resolvedUnitId,
          latency: _lastLatency,
          sizeLabel: _isLoaded
              ? '${width.isFinite ? width.truncate() : 0}x${targetHeight.truncate()}'
              : null,
          responseInfo: _nativeAd?.responseInfo,
          error: _lastError,
          child: content,
        );
      },
    );
  }
}
