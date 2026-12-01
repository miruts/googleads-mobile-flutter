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
import 'dart:collection';

import 'package:flutter/widgets.dart';

import 'google_mobile_ads_platform_interface.dart';

/// In-memory [ConsentPlatform] for deterministic unit and widget tests.
class FakeConsentPlatform implements ConsentPlatform {
  bool canRequestAdsValue = true;
  ConsentStatus consentStatusValue = ConsentStatus.obtained;
  PrivacyOptionsRequirementStatus privacyOptionsStatusValue =
      PrivacyOptionsRequirementStatus.notRequired;

  AdConsentException? nextUpdateError;
  AdConsentException? nextFormError;

  int requestUpdateCount = 0;
  int loadAndShowFormCount = 0;
  int showPrivacyOptionsCount = 0;
  int resetCount = 0;
  ConsentRequestOptions? lastRequestOptions;

  @override
  Future<void> requestConsentInfoUpdate(ConsentRequestOptions options) async {
    requestUpdateCount++;
    lastRequestOptions = options;
    if (nextUpdateError != null) {
      final AdConsentException err = nextUpdateError!;
      nextUpdateError = null;
      throw err;
    }
  }

  @override
  Future<void> loadAndShowConsentFormIfRequired() async {
    loadAndShowFormCount++;
    if (nextFormError != null) {
      final AdConsentException err = nextFormError!;
      nextFormError = null;
      throw err;
    }
    if (consentStatusValue == ConsentStatus.required) {
      consentStatusValue = ConsentStatus.obtained;
      canRequestAdsValue = true;
    }
  }

  @override
  Future<void> showPrivacyOptionsForm() async {
    showPrivacyOptionsCount++;
    if (nextFormError != null) {
      final AdConsentException err = nextFormError!;
      nextFormError = null;
      throw err;
    }
  }

  @override
  Future<bool> canRequestAds() async => canRequestAdsValue;

  @override
  Future<ConsentStatus> getConsentStatus() async => consentStatusValue;

  @override
  Future<PrivacyOptionsRequirementStatus>
      getPrivacyOptionsRequirementStatus() async => privacyOptionsStatusValue;

  @override
  Future<void> reset() async {
    resetCount++;
    canRequestAdsValue = false;
    consentStatusValue = ConsentStatus.required;
    privacyOptionsStatusValue = PrivacyOptionsRequirementStatus.required;
  }
}

/// Fake banner ad handle rendering a deterministic placeholder container.
class FakeBannerAdHandle extends BannerAdHandle {
  FakeBannerAdHandle({
    required this.instanceId,
    required this.adUnitId,
    required this.size,
    this.isCollapsible = false,
    this.responseInfo,
  });

  @override
  final String instanceId;

  @override
  final String adUnitId;

  @override
  final AdSize size;

  @override
  final bool isCollapsible;

  @override
  final ResponseInfo? responseInfo;

  final StreamController<AdLifecycleEvent> _events =
      StreamController<AdLifecycleEvent>.broadcast();
  bool _disposed = false;

  @override
  bool get isDisposed => _disposed;

  @override
  Stream<AdLifecycleEvent> get events => _events.stream;

  void emitEvent(AdLifecycleEvent event) {
    if (!_disposed && !_events.isClosed) {
      _events.add(event);
    }
  }

  @override
  Widget buildPlatformView(BuildContext context, {Key? key}) {
    return SizedBox(
      key: key ?? ValueKey<String>('fake-banner-$instanceId'),
      width: size.width > 0 ? size.width.toDouble() : double.infinity,
      height: size.height > 0 ? size.height.toDouble() : 60,
      child: Center(child: Text('FakeBanner($adUnitId)')),
    );
  }

  @override
  Future<void> dispose() async {
    if (_disposed) return;
    _disposed = true;
    await _events.close();
  }
}

/// Fake native ad handle reporting deterministic intrinsic layout heights.
class FakeNativeAdHandle extends NativeAdHandle {
  FakeNativeAdHandle({
    required this.instanceId,
    required this.adUnitId,
    this.template,
    this.factoryId,
    this.responseInfo,
    double? intrinsicHeight,
  }) : _intrinsicHeight = intrinsicHeight ?? _defaultHeightFor(template);

