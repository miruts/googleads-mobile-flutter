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

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:google_mobile_ads_platform_interface/google_mobile_ads_platform_interface.dart';

import 'src/google_ads_api.g.dart';
import 'src/wire_codecs.dart';

const String _kPlatformViewType = 'plugins.flutter.io/google_mobile_ads_v10/ad_view';

/// iOS Nonagon Swift implementation of [GoogleAdsPlatform] powered by Pigeon
/// `@ProxyApi` (Finalizer-backed GC + Hot-Restart safe).
class GoogleMobileAdsIos extends GoogleAdsPlatform
    implements GoogleAdsCoreFlutterApi {
  GoogleMobileAdsIos({
    GoogleAdsCoreHostApi? coreApi,
    PigeonInstanceManager? instanceManager,
  })  : _coreApi = coreApi ?? GoogleAdsCoreHostApi(),
        _instanceManager = instanceManager ?? PigeonInstanceManager.instance {
    _consent = _IosConsentPlatform(_coreApi);
    GoogleAdsCoreFlutterApi.setUp(this);
  }

  /// Registers this class as the default iOS [GoogleAdsPlatform].
  static void registerWith() {
    GoogleAdsPlatform.instance = GoogleMobileAdsIos();
  }

  final GoogleAdsCoreHostApi _coreApi;
  final PigeonInstanceManager _instanceManager;
  late final ConsentPlatform _consent;

  final StreamController<AppState> _appStateController =
      StreamController<AppState>.broadcast();
  final StreamController<InitializationStatus> _adapterInitController =
      StreamController<InitializationStatus>.broadcast();
  final StreamController<PreloadEvent> _preloadEventsController =
      StreamController<PreloadEvent>.broadcast();

  PreloaderProxy? _preloaderProxy;

  PreloaderProxy _ensurePreloader() {
    return _preloaderProxy ??= PreloaderProxy(
      pigeon_instanceManager: _instanceManager,
      onAdPreloaded: (
        PreloaderProxy _,
        WirePreloadableFormat format,
        String preloadId,
        Map<String, Object?>? responseInfo,
      ) {
        _preloadEventsController.add(
          AdPreloadedEvent(
            preloadId: preloadId,
            format: fromWirePreloadableFormat(format),
            responseInfo: responseInfoFromMap(responseInfo),
          ),
        );
      },
      onAdFailedToPreload: (
        PreloaderProxy _,
        WirePreloadableFormat format,
        String preloadId,
        int code,
        String domain,
        String message,
        Map<String, Object?>? responseInfo,
      ) {
        final PreloadableAdFormat fmt = fromWirePreloadableFormat(format);
        final AdLoadFailureReason reason =
            PlatformErrorNormalizer.normalizeLoadErrorCode(
          platform: NativeAdPlatform.ios,
          code: code,
        );
        _preloadEventsController.add(
          AdFailedToPreloadEvent(
            preloadId: preloadId,
            format: fmt,
            error: PlatformErrorNormalizer.buildLoadException(
              reason: reason,
              adUnitId: preloadId,
              format: fmt.adFormat,
              message: message,
              responseInfo: responseInfoFromMap(responseInfo),
              rawPlatformCode: code,
              rawPlatformDomain: domain,
            ),
          ),
        );
      },
      onAdsExhausted: (
        PreloaderProxy _,
        WirePreloadableFormat format,
        String preloadId,
      ) {
        _preloadEventsController.add(
          AdsExhaustedEvent(
            preloadId: preloadId,
            format: fromWirePreloadableFormat(format),
          ),
        );
      },
    );
  }

  @override
  ConsentPlatform get consent => _consent;

  @override
  Stream<AppState> get appStateStream => _appStateController.stream;

  @override
  Stream<InitializationStatus> get adapterInitializationStream =>
      _adapterInitController.stream;

  @override
  Stream<PreloadEvent> get preloadEvents => _preloadEventsController.stream;

  @override
  void onAppStateChanged(WireAppState state) {
    if (!_appStateController.isClosed) {
      _appStateController.add(
        state == WireAppState.foreground
            ? AppState.foreground
            : AppState.background,
      );
    }
  }

  @override
  void onAdaptersInitialized(WireInitializationStatus status) {
    if (!_adapterInitController.isClosed) {
      _adapterInitController.add(fromWireInitStatus(status));
    }
  }

  @override
  Future<void> initialize({
    RequestConfiguration? requestConfiguration,
    bool disableMediationAdapterInitialization = false,
  }) async {
    try {
      await _coreApi.initialize(
        requestConfiguration == null
            ? null
            : toWireRequestConfig(requestConfiguration),
        disableMediationAdapterInitialization,
      );
    } on PlatformException catch (e) {
      if (e.code == 'app_id_missing') {
        throw AdConfigurationException(
          message: e.message ?? 'Missing GADApplicationIdentifier in Info.plist.',
          remediationHint:
              'Add GADApplicationIdentifier to ios/Runner/Info.plist.',
          documentationUri: Uri.parse(
            'https://developers.google.com/admob/flutter/quick-start',
          ),
          rawPlatformCode: 8,
          rawPlatformDomain: 'com.google.admob',
        );
      }
      rethrow;
    }
  }

  @override
  Future<PreflightCheckResult> runPreflightCheck() async =>
      fromWirePreflight(await _coreApi.runPreflightCheck());

  @override
  Future<String> getVersionString() => _coreApi.getVersionString();

  @override
  Future<void> updateRequestConfiguration(RequestConfiguration configuration) =>
      _coreApi.updateRequestConfiguration(toWireRequestConfig(configuration));

  @override
  Future<RequestConfiguration> getRequestConfiguration() async =>
      fromWireRequestConfig(await _coreApi.getRequestConfiguration());

  @override
  Future<void> setAppMuted(bool muted) => _coreApi.setAppMuted(muted);

  @override
  Future<void> setAppVolume(double volume) => _coreApi.setAppVolume(volume);

  @override
  Future<void> disableMediationInitialization() =>
      _coreApi.disableMediationInitialization();

  @override
  Future<void> openAdInspector() => _coreApi.openAdInspector();

  @override
  Future<void> openDebugMenu(String adUnitId) =>
      _coreApi.openDebugMenu(adUnitId);

  @override
  Future<void> registerWebView(int webViewId) =>
      _coreApi.registerWebView(webViewId);

  @override
  Future<AdSize> resolveLargeAnchoredAdaptiveBannerSize({
    required int width,
    AdOrientation orientation = AdOrientation.current,
  }) async =>
      fromWireAdSize(
        await _coreApi.resolveLargeAnchoredAdaptiveBannerSize(
          width,
          toWireOrientation(orientation),
        ),
      );

  @override
  Future<AdSize> resolveInlineAdaptiveBannerSize({
    required int width,
    AdOrientation orientation = AdOrientation.current,
    int? maxHeight,
  }) async =>
      fromWireAdSize(
        await _coreApi.resolveInlineAdaptiveBannerSize(
          width,
          toWireOrientation(orientation),
          maxHeight,
        ),
      );

  @override
  Future<AdLoadResult<BannerAdHandle>> loadBanner({
    required String adUnitId,
    required List<AdSize> sizes,
    AdRequest request = const AdRequest(),
  }) async {
    final Stopwatch sw = Stopwatch()..start();
    final StreamController<AdLifecycleEvent> events =
        StreamController<AdLifecycleEvent>.broadcast();

    final BannerAdProxy proxy = BannerAdProxy(
      pigeon_instanceManager: _instanceManager,
      onImpression: (BannerAdProxy _) {
        if (!events.isClosed) events.add(const AdImpressionEvent());
      },
      onClicked: (BannerAdProxy _) {
        if (!events.isClosed) events.add(const AdClickedEvent());
      },
      onPaid: (
        BannerAdProxy _,
        int valueMicros,
        WireValuePrecision precision,
        String currencyCode,
      ) {
        if (!events.isClosed) {
          events.add(
            AdPaidEvent(
              AdValue(
                valueMicros: valueMicros,
                precision: fromWirePrecision(precision),
                currencyCode: currencyCode,
              ),
            ),
          );
        }
      },
      onAppEvent: (BannerAdProxy _, String name, String data) {
        if (!events.isClosed) events.add(AdAppEvent(name: name, data: data));
      },
    );

    final Map<String, Object?> outcome = await proxy.load(
      adUnitId,
      sizes.map(adSizeToMap).toList(growable: false),
      adRequestToMap(request),
    );
    sw.stop();

    final Map<Object?, Object?>? errorMap =
        outcome['error'] as Map<Object?, Object?>?;
    if (errorMap != null) {
      await proxy.disposeAd();
      await events.close();
      return AdLoadFailed<BannerAdHandle>(
        loadExceptionFromIosMap(
          errorMap: errorMap,
          adUnitId: adUnitId,
          format: AdFormat.banner,
          latency: sw.elapsed,
        ),
      );
    }

    final ResponseInfo? responseInfo =
        responseInfoFromMap(outcome['responseInfo'] as Map<Object?, Object?>?);
    final AdSize fallbackSize = sizes.isNotEmpty ? sizes.first : AdSize.banner;
    final Map<Object?, Object?>? rawSize =
        outcome['resolvedSize'] as Map<Object?, Object?>?;
    final AdSize resolvedSize =
        rawSize != null ? adSizeFromMap(rawSize, fallbackSize) : fallbackSize;
    final int? identifier = _instanceManager.getIdentifier(proxy);

    return AdLoaded<BannerAdHandle>(
      _IosBannerAdHandle(
        proxy: proxy,
        pigeonIdentifier: identifier ?? 0,
        adUnitId: adUnitId,
        size: resolvedSize,
        isCollapsible: outcome['isCollapsible'] == true,
        responseInfo: responseInfo,
        eventsController: events,
      ),
      responseInfo: responseInfo,
      latency: sw.elapsed,
    );
  }

  @override
  Future<AdLoadResult<NativeAdHandle>> loadNative({
    required String adUnitId,
    AdRequest request = const AdRequest(),
    NativeAdOptions options = const NativeAdOptions(),
    NativeAdTemplate? template,
    NativeAdStyleData? style,
    String? factoryId,
    Map<String, Object?>? customOptions,
    double? initialWidth,
  }) async {
    final Stopwatch sw = Stopwatch()..start();
    final StreamController<AdLifecycleEvent> events =
        StreamController<AdLifecycleEvent>.broadcast();

    final NativeAdProxy proxy = NativeAdProxy(
      pigeon_instanceManager: _instanceManager,
      onImpression: (NativeAdProxy _) {
        if (!events.isClosed) events.add(const AdImpressionEvent());
      },
      onClicked: (NativeAdProxy _) {
        if (!events.isClosed) events.add(const AdClickedEvent());
      },
      onPaid: (
        NativeAdProxy _,
        int valueMicros,
        WireValuePrecision precision,
        String currencyCode,
      ) {
        if (!events.isClosed) {
          events.add(
            AdPaidEvent(
              AdValue(
                valueMicros: valueMicros,
                precision: fromWirePrecision(precision),
                currencyCode: currencyCode,
              ),
            ),
          );
        }
      },
      onOpened: (NativeAdProxy _) {
        if (!events.isClosed) events.add(const AdOpenedEvent());
      },
      onClosed: (NativeAdProxy _) {
        if (!events.isClosed) events.add(const AdClosedEvent());
      },
    );

    final Map<String, Object?> outcome = await proxy.load(
      adUnitId,
      adRequestToMap(request),
      nativeOptionsToMap(options),
      template == null ? null : toWireNativeTemplate(template),
      nativeStyleToMap(style),
      factoryId,
      customOptions,
      initialWidth,
    );
    sw.stop();

    final Map<Object?, Object?>? errorMap =
        outcome['error'] as Map<Object?, Object?>?;
    if (errorMap != null) {
      await proxy.disposeAd();
      await events.close();
      return AdLoadFailed<NativeAdHandle>(
        loadExceptionFromIosMap(
          errorMap: errorMap,
          adUnitId: adUnitId,
          format: AdFormat.native,
          latency: sw.elapsed,
        ),
      );
    }

    final ResponseInfo? responseInfo =
        responseInfoFromMap(outcome['responseInfo'] as Map<Object?, Object?>?);
    final double? intrinsicHeight =
        (outcome['intrinsicHeight'] as num?)?.toDouble();
    final int? identifier = _instanceManager.getIdentifier(proxy);

    return AdLoaded<NativeAdHandle>(
      _IosNativeAdHandle(
        proxy: proxy,
        pigeonIdentifier: identifier ?? 0,
        adUnitId: adUnitId,
        responseInfo: responseInfo,
        intrinsicHeight: intrinsicHeight,
        eventsController: events,
      ),
      responseInfo: responseInfo,
      latency: sw.elapsed,
    );
  }

  FullScreenAdProxy _createFullScreenProxy({
    required String adUnitId,
    required AdFormat format,
    required StreamController<AdLifecycleEvent> events,
  }) {
    return FullScreenAdProxy(
      pigeon_instanceManager: _instanceManager,
      onShowed: (FullScreenAdProxy _) {
        if (!events.isClosed) events.add(const AdShowedEvent());
      },
      onDismissed: (FullScreenAdProxy _) {
        if (!events.isClosed) events.add(const AdDismissedEvent());
      },
      onFailedToShow: (
        FullScreenAdProxy _,
        int code,
        String domain,
        String message,
      ) {
        if (!events.isClosed) {
          events.add(
            AdFailedToShowEvent(
              PlatformErrorNormalizer.buildPresentationException(
                reason: PlatformErrorNormalizer.normalizePresentationErrorCode(
                  platform: NativeAdPlatform.ios,
                  code: code,
                ),
                adUnitId: adUnitId,
                format: format,
                message: message,
                rawPlatformCode: code,
                rawPlatformDomain: domain,
              ),
            ),
          );
        }
      },
      onImpression: (FullScreenAdProxy _) {
        if (!events.isClosed) events.add(const AdImpressionEvent());
      },
      onClicked: (FullScreenAdProxy _) {
        if (!events.isClosed) events.add(const AdClickedEvent());
      },
      onPaid: (
        FullScreenAdProxy _,
        int valueMicros,
        WireValuePrecision precision,
        String currencyCode,
      ) {
        if (!events.isClosed) {
          events.add(
            AdPaidEvent(
              AdValue(
                valueMicros: valueMicros,
                precision: fromWirePrecision(precision),
                currencyCode: currencyCode,
              ),
            ),
          );
        }
      },
      onEarnedReward: (FullScreenAdProxy _, int amount, String type) {
        if (!events.isClosed) {
          events.add(
            AdEarnedRewardEvent(RewardItem(amount: amount, type: type)),
          );
        }
      },
      onAppEvent: (FullScreenAdProxy _, String name, String data) {
        if (!events.isClosed) events.add(AdAppEvent(name: name, data: data));
      },
    );
  }

  Future<AdLoadResult<FullScreenAdHandle>> _loadFullScreen({
    required AdFormat format,
    required String adUnitId,
    required AdRequest request,
  }) async {
    final Stopwatch sw = Stopwatch()..start();
    final StreamController<AdLifecycleEvent> events =
        StreamController<AdLifecycleEvent>.broadcast();
    final FullScreenAdProxy proxy = _createFullScreenProxy(
      adUnitId: adUnitId,
      format: format,
      events: events,
    );

    final Map<String, Object?> outcome = await proxy.load(
      toWireAdFormat(format),
      adUnitId,
      adRequestToMap(request),
    );
    sw.stop();

    final Map<Object?, Object?>? errorMap =
        outcome['error'] as Map<Object?, Object?>?;
    if (errorMap != null) {
      await proxy.disposeAd();
      await events.close();
      return AdLoadFailed<FullScreenAdHandle>(
        loadExceptionFromIosMap(
          errorMap: errorMap,
          adUnitId: adUnitId,
          format: format,
          latency: sw.elapsed,
        ),
      );
    }

    final ResponseInfo? responseInfo =
        responseInfoFromMap(outcome['responseInfo'] as Map<Object?, Object?>?);
    final RewardItem? rewardItem =
        rewardItemFromMap(outcome['rewardItem'] as Map<Object?, Object?>?);
    final int? identifier = _instanceManager.getIdentifier(proxy);

    return AdLoaded<FullScreenAdHandle>(
      _IosFullScreenAdHandle(
        proxy: proxy,
        pigeonIdentifier: identifier ?? 0,
        adUnitId: adUnitId,
        format: format,
        responseInfo: responseInfo,
        rewardItem: rewardItem,
        eventsController: events,
      ),
      responseInfo: responseInfo,
      latency: sw.elapsed,
    );
  }

  @override
  Future<AdLoadResult<FullScreenAdHandle>> loadInterstitial({
    required String adUnitId,
    AdRequest request = const AdRequest(),
  }) =>
      _loadFullScreen(
        format: AdFormat.interstitial,
        adUnitId: adUnitId,
        request: request,
      );

  @override
  Future<AdLoadResult<FullScreenAdHandle>> loadRewarded({
    required String adUnitId,
    AdRequest request = const AdRequest(),
  }) =>
      _loadFullScreen(
        format: AdFormat.rewarded,
        adUnitId: adUnitId,
        request: request,
      );

  @override
  Future<AdLoadResult<FullScreenAdHandle>> loadRewardedInterstitial({
    required String adUnitId,
    AdRequest request = const AdRequest(),
  }) =>
      _loadFullScreen(
        format: AdFormat.rewardedInterstitial,
        adUnitId: adUnitId,
        request: request,
      );

  @override
  Future<AdLoadResult<FullScreenAdHandle>> loadAppOpen({
    required String adUnitId,
    AdRequest request = const AdRequest(),
  }) =>
      _loadFullScreen(
        format: AdFormat.appOpen,
        adUnitId: adUnitId,
        request: request,
      );

  @override
  Future<bool> startPreloading({
    required PreloadableAdFormat format,
    required String preloadId,
    required String adUnitId,
    AdRequest request = const AdRequest(),
    int bufferSize = 2,
  }) =>
      _ensurePreloader().startPreloading(
        toWirePreloadableFormat(format),
        preloadId,
        adUnitId,
        adRequestToMap(request),
        bufferSize,
      );

  @override
  Future<FullScreenAdHandle?> pollPreloadedAd({
    required PreloadableAdFormat format,
    required String preloadId,
  }) async {
    final StreamController<AdLifecycleEvent> events =
        StreamController<AdLifecycleEvent>.broadcast();
    final FullScreenAdProxy proxy = _createFullScreenProxy(
      adUnitId: preloadId,
      format: format.adFormat,
      events: events,
    );
    final Map<String, Object?>? polled =
        await _ensurePreloader().pollPreloadedAd(
      toWirePreloadableFormat(format),
      preloadId,
      proxy,
    );
    if (polled == null) {
      await proxy.disposeAd();
      await events.close();
      return null;
    }

    final int? identifier = _instanceManager.getIdentifier(proxy);
    return _IosFullScreenAdHandle(
      proxy: proxy,
      pigeonIdentifier: identifier ?? 0,
      adUnitId: (polled['adUnitId'] as String?) ?? preloadId,
      format: format.adFormat,
      responseInfo:
          responseInfoFromMap(polled['responseInfo'] as Map<Object?, Object?>?),
      rewardItem:
          rewardItemFromMap(polled['rewardItem'] as Map<Object?, Object?>?),
      eventsController: events,
    );
  }

  @override
  Future<ResponseInfo?> peekPreloadedResponseInfo({
    required PreloadableAdFormat format,
    required String preloadId,
  }) async =>
      responseInfoFromMap(
        await _ensurePreloader().peekPreloadedResponseInfo(
          toWirePreloadableFormat(format),
          preloadId,
        ),
      );

  @override
  Future<bool> isPreloadedAdAvailable({
    required PreloadableAdFormat format,
    required String preloadId,
  }) =>
      _ensurePreloader().isPreloadedAdAvailable(
        toWirePreloadableFormat(format),
        preloadId,
      );

  @override
  Future<int> getNumPreloadedAdsAvailable({
    required PreloadableAdFormat format,
    required String preloadId,
  }) =>
      _ensurePreloader().getNumPreloadedAdsAvailable(
        toWirePreloadableFormat(format),
        preloadId,
      );

  @override
  Future<void> destroyPreloader({
    required PreloadableAdFormat format,
    required String preloadId,
  }) =>
      _ensurePreloader().destroyPreloader(
        toWirePreloadableFormat(format),
        preloadId,
      );

  @override
  Future<void> destroyAllPreloaders({required PreloadableAdFormat format}) =>
      _ensurePreloader().destroyAllPreloaders(toWirePreloadableFormat(format));
}

