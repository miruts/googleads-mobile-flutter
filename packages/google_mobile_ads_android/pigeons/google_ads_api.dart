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

// ignore_for_file: avoid_unused_constructor_parameters

import 'package:pigeon/pigeon.dart';

@ConfigurePigeon(
  PigeonOptions(
    copyrightHeader: 'pigeons/copyright.txt',
    dartOut: 'lib/src/google_ads_api.g.dart',
    kotlinOut:
        'android/src/main/kotlin/io/flutter/plugins/googlemobileads/GoogleAdsApi.g.kt',
    kotlinOptions: KotlinOptions(
      package: 'io.flutter.plugins.googlemobileads',
      errorClassName: 'GoogleAdsPigeonError',
    ),
  ),
)
enum WireAdFormat {
  banner,
  interstitial,
  rewarded,
  rewardedInterstitial,
  appOpen,
  nativeAd,
}

enum WirePreloadableFormat {
  interstitial,
  rewarded,
  rewardedInterstitial,
  appOpen,
}

enum WireAdOrientation {
  current,
  portrait,
  landscape,
}

enum WireAdSizeType {
  standard,
  largeAnchoredAdaptive,
  inlineAdaptive,
  fluid,
}

enum WireMaxAdContentRating {
  unspecified,
  g,
  pg,
  t,
  ma,
}

enum WireAgeRestrictedTreatment {
  unspecified,
  child,
  teen,
}

enum WirePublisherPrivacyPersonalizationState {
  defaultState,
  enabled,
  disabled,
}

enum WireValuePrecision {
  unknown,
  estimated,
  publisherProvided,
  precise,
}

enum WireAdapterInitState {
  notReady,
  ready,
}

enum WireConsentStatus {
  unknown,
  notRequired,
  required,
  obtained,
}

enum WirePrivacyOptionsStatus {
  unknown,
  notRequired,
  required,
}

enum WireDebugGeography {
  disabled,
  eea,
  regulatedUsState,
  other,
}

enum WireAppState {
  foreground,
  background,
}

enum WirePreflightSeverity {
  info,
  warning,
  error,
}

enum WireNativeTemplate {
  compactRow,
  cardMediaTop,
  cardMediaBottom,
  horizontalSplit,
  videoSpotlight,
  bannerStrip,
}

enum WireAdChoicesPlacement {
  topRight,
  topLeft,
  bottomRight,
  bottomLeft,
}

enum WireNativeMediaAspectRatio {
  unknown,
  any,
  landscape,
  portrait,
  square,
}

class WireRequestConfiguration {
  WireRequestConfiguration({
    required this.maxAdContentRating,
    required this.ageRestrictedTreatment,
    required this.testDeviceIds,
    required this.publisherPrivacyPersonalizationState,
  });

  final WireMaxAdContentRating maxAdContentRating;
  final WireAgeRestrictedTreatment ageRestrictedTreatment;
  final List<String> testDeviceIds;
  final WirePublisherPrivacyPersonalizationState
      publisherPrivacyPersonalizationState;
}

class WireAdSize {
  WireAdSize({
    required this.width,
    required this.height,
    required this.type,
    required this.orientation,
    this.maxHeight,
  });

  final int width;
  final int height;
  final WireAdSizeType type;
  final WireAdOrientation orientation;
  final int? maxHeight;
}

class WireAdapterInitStatus {
  WireAdapterInitStatus({
    required this.state,
    required this.description,
    required this.latencyMillis,
  });

  final WireAdapterInitState state;
  final String description;
  final int latencyMillis;
}

class WireInitializationStatus {
  WireInitializationStatus({
    required this.adapterStatuses,
  });

  final Map<String, WireAdapterInitStatus> adapterStatuses;
}

class WirePreflightIssue {
  WirePreflightIssue({
    required this.code,
    required this.severity,
    required this.message,
    required this.remediation,
  });

  final String code;
  final WirePreflightSeverity severity;
  final String message;
  final String remediation;
}

class WirePreflightReport {
  WirePreflightReport({
    required this.hasApplicationId,
    this.applicationId,
    required this.skAdNetworkCount,
    required this.issues,
  });

  final bool hasApplicationId;
  final String? applicationId;
  final int skAdNetworkCount;
  final List<WirePreflightIssue> issues;
}

class WireConsentRequestOptions {
  WireConsentRequestOptions({
    required this.tagForUnderAgeOfConsent,
    required this.debugGeography,
    required this.testDeviceHashedIds,
  });

  final bool tagForUnderAgeOfConsent;
  final WireDebugGeography debugGeography;
  final List<String> testDeviceHashedIds;
}

/// Core SDK and UMP consent RPCs backed by Decagon Android / Nonagon iOS.
@HostApi()
abstract class GoogleAdsCoreHostApi {
  @async
  void initialize(
    WireRequestConfiguration? requestConfiguration,
    bool disableMediationAdapterInitialization,
  );

  WirePreflightReport runPreflightCheck();

  String getVersionString();

  void updateRequestConfiguration(WireRequestConfiguration configuration);

  WireRequestConfiguration getRequestConfiguration();

  void setAppMuted(bool muted);

  void setAppVolume(double volume);

  void disableMediationInitialization();

  @async
  void openAdInspector();

  void openDebugMenu(String adUnitId);

  void registerWebView(int webViewId);