  static double _defaultHeightFor(NativeAdTemplate? template) {
    return switch (template) {
      NativeAdTemplate.bannerStrip => 72,
      NativeAdTemplate.compactRow => 96,
      NativeAdTemplate.horizontalSplit => 140,
      NativeAdTemplate.cardMediaTop => 312,
      NativeAdTemplate.cardMediaBottom => 312,
      NativeAdTemplate.videoSpotlight => 340,
      null => 280,
    };
  }

  @override
  final String instanceId;

  @override
  final String adUnitId;

  final NativeAdTemplate? template;
  final String? factoryId;

  @override
  final ResponseInfo? responseInfo;

  double? _intrinsicHeight;
  final StreamController<AdLifecycleEvent> _events =
      StreamController<AdLifecycleEvent>.broadcast();
  bool _disposed = false;

  @override
  double? get intrinsicHeight => _intrinsicHeight;

  @override
  bool get isDisposed => _disposed;

  @override
  Stream<AdLifecycleEvent> get events => _events.stream;

  void emitEvent(AdLifecycleEvent event) {
    if (event is AdHeightChangedEvent) {
      _intrinsicHeight = event.height;
    }
    if (!_disposed && !_events.isClosed) {
      _events.add(event);
    }
  }

  @override
  Future<double?> measureHeight(double width) async {
    return _intrinsicHeight;
  }

  @override
  Widget buildPlatformView(BuildContext context, {Key? key}) {
    return SizedBox(
      key: key ?? ValueKey<String>('fake-native-$instanceId'),
      width: double.infinity,
      height: _intrinsicHeight ?? 280,
      child: Center(
        child: Text(
          'FakeNative(${template?.name ?? factoryId ?? 'custom'})',
        ),
      ),
    );
  }

  @override
  Future<void> dispose() async {
    if (_disposed) return;
    _disposed = true;
    await _events.close();
  }
}

/// Fake full-screen ad handle with configurable show outcomes and rewards.
class FakeFullScreenAdHandle extends FullScreenAdHandle {
  FakeFullScreenAdHandle({
    required this.instanceId,
    required this.adUnitId,
    required this.format,
    this.responseInfo,
    this.rewardItem,
    this.autoDismissOnShow = true,
    this.autoEarnRewardOnShow = true,
    this.autoPaidValue,
    this.showFailure,
  });

  @override
  final String instanceId;

  @override
  final String adUnitId;

  @override
  final AdFormat format;

  @override
  final ResponseInfo? responseInfo;

  @override
  final RewardItem? rewardItem;

  bool autoDismissOnShow;
  bool autoEarnRewardOnShow;
  AdValue? autoPaidValue;
  AdPresentationException? showFailure;

  bool immersiveMode = false;
  ServerSideVerificationOptions? ssvOptions;
  int showCount = 0;

  final StreamController<AdLifecycleEvent> _events =
      StreamController<AdLifecycleEvent>.broadcast();
  bool _disposed = false;

  @override
  bool get isDisposed => _disposed;

  @override
  Stream<AdLifecycleEvent> get events => _events.stream;

  void emitEvent(AdLifecycleEvent event) {
    if (!_disposed && !_events.isClosed) {
      _events.add(event);
    }
  }

  @override
  Future<void> setImmersiveMode(bool enabled) async {
    immersiveMode = enabled;
  }

  @override
  Future<void> setServerSideVerificationOptions(
    ServerSideVerificationOptions options,
  ) async {
    ssvOptions = options;
  }

  @override
  Future<void> show() async {
    showCount++;
    if (showFailure != null) {
      emitEvent(AdFailedToShowEvent(showFailure!));
      return;
    }
    emitEvent(const AdShowedEvent());
    emitEvent(const AdImpressionEvent());
    if (autoPaidValue != null) {
      emitEvent(AdPaidEvent(autoPaidValue!));
    }
    if (autoEarnRewardOnShow && rewardItem != null) {
      emitEvent(AdEarnedRewardEvent(rewardItem!));
    }
    if (autoDismissOnShow) {
      emitEvent(const AdDismissedEvent());
    }
  }