final class _IosConsentPlatform implements ConsentPlatform {
  _IosConsentPlatform(this._coreApi);

  final GoogleAdsCoreHostApi _coreApi;

  Never _rethrowConsentError(PlatformException e) {
    final int code = int.tryParse(e.code) ?? -1;
    throw PlatformErrorNormalizer.buildConsentException(
      reason: PlatformErrorNormalizer.normalizeConsentErrorCode(
        platform: NativeAdPlatform.ios,
        code: code,
      ),
      message: e.message ?? 'UMP consent operation failed.',
      rawPlatformCode: code,
      rawPlatformDomain: 'com.google.ump',
    );
  }

  @override
  Future<void> requestConsentInfoUpdate(ConsentRequestOptions options) async {
    try {
      await _coreApi.requestConsentInfoUpdate(toWireConsentOptions(options));
    } on PlatformException catch (e) {
      _rethrowConsentError(e);
    }
  }

  @override
  Future<void> loadAndShowConsentFormIfRequired() async {
    try {
      await _coreApi.loadAndShowConsentFormIfRequired();
    } on PlatformException catch (e) {
      _rethrowConsentError(e);
    }
  }

  @override
  Future<void> showPrivacyOptionsForm() async {
    try {
      await _coreApi.showPrivacyOptionsForm();
    } on PlatformException catch (e) {
      _rethrowConsentError(e);
    }
  }