  WireAdSize resolveLargeAnchoredAdaptiveBannerSize(
    int width,
    WireAdOrientation orientation,
  );

  WireAdSize resolveInlineAdaptiveBannerSize(
    int width,
    WireAdOrientation orientation,
    int? maxHeight,
  );

  @async
  void requestConsentInfoUpdate(WireConsentRequestOptions options);

  @async
  void loadAndShowConsentFormIfRequired();

  @async
  void showPrivacyOptionsForm();

  bool canRequestAds();

  WireConsentStatus getConsentStatus();

  WirePrivacyOptionsStatus getPrivacyOptionsRequirementStatus();

  void resetConsent();
}

/// Host -> Flutter global lifecycle notifications.
@FlutterApi()
abstract class GoogleAdsCoreFlutterApi {
  void onAppStateChanged(WireAppState state);

  void onAdaptersInitialized(WireInitializationStatus status);
}

/// GC-tracked native banner ad proxy registered in Pigeon's InstanceManager.
@ProxyApi(
  kotlinOptions: KotlinProxyApiOptions(
    fullClassName: 'io.flutter.plugins.googlemobileads.BannerAdHost',
  ),
)
abstract class BannerAdProxy {
  BannerAdProxy();

  @async
  Map<String, Object?> load(
    String adUnitId,
    List<Map<String, Object?>> sizes,
    Map<String, Object?> request,
  );

  void disposeAd();

  late final void Function()? onImpression;
  late final void Function()? onClicked;
  late final void Function(int valueMicros, WireValuePrecision precision, String currencyCode)? onPaid;
  late final void Function(String name, String data)? onAppEvent;
}

/// GC-tracked native ad proxy backed by genuine native `NativeAdView`.
@ProxyApi(
  kotlinOptions: KotlinProxyApiOptions(
    fullClassName: 'io.flutter.plugins.googlemobileads.NativeAdHost',
  ),
)
abstract class NativeAdProxy {
  NativeAdProxy();

  @async
  Map<String, Object?> load(
    String adUnitId,
    Map<String, Object?> request,
    Map<String, Object?> options,
    WireNativeTemplate? template,
    Map<String, Object?>? style,
    String? factoryId,
    Map<String, Object?>? customOptions,
    double? initialWidth,
  );

  double? measureHeight(double width);

  void disposeAd();

  late final void Function()? onImpression;
  late final void Function()? onClicked;
  late final void Function(int valueMicros, WireValuePrecision precision, String currencyCode)? onPaid;
  late final void Function()? onOpened;
  late final void Function()? onClosed;
}

/// GC-tracked full-screen ad proxy (single-load or polled from PreloaderProxy).
@ProxyApi(
  kotlinOptions: KotlinProxyApiOptions(
    fullClassName: 'io.flutter.plugins.googlemobileads.FullScreenAdHost',
  ),
)
abstract class FullScreenAdProxy {
  FullScreenAdProxy();

  @async
  Map<String, Object?> load(
    WireAdFormat format,
    String adUnitId,
    Map<String, Object?> request,
  );

  Map<String, Object?>? getRewardItem();

  Map<String, Object?>? getResponseInfo();

  void setImmersiveMode(bool enabled);

  void setServerSideVerificationOptions(String? userId, String? customData);

  void show();

  void disposeAd();

  late final void Function()? onShowed;
  late final void Function()? onDismissed;
  late final void Function(int code, String domain, String message)?
      onFailedToShow;
  late final void Function()? onImpression;
  late final void Function()? onClicked;
  late final void Function(int valueMicros, WireValuePrecision precision, String currencyCode)? onPaid;
  late final void Function(int amount, String type)? onEarnedReward;
  late final void Function(String name, String data)? onAppEvent;
}

/// Preloader proxy covering all 4 1:1 full-screen formats.
@ProxyApi(
  kotlinOptions: KotlinProxyApiOptions(
    fullClassName: 'io.flutter.plugins.googlemobileads.PreloaderHost',
  ),
)
abstract class PreloaderProxy {
  PreloaderProxy();

  bool startPreloading(
    WirePreloadableFormat format,
    String preloadId,
    String adUnitId,
    Map<String, Object?> request,
    int bufferSize,
  );

  Map<String, Object?>? pollPreloadedAd(
    WirePreloadableFormat format,
    String preloadId,
    FullScreenAdProxy target,
  );

  Map<String, Object?>? peekPreloadedResponseInfo(
    WirePreloadableFormat format,
    String preloadId,
  );

  bool isPreloadedAdAvailable(
    WirePreloadableFormat format,
    String preloadId,
  );

  int getNumPreloadedAdsAvailable(
    WirePreloadableFormat format,
    String preloadId,
  );

  void destroyPreloader(
    WirePreloadableFormat format,
    String preloadId,
  );

  void destroyAllPreloaders(WirePreloadableFormat format);

  late final void Function(
    WirePreloadableFormat format,
    String preloadId,
    Map<String, Object?>? responseInfo,
  )? onAdPreloaded;

  late final void Function(
    WirePreloadableFormat format,
    String preloadId,
    int code,
    String domain,
    String message,
    Map<String, Object?>? responseInfo,
  )? onAdFailedToPreload;

  late final void Function(
    WirePreloadableFormat format,
    String preloadId,
  )? onAdsExhausted;
}