  @override
  Future<void> dispose() async {
    if (_disposed) return;
    _disposed = true;
    await _events.close();
  }
}

class _FakePreloadBuffer {
  _FakePreloadBuffer({
    required this.format,
    required this.preloadId,
    required this.adUnitId,
    required this.bufferSize,
  });

  final PreloadableAdFormat format;
  final String preloadId;
  final String adUnitId;
  final int bufferSize;
  final Queue<FakeFullScreenAdHandle> queue = Queue<FakeFullScreenAdHandle>();
}

/// First-class fake [GoogleAdsPlatform] shipped in `package:google_mobile_ads_platform_interface/testing.dart`.
///
/// Enables fast, deterministic unit and widget tests for every ad format,
/// preloader buffer, waterfall report, reward flow, error reason, and consent
/// transition without mocking binary codecs or native channels.
class FakeGoogleAdsPlatform extends GoogleAdsPlatform {
  FakeGoogleAdsPlatform({
    FakeConsentPlatform? consentPlatform,
    this.enableSyncCapabilities = false,
  }) : consent = consentPlatform ?? FakeConsentPlatform();

  @override
  final FakeConsentPlatform consent;

  final bool enableSyncCapabilities;

  @override
  SyncCapabilities? get syncCapabilities =>
      enableSyncCapabilities ? _FakeSyncCapabilities(this) : null;

  final StreamController<AppState> _appStateController =
      StreamController<AppState>.broadcast();
  final StreamController<InitializationStatus> _adapterInitController =
      StreamController<InitializationStatus>.broadcast();
  final StreamController<PreloadEvent> _preloadEventsController =
      StreamController<PreloadEvent>.broadcast();

  @override
  Stream<AppState> get appStateStream => _appStateController.stream;

  @override
  Stream<InitializationStatus> get adapterInitializationStream =>
      _adapterInitController.stream;

  @override
  Stream<PreloadEvent> get preloadEvents => _preloadEventsController.stream;

  int _nextId = 1;
  bool initialized = false;
  int initializeCount = 0;
  bool appMuted = false;
  double appVolume = 1.0;
  bool mediationInitDisabled = false;
  int adInspectorOpenCount = 0;
  String? lastDebugMenuAdUnitId;
  final List<int> registeredWebViewIds = <int>[];

  RequestConfiguration requestConfiguration = const RequestConfiguration();
  String versionString = '10.0.0-fake';
  PreflightCheckResult preflightResult = const PreflightCheckResult(
    hasApplicationId: true,
    applicationId: 'ca-app-pub-3940256099942544~3347511713',
  );
  InitializationStatus initializationStatus = const InitializationStatus(
    adapterStatuses: <String, AdapterInitStatus>{
      'com.google.android.libraries.ads.mobile.sdk.MobileAds':
          AdapterInitStatus(
        state: AdapterInitializationState.ready,
        description: 'Fake Decagon SDK ready',
        latencyMillis: 12,
      ),
    },
  );

  /// Optional scripted failures keyed by format or ad unit ID.
  final Map<AdFormat, AdLoadFailureReason> scriptedFormatFailures =
      <AdFormat, AdLoadFailureReason>{};
  final Map<String, AdLoadFailureReason> scriptedAdUnitFailures =
      <String, AdLoadFailureReason>{};

  /// Optional scripted presentation failure applied to created full-screen ads.
  AdPresentationException? nextShowFailure;

  /// Controls whether rewarded ads automatically grant rewards on `show()`.
  bool autoEarnRewardOnShow = true;
  bool autoDismissOnShow = true;
  bool autoReplenishPreloaders = true;
  RewardItem defaultReward = const RewardItem(amount: 10, type: 'coins');
  AdValue defaultPaidValue = const AdValue(
    valueMicros: 2500,
    precision: ValuePrecision.estimated,
    currencyCode: 'USD',
  );
  Duration simulatedLoadLatency = Duration.zero;

  final List<FakeBannerAdHandle> createdBanners = <FakeBannerAdHandle>[];
  final List<FakeNativeAdHandle> createdNatives = <FakeNativeAdHandle>[];
  final List<FakeFullScreenAdHandle> createdFullScreenAds =
      <FakeFullScreenAdHandle>[];
  final Map<String, _FakePreloadBuffer> _preloadBuffers =
      <String, _FakePreloadBuffer>{};