  @override
  Future<bool> canRequestAds() => _coreApi.canRequestAds();

  @override
  Future<ConsentStatus> getConsentStatus() async =>
      fromWireConsentStatus(await _coreApi.getConsentStatus());

  @override
  Future<PrivacyOptionsRequirementStatus>
      getPrivacyOptionsRequirementStatus() async => fromWirePrivacyStatus(
            await _coreApi.getPrivacyOptionsRequirementStatus(),
          );

  @override
  Future<void> reset() => _coreApi.resetConsent();
}

final class _IosBannerAdHandle extends BannerAdHandle {
  _IosBannerAdHandle({
    required this.proxy,
    required this.pigeonIdentifier,
    required this.adUnitId,
    required this.size,
    required this.isCollapsible,
    required this.responseInfo,
    required StreamController<AdLifecycleEvent> eventsController,
  }) : _eventsController = eventsController;

  final BannerAdProxy proxy;
  final int pigeonIdentifier;

  @override
  String get instanceId => 'ios-banner-$pigeonIdentifier';

  @override
  final String adUnitId;

  @override
  final AdSize size;

  @override
  final bool isCollapsible;

  @override
  final ResponseInfo? responseInfo;

  final StreamController<AdLifecycleEvent> _eventsController;
  bool _disposed = false;