  String _bufferKey(PreloadableAdFormat format, String preloadId) =>
      '${format.name}::$preloadId';

  ResponseInfo defaultResponseInfo(String adUnitId) {
    final AdapterResponseInfo adapter = AdapterResponseInfo(
      adapterClassName: 'com.google.ads.mediation.admob.AdMobAdapter',
      latencyMillis: 48,
      adSourceName: 'Google AdMob',
      adSourceId: '5450213213286189855',
      adSourceInstanceName: 'AdMob ($adUnitId)',
    );
    return ResponseInfo(
      responseId: 'fake-resp-${_nextId++}',
      mediationAdapterClassName: adapter.adapterClassName,
      adapterResponses: <AdapterResponseInfo>[adapter],
      loadedAdapterResponseInfo: adapter,
    );
  }

  /// Emits an [AppState] transition (foreground/background).
  void emitAppState(AppState state) {
    if (!_appStateController.isClosed) {
      _appStateController.add(state);
    }
  }

  AdLoadFailureReason? _failureFor(AdFormat format, String adUnitId) {
    return scriptedAdUnitFailures[adUnitId] ?? scriptedFormatFailures[format];
  }

  AdLoadException _makeLoadFailure({
    required AdLoadFailureReason reason,
    required String adUnitId,
    required AdFormat format,
  }) {
    final ResponseInfo info = ResponseInfo(
      responseId: 'fake-fail-${_nextId++}',
      adapterResponses: <AdapterResponseInfo>[
        AdapterResponseInfo(
          adapterClassName: 'com.google.ads.mediation.applovin.AppLovinAdapter',
          latencyMillis: 112,
          adSourceName: 'AppLovin',
          error: const AdapterError(
            code: 3,
            domain: 'com.applovin',
            message: 'No fill',
          ),
        ),
        AdapterResponseInfo(
          adapterClassName: 'com.google.ads.mediation.admob.AdMobAdapter',
          latencyMillis: 84,
          adSourceName: 'Google AdMob',
          error: AdapterError(
            code: 3,
            domain: 'com.google.android.libraries.ads.mobile.sdk',
            message: reason.name,
          ),
        ),
      ],
    );
    return PlatformErrorNormalizer.buildLoadException(
      reason: reason,
      adUnitId: adUnitId,
      format: format,
      message: 'Simulated load failure (${reason.name})',
      latency: const Duration(milliseconds: 196),
      responseInfo: info,
      rawPlatformCode: 3,
      rawPlatformDomain: 'fake.google.mobile.ads',
    );
  }

  /// When set, `initialize()` suspends Phase 1 until this completer resolves.
  Completer<void>? pendingInitializeGate;

  /// When true, Phase 2 adapter readiness is deferred until
  /// [completeAdapterInitialization] is called.
  bool deferAdapterInitialization = false;

  /// Emits Phase 2 adapter initialization status onto
  /// [adapterInitializationStream].
  void completeAdapterInitialization([InitializationStatus? status]) {
    if (!_adapterInitController.isClosed) {
      _adapterInitController.add(status ?? initializationStatus);
    }
  }

  @override
  Future<void> initialize({
    RequestConfiguration? requestConfiguration,
    bool disableMediationAdapterInitialization = false,
  }) async {
    initializeCount++;
    if (requestConfiguration != null) {
      this.requestConfiguration = requestConfiguration;
    }
    if (disableMediationAdapterInitialization) {
      mediationInitDisabled = true;
    }
    if (pendingInitializeGate != null) {
      await pendingInitializeGate!.future;
    }
    initialized = true;
    if (!deferAdapterInitialization) {
      completeAdapterInitialization();
    }
  }

  @override
  Future<PreflightCheckResult> runPreflightCheck() async => preflightResult;

  @override
  Future<String> getVersionString() async => versionString;

  @override
  Future<void> updateRequestConfiguration(
    RequestConfiguration configuration,
  ) async {
    requestConfiguration = configuration;
  }

  @override
  Future<RequestConfiguration> getRequestConfiguration() async =>
      requestConfiguration;

  @override
  Future<void> setAppMuted(bool muted) async {
    appMuted = muted;
  }

  @override
  Future<void> setAppVolume(double volume) async {
    appVolume = volume;
  }

  @override
  Future<void> disableMediationInitialization() async {
    mediationInitDisabled = true;
  }

  @override
  Future<void> openAdInspector() async {
    adInspectorOpenCount++;
  }

  @override
  Future<void> openDebugMenu(String adUnitId) async {
    lastDebugMenuAdUnitId = adUnitId;
  }

  @override
  Future<void> registerWebView(int webViewId) async {
    registeredWebViewIds.add(webViewId);
  }

  AdSize _computeAdaptiveSize(int width, AdOrientation orientation) {
    final int clamped = width <= 0 ? 320 : width;
    final int height = clamped >= 728
        ? 90
        : (clamped >= 468 ? 60 : (clamped * 0.16).round().clamp(50, 90));
    return AdSize.largeAnchoredAdaptive(
      width: clamped,
      height: height,
      orientation: orientation,
    );
  }

  @override
  Future<AdSize> resolveLargeAnchoredAdaptiveBannerSize({
    required int width,
    AdOrientation orientation = AdOrientation.current,
  }) async {
    return _computeAdaptiveSize(width, orientation);
  }

  @override
  Future<AdSize> resolveInlineAdaptiveBannerSize({
    required int width,
    AdOrientation orientation = AdOrientation.current,
    int? maxHeight,
  }) async {
    final int clampedWidth = width <= 0 ? 320 : width;
    final int resolvedHeight =
        maxHeight != null ? maxHeight.clamp(50, 300) : 250;
    return AdSize.inlineAdaptive(
      width: clampedWidth,
      height: resolvedHeight,
      orientation: orientation,
      maxHeight: maxHeight,
    );
  }