  @override
  bool get isDisposed => _disposed;

  @override
  Stream<AdLifecycleEvent> get events => _eventsController.stream;

  @override
  Widget buildPlatformView(BuildContext context, {Key? key}) {
    return UiKitView(
      key: key ?? ValueKey<int>(pigeonIdentifier),
      viewType: _kPlatformViewType,
      creationParams: pigeonIdentifier,
      creationParamsCodec: const StandardMessageCodec(),
    );
  }

  @override
  Future<void> dispose() async {
    if (_disposed) return;
    _disposed = true;
    await proxy.disposeAd();
    await _eventsController.close();
  }
}

final class _IosNativeAdHandle extends NativeAdHandle {
  _IosNativeAdHandle({
    required this.proxy,
    required this.pigeonIdentifier,
    required this.adUnitId,
    required this.responseInfo,
    required double? intrinsicHeight,
    required StreamController<AdLifecycleEvent> eventsController,
  })  : _intrinsicHeight = intrinsicHeight,
        _eventsController = eventsController;

  final NativeAdProxy proxy;
  final int pigeonIdentifier;

  @override
  String get instanceId => 'ios-native-$pigeonIdentifier';

  @override
  final String adUnitId;

  @override
  final ResponseInfo? responseInfo;

  double? _intrinsicHeight;
  final StreamController<AdLifecycleEvent> _eventsController;
  bool _disposed = false;