  @override
  Future<AdLoadResult<BannerAdHandle>> loadBanner({
    required String adUnitId,
    required List<AdSize> sizes,
    AdRequest request = const AdRequest(),
  }) async {
    if (simulatedLoadLatency > Duration.zero) {
      await Future<void>.delayed(simulatedLoadLatency);
    }
    final AdLoadFailureReason? failure = _failureFor(AdFormat.banner, adUnitId);
    if (failure != null) {
      return AdLoadFailed<BannerAdHandle>(
        _makeLoadFailure(
          reason: failure,
          adUnitId: adUnitId,
          format: AdFormat.banner,
        ),
      );
    }
    final ResponseInfo info = defaultResponseInfo(adUnitId);
    final FakeBannerAdHandle handle = FakeBannerAdHandle(
      instanceId: 'banner-${_nextId++}',
      adUnitId: adUnitId,
      size: sizes.isNotEmpty ? sizes.first : AdSize.banner,
      responseInfo: info,
    );
    createdBanners.add(handle);
    return AdLoaded<BannerAdHandle>(
      handle,
      responseInfo: info,
      latency: const Duration(milliseconds: 42),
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
    if (simulatedLoadLatency > Duration.zero) {
      await Future<void>.delayed(simulatedLoadLatency);
    }
    final AdLoadFailureReason? failure = _failureFor(AdFormat.native, adUnitId);
    if (failure != null) {
      return AdLoadFailed<NativeAdHandle>(
        _makeLoadFailure(
          reason: failure,
          adUnitId: adUnitId,
          format: AdFormat.native,
        ),
      );
    }
    final ResponseInfo info = defaultResponseInfo(adUnitId);
    final FakeNativeAdHandle handle = FakeNativeAdHandle(
      instanceId: 'native-${_nextId++}',
      adUnitId: adUnitId,
      template: template,
      factoryId: factoryId,
      responseInfo: info,
    );
    createdNatives.add(handle);
    return AdLoaded<NativeAdHandle>(
      handle,
      responseInfo: info,
      latency: const Duration(milliseconds: 65),
    );
  }

  Future<AdLoadResult<FullScreenAdHandle>> _loadFullScreen({
    required AdFormat format,
    required String adUnitId,
  }) async {
    if (simulatedLoadLatency > Duration.zero) {
      await Future<void>.delayed(simulatedLoadLatency);
    }
    final AdLoadFailureReason? failure = _failureFor(format, adUnitId);
    if (failure != null) {
      return AdLoadFailed<FullScreenAdHandle>(
        _makeLoadFailure(reason: failure, adUnitId: adUnitId, format: format),
      );
    }
    final FakeFullScreenAdHandle handle = _createFullScreenHandle(
      format: format,
      adUnitId: adUnitId,
    );
    return AdLoaded<FullScreenAdHandle>(
      handle,
      responseInfo: handle.responseInfo,
      latency: const Duration(milliseconds: 58),
    );
  }

  FakeFullScreenAdHandle _createFullScreenHandle({
    required AdFormat format,
    required String adUnitId,
  }) {
    final bool isRewarded =
        format == AdFormat.rewarded || format == AdFormat.rewardedInterstitial;
    final FakeFullScreenAdHandle handle = FakeFullScreenAdHandle(
      instanceId: '${format.name}-${_nextId++}',
      adUnitId: adUnitId,
      format: format,
      responseInfo: defaultResponseInfo(adUnitId),
      rewardItem: isRewarded ? defaultReward : null,
      autoDismissOnShow: autoDismissOnShow,
      autoEarnRewardOnShow: autoEarnRewardOnShow,
      autoPaidValue: defaultPaidValue,
      showFailure: nextShowFailure,
    );
    nextShowFailure = null;
    createdFullScreenAds.add(handle);
    return handle;
  }

  @override
  Future<AdLoadResult<FullScreenAdHandle>> loadInterstitial({
    required String adUnitId,
    AdRequest request = const AdRequest(),
  }) =>
      _loadFullScreen(format: AdFormat.interstitial, adUnitId: adUnitId);

  @override
  Future<AdLoadResult<FullScreenAdHandle>> loadRewarded({
    required String adUnitId,
    AdRequest request = const AdRequest(),
  }) =>
      _loadFullScreen(format: AdFormat.rewarded, adUnitId: adUnitId);

  @override
  Future<AdLoadResult<FullScreenAdHandle>> loadRewardedInterstitial({
    required String adUnitId,
    AdRequest request = const AdRequest(),
  }) =>
      _loadFullScreen(
        format: AdFormat.rewardedInterstitial,
        adUnitId: adUnitId,
      );

  @override
  Future<AdLoadResult<FullScreenAdHandle>> loadAppOpen({
    required String adUnitId,
    AdRequest request = const AdRequest(),
  }) =>
      _loadFullScreen(format: AdFormat.appOpen, adUnitId: adUnitId);

  void _fillBuffer(_FakePreloadBuffer buffer) {
    final AdLoadFailureReason? failure =
        _failureFor(buffer.format.adFormat, buffer.adUnitId);
    if (failure != null) {
      if (!_preloadEventsController.isClosed) {
        _preloadEventsController.add(
          AdFailedToPreloadEvent(
            preloadId: buffer.preloadId,
            format: buffer.format,
            error: _makeLoadFailure(
              reason: failure,
              adUnitId: buffer.adUnitId,
              format: buffer.format.adFormat,
            ),
          ),
        );
      }
      return;
    }
    while (buffer.queue.length < buffer.bufferSize) {
      final FakeFullScreenAdHandle handle = _createFullScreenHandle(
        format: buffer.format.adFormat,
        adUnitId: buffer.adUnitId,
      );
      buffer.queue.addLast(handle);
      if (!_preloadEventsController.isClosed) {
        _preloadEventsController.add(
          AdPreloadedEvent(
            preloadId: buffer.preloadId,
            format: buffer.format,
            responseInfo: handle.responseInfo,
          ),
        );
      }
    }
  }

  @override
  Future<bool> startPreloading({
    required PreloadableAdFormat format,
    required String preloadId,
    required String adUnitId,
    AdRequest request = const AdRequest(),
    int bufferSize = 2,
  }) async {
    final _FakePreloadBuffer buffer = _FakePreloadBuffer(
      format: format,
      preloadId: preloadId,
      adUnitId: adUnitId,
      bufferSize: bufferSize < 1 ? 1 : bufferSize,
    );
    _preloadBuffers[_bufferKey(format, preloadId)] = buffer;
    _fillBuffer(buffer);
    return true;
  }

  @override
  Future<FullScreenAdHandle?> pollPreloadedAd({
    required PreloadableAdFormat format,
    required String preloadId,
  }) async {
    final _FakePreloadBuffer? buffer =
        _preloadBuffers[_bufferKey(format, preloadId)];
    if (buffer == null || buffer.queue.isEmpty) {
      return null;
    }
    final FakeFullScreenAdHandle ad = buffer.queue.removeFirst();
    if (buffer.queue.isEmpty && !_preloadEventsController.isClosed) {
      _preloadEventsController.add(
        AdsExhaustedEvent(preloadId: preloadId, format: format),
      );
    }
    if (autoReplenishPreloaders) {
      scheduleMicrotask(() {
        if (_preloadBuffers.containsKey(_bufferKey(format, preloadId))) {
          _fillBuffer(buffer);
        }
      });
    }
    return ad;
  }

  @override
  Future<ResponseInfo?> peekPreloadedResponseInfo({
    required PreloadableAdFormat format,
    required String preloadId,
  }) async {
    final _FakePreloadBuffer? buffer =
        _preloadBuffers[_bufferKey(format, preloadId)];
    if (buffer == null || buffer.queue.isEmpty) {
      return null;
    }
    return buffer.queue.first.responseInfo;
  }

  @override
  Future<bool> isPreloadedAdAvailable({
    required PreloadableAdFormat format,
    required String preloadId,
  }) async {
    final _FakePreloadBuffer? buffer =
        _preloadBuffers[_bufferKey(format, preloadId)];
    return buffer != null && buffer.queue.isNotEmpty;
  }

  @override
  Future<int> getNumPreloadedAdsAvailable({
    required PreloadableAdFormat format,
    required String preloadId,
  }) async {
    final _FakePreloadBuffer? buffer =
        _preloadBuffers[_bufferKey(format, preloadId)];
    return buffer?.queue.length ?? 0;
  }

  @override
  Future<void> destroyPreloader({
    required PreloadableAdFormat format,
    required String preloadId,
  }) async {
    final _FakePreloadBuffer? removed =
        _preloadBuffers.remove(_bufferKey(format, preloadId));
    if (removed != null) {
      for (final FakeFullScreenAdHandle handle in removed.queue) {
        await handle.dispose();
      }
      removed.queue.clear();
    }
  }

  @override
  Future<void> destroyAllPreloaders({
    required PreloadableAdFormat format,
  }) async {
    final List<String> matchingKeys = _preloadBuffers.entries
        .where((MapEntry<String, _FakePreloadBuffer> e) =>
            e.value.format == format)
        .map((MapEntry<String, _FakePreloadBuffer> e) => e.key)
        .toList();
    for (final String key in matchingKeys) {
      final _FakePreloadBuffer? removed = _preloadBuffers.remove(key);
      if (removed != null) {
        for (final FakeFullScreenAdHandle handle in removed.queue) {
          await handle.dispose();
        }
      }
    }
  }

  Future<void> close() async {
    await _appStateController.close();
    await _adapterInitController.close();
    await _preloadEventsController.close();
  }
}

final class _FakeSyncCapabilities implements SyncCapabilities {
  _FakeSyncCapabilities(this._platform);

  final FakeGoogleAdsPlatform _platform;

  @override
  AdSize resolveLargeAnchoredAdaptiveBannerSizeSync({
    required int width,
    AdOrientation orientation = AdOrientation.current,
  }) {
    return _platform._computeAdaptiveSize(width, orientation);
  }

  @override
  bool canRequestAdsSync() => _platform.consent.canRequestAdsValue;

  @override
  bool isPreloadedAdAvailableSync({
    required PreloadableAdFormat format,
    required String preloadId,
  }) {
    final _FakePreloadBuffer? buffer =
        _platform._preloadBuffers[_platform._bufferKey(format, preloadId)];
    return buffer != null && buffer.queue.isNotEmpty;
  }
}