  @override
  double? get intrinsicHeight => _intrinsicHeight;

  @override
  bool get isDisposed => _disposed;

  @override
  Stream<AdLifecycleEvent> get events => _eventsController.stream;

  @override
  Future<double?> measureHeight(double width) async {
    if (_disposed) return _intrinsicHeight;
    final double? measured = await proxy.measureHeight(width);
    if (measured != null && measured > 0) {
      _intrinsicHeight = measured;
    }
    return _intrinsicHeight;
  }

  @override
  Widget buildPlatformView(BuildContext context, {Key? key}) {
    return UiKitView(
      key: key ?? ValueKey<int>(pigeonIdentifier),
      viewType: _kPlatformViewType,
      creationParams: pigeonIdentifier,
      creationParamsCodec: const StandardMessageCodec(),
    );
  }

  @override
  Future<void> dispose() async {
    if (_disposed) return;
    _disposed = true;
    await proxy.disposeAd();
    await _eventsController.close();
  }
}

final class _IosFullScreenAdHandle extends FullScreenAdHandle {
  _IosFullScreenAdHandle({
    required this.proxy,
    required this.pigeonIdentifier,
    required this.adUnitId,
    required this.format,
    required this.responseInfo,
    required this.rewardItem,
    required StreamController<AdLifecycleEvent> eventsController,
  }) : _eventsController = eventsController;

  final FullScreenAdProxy proxy;
  final int pigeonIdentifier;

  @override
  String get instanceId => 'ios-${format.name}-$pigeonIdentifier';

  @override
  final String adUnitId;

  @override
  final AdFormat format;

  @override
  final ResponseInfo? responseInfo;

  @override
  final RewardItem? rewardItem;

  final StreamController<AdLifecycleEvent> _eventsController;
  bool _disposed = false;

  @override
  bool get isDisposed => _disposed;

  @override
  Stream<AdLifecycleEvent> get events => _eventsController.stream;

  @override
  Future<void> setImmersiveMode(bool enabled) => proxy.setImmersiveMode(enabled);

  @override
  Future<void> setServerSideVerificationOptions(
    ServerSideVerificationOptions options,
  ) =>
      proxy.setServerSideVerificationOptions(options.userId, options.customData);

  @override
  Future<void> show() => proxy.show();

  @override
  Future<void> dispose() async {
    if (_disposed) return;
    _disposed = true;
    await proxy.disposeAd();
    await _eventsController.close();
  }
}
