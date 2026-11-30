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

import 'package:google_mobile_ads_platform_interface/google_mobile_ads_platform_interface.dart';

import 'google_ads_api.g.dart';

WireAdFormat toWireAdFormat(AdFormat format) => switch (format) {
      AdFormat.banner => WireAdFormat.banner,
      AdFormat.interstitial => WireAdFormat.interstitial,
      AdFormat.rewarded => WireAdFormat.rewarded,
      AdFormat.rewardedInterstitial => WireAdFormat.rewardedInterstitial,
      AdFormat.appOpen => WireAdFormat.appOpen,
      AdFormat.native => WireAdFormat.nativeAd,
    };

WirePreloadableFormat toWirePreloadableFormat(PreloadableAdFormat format) =>
    switch (format) {
      PreloadableAdFormat.interstitial => WirePreloadableFormat.interstitial,
      PreloadableAdFormat.rewarded => WirePreloadableFormat.rewarded,
      PreloadableAdFormat.rewardedInterstitial =>
        WirePreloadableFormat.rewardedInterstitial,
      PreloadableAdFormat.appOpen => WirePreloadableFormat.appOpen,
    };

PreloadableAdFormat fromWirePreloadableFormat(WirePreloadableFormat format) =>
    switch (format) {
      WirePreloadableFormat.interstitial => PreloadableAdFormat.interstitial,
      WirePreloadableFormat.rewarded => PreloadableAdFormat.rewarded,
      WirePreloadableFormat.rewardedInterstitial =>
        PreloadableAdFormat.rewardedInterstitial,
      WirePreloadableFormat.appOpen => PreloadableAdFormat.appOpen,
    };

WireAdOrientation toWireOrientation(AdOrientation orientation) =>
    switch (orientation) {
      AdOrientation.current => WireAdOrientation.current,
      AdOrientation.portrait => WireAdOrientation.portrait,
      AdOrientation.landscape => WireAdOrientation.landscape,
    };

AdOrientation fromWireOrientation(WireAdOrientation orientation) =>
    switch (orientation) {
      WireAdOrientation.current => AdOrientation.current,
      WireAdOrientation.portrait => AdOrientation.portrait,
      WireAdOrientation.landscape => AdOrientation.landscape,
    };

AdSizeType fromWireAdSizeType(WireAdSizeType type) => switch (type) {
      WireAdSizeType.standard => AdSizeType.standard,
      WireAdSizeType.largeAnchoredAdaptive => AdSizeType.largeAnchoredAdaptive,
      WireAdSizeType.inlineAdaptive => AdSizeType.inlineAdaptive,
      WireAdSizeType.fluid => AdSizeType.fluid,
    };

AdSize fromWireAdSize(WireAdSize wire) => AdSize(
      width: wire.width,
      height: wire.height,
      type: fromWireAdSizeType(wire.type),
      orientation: fromWireOrientation(wire.orientation),
      maxHeight: wire.maxHeight,
    );

WireRequestConfiguration toWireRequestConfig(RequestConfiguration config) {
  return WireRequestConfiguration(
    maxAdContentRating: switch (config.maxAdContentRating) {
      MaxAdContentRating.unspecified => WireMaxAdContentRating.unspecified,
      MaxAdContentRating.g => WireMaxAdContentRating.g,
      MaxAdContentRating.pg => WireMaxAdContentRating.pg,
      MaxAdContentRating.t => WireMaxAdContentRating.t,
      MaxAdContentRating.ma => WireMaxAdContentRating.ma,
    },
    ageRestrictedTreatment: switch (config.ageRestrictedTreatment) {
      AgeRestrictedTreatment.unspecified =>
        WireAgeRestrictedTreatment.unspecified,
      AgeRestrictedTreatment.child => WireAgeRestrictedTreatment.child,
      AgeRestrictedTreatment.teen => WireAgeRestrictedTreatment.teen,
    },
    testDeviceIds: config.testDeviceIds,
    publisherPrivacyPersonalizationState:
        switch (config.publisherPrivacyPersonalizationState) {
      PublisherPrivacyPersonalizationState.defaultState =>
        WirePublisherPrivacyPersonalizationState.defaultState,
      PublisherPrivacyPersonalizationState.enabled =>
        WirePublisherPrivacyPersonalizationState.enabled,
      PublisherPrivacyPersonalizationState.disabled =>
        WirePublisherPrivacyPersonalizationState.disabled,
    },
  );
}

RequestConfiguration fromWireRequestConfig(WireRequestConfiguration wire) {
  return RequestConfiguration(
    maxAdContentRating: switch (wire.maxAdContentRating) {
      WireMaxAdContentRating.unspecified => MaxAdContentRating.unspecified,
      WireMaxAdContentRating.g => MaxAdContentRating.g,
      WireMaxAdContentRating.pg => MaxAdContentRating.pg,
      WireMaxAdContentRating.t => MaxAdContentRating.t,
      WireMaxAdContentRating.ma => MaxAdContentRating.ma,
    },
    ageRestrictedTreatment: switch (wire.ageRestrictedTreatment) {
      WireAgeRestrictedTreatment.unspecified =>
        AgeRestrictedTreatment.unspecified,
      WireAgeRestrictedTreatment.child => AgeRestrictedTreatment.child,
      WireAgeRestrictedTreatment.teen => AgeRestrictedTreatment.teen,
    },
    testDeviceIds: wire.testDeviceIds,
    publisherPrivacyPersonalizationState:
        switch (wire.publisherPrivacyPersonalizationState) {
      WirePublisherPrivacyPersonalizationState.defaultState =>
        PublisherPrivacyPersonalizationState.defaultState,
      WirePublisherPrivacyPersonalizationState.enabled =>
        PublisherPrivacyPersonalizationState.enabled,
      WirePublisherPrivacyPersonalizationState.disabled =>
        PublisherPrivacyPersonalizationState.disabled,
    },
  );
}

WireConsentRequestOptions toWireConsentOptions(ConsentRequestOptions options) {
  return WireConsentRequestOptions(
    tagForUnderAgeOfConsent: options.tagForUnderAgeOfConsent,
    debugGeography: switch (options.debugGeography) {
      DebugGeography.disabled => WireDebugGeography.disabled,
      DebugGeography.eea => WireDebugGeography.eea,
      DebugGeography.regulatedUsState => WireDebugGeography.regulatedUsState,
      DebugGeography.other => WireDebugGeography.other,
    },
    testDeviceHashedIds: options.testDeviceHashedIds,
  );
}

ConsentStatus fromWireConsentStatus(WireConsentStatus status) =>
    switch (status) {
      WireConsentStatus.unknown => ConsentStatus.unknown,
      WireConsentStatus.notRequired => ConsentStatus.notRequired,
      WireConsentStatus.required => ConsentStatus.required,
      WireConsentStatus.obtained => ConsentStatus.obtained,
    };

PrivacyOptionsRequirementStatus fromWirePrivacyStatus(
  WirePrivacyOptionsStatus status,
) =>
    switch (status) {
      WirePrivacyOptionsStatus.unknown =>
        PrivacyOptionsRequirementStatus.unknown,
      WirePrivacyOptionsStatus.notRequired =>
        PrivacyOptionsRequirementStatus.notRequired,
      WirePrivacyOptionsStatus.required =>
        PrivacyOptionsRequirementStatus.required,
    };

ValuePrecision fromWirePrecision(WireValuePrecision precision) =>
    switch (precision) {
      WireValuePrecision.unknown => ValuePrecision.unknown,
      WireValuePrecision.estimated => ValuePrecision.estimated,
      WireValuePrecision.publisherProvided => ValuePrecision.publisherProvided,
      WireValuePrecision.precise => ValuePrecision.precise,
    };

WireNativeTemplate toWireNativeTemplate(NativeAdTemplate template) =>
    switch (template) {
      NativeAdTemplate.compactRow => WireNativeTemplate.compactRow,
      NativeAdTemplate.cardMediaTop => WireNativeTemplate.cardMediaTop,
      NativeAdTemplate.cardMediaBottom => WireNativeTemplate.cardMediaBottom,
      NativeAdTemplate.horizontalSplit => WireNativeTemplate.horizontalSplit,
      NativeAdTemplate.videoSpotlight => WireNativeTemplate.videoSpotlight,
      NativeAdTemplate.bannerStrip => WireNativeTemplate.bannerStrip,
    };

InitializationStatus fromWireInitStatus(WireInitializationStatus status) {
  return InitializationStatus(
    adapterStatuses: status.adapterStatuses.map(
      (String k, WireAdapterInitStatus v) => MapEntry<String, AdapterInitStatus>(
        k,
        AdapterInitStatus(
          state: v.state == WireAdapterInitState.ready
              ? AdapterInitializationState.ready
              : AdapterInitializationState.notReady,
          description: v.description,
          latencyMillis: v.latencyMillis,
        ),
      ),
    ),
  );
}

PreflightCheckResult fromWirePreflight(WirePreflightReport report) {
  return PreflightCheckResult(
    hasApplicationId: report.hasApplicationId,
    applicationId: report.applicationId,
    skAdNetworkCount: report.skAdNetworkCount,
    issues: report.issues
        .map(
          (WirePreflightIssue i) => PreflightIssue(
            code: i.code,
            severity: switch (i.severity) {
              WirePreflightSeverity.info => PreflightSeverity.info,
              WirePreflightSeverity.warning => PreflightSeverity.warning,
              WirePreflightSeverity.error => PreflightSeverity.error,
            },
            message: i.message,
            remediation: i.remediation,
          ),
        )
        .toList(growable: false),
  );
}

Map<String, Object?> adRequestToMap(AdRequest request) {
  return <String, Object?>{
    'keywords': request.keywords,
    'contentUrl': request.contentUrl,
    'neighboringContentUrls': request.neighboringContentUrls,
    'nonPersonalizedAds': request.nonPersonalizedAds,
    'adMobExtras': request.adMobExtras,
    if (request.adManager != null && !request.adManager!.isEmpty)
      'adManager': <String, Object?>{
        'customTargeting': request.adManager!.customTargeting,
        'customTargetingLists': request.adManager!.customTargetingLists,
        'publisherProvidedId': request.adManager!.publisherProvidedId,
        'categoryExclusions': request.adManager!.categoryExclusions,
      },
    if (request.mediationExtras.isNotEmpty)
      'mediationExtras': request.mediationExtras
          .map(
            (MediationExtras e) => <String, Object?>{
              'androidClassName': e.androidClassName,
              'iosClassName': e.iosClassName,
              'extras': e.extras,
            },
          )
          .toList(growable: false),
    'placementId': request.placementId,
  };
}

Map<String, Object?> adSizeToMap(AdSize size) => <String, Object?>{
      'width': size.width,
      'height': size.height,
      'type': size.type.name,
      'orientation': size.orientation.name,
      'maxHeight': size.maxHeight,
    };

AdSize adSizeFromMap(Map<Object?, Object?> map, AdSize fallback) {
  final int width = (map['width'] as num?)?.toInt() ?? fallback.width;
  final int height = (map['height'] as num?)?.toInt() ?? fallback.height;
  final String? typeName = map['type'] as String?;
  final AdSizeType type = switch (typeName) {
    'fluid' => AdSizeType.fluid,
    'largeAnchoredAdaptive' => AdSizeType.largeAnchoredAdaptive,
    'inlineAdaptive' => AdSizeType.inlineAdaptive,
    _ => AdSizeType.standard,
  };
  return AdSize(width: width, height: height, type: type);
}

Map<String, Object?> nativeOptionsToMap(NativeAdOptions options) =>
    <String, Object?>{
      'adChoicesPlacement': options.adChoicesPlacement.name,
      'mediaAspectRatio': options.mediaAspectRatio.name,
      'disableImageDownloading': options.disableImageDownloading,
      'videoOptions': <String, Object?>{
        'startMuted': options.videoOptions.startMuted,
        'customControlsRequested': options.videoOptions.customControlsRequested,
        'clickToExpandRequested': options.videoOptions.clickToExpandRequested,
      },
    };

Map<String, Object?>? nativeStyleToMap(NativeAdStyleData? style) {
  if (style == null) return null;
  return <String, Object?>{
    'backgroundColorArgb': style.backgroundColorArgb,
    'borderColorArgb': style.borderColorArgb,
    'borderWidth': style.borderWidth,
    'cornerRadius': style.cornerRadius,
    'padding': style.padding,
    'headlineColorArgb': style.headlineColorArgb,
    'headlineFontSize': style.headlineFontSize,
    'bodyColorArgb': style.bodyColorArgb,
    'bodyFontSize': style.bodyFontSize,
    'secondaryColorArgb': style.secondaryColorArgb,
    'secondaryFontSize': style.secondaryFontSize,
    'ctaBackgroundColorArgb': style.ctaBackgroundColorArgb,
    'ctaTextColorArgb': style.ctaTextColorArgb,
    'ctaFontSize': style.ctaFontSize,
    'ctaCornerRadius': style.ctaCornerRadius,
    'badgeBackgroundColorArgb': style.badgeBackgroundColorArgb,
    'badgeTextColorArgb': style.badgeTextColorArgb,
    'isDarkMode': style.isDarkMode,
  };
}

RewardItem? rewardItemFromMap(Map<Object?, Object?>? map) {
  if (map == null) return null;
  final int? amount = (map['amount'] as num?)?.toInt();
  final String? type = map['type'] as String?;
  if (amount == null || type == null) return null;
  return RewardItem(amount: amount, type: type);
}

ResponseInfo? responseInfoFromMap(Map<Object?, Object?>? map) {
  if (map == null) return null;
  final List<Object?> rawAdapters =
      (map['adapterResponses'] as List<Object?>?) ?? const <Object?>[];
  final List<AdapterResponseInfo> adapters = rawAdapters
      .whereType<Map<Object?, Object?>>()
      .map(_adapterResponseFromMap)
      .toList(growable: false);
  final Map<Object?, Object?>? rawLoaded =
      map['loadedAdapterResponseInfo'] as Map<Object?, Object?>?;
  final Map<Object?, Object?> rawExtras =
      (map['responseExtras'] as Map<Object?, Object?>?) ??
          const <Object?, Object?>{};

  return ResponseInfo(
    responseId: map['responseId'] as String?,
    mediationAdapterClassName: map['mediationAdapterClassName'] as String?,
    adapterResponses: adapters,
    loadedAdapterResponseInfo:
        rawLoaded != null ? _adapterResponseFromMap(rawLoaded) : null,
    responseExtras: rawExtras.map(
      (Object? k, Object? v) =>
          MapEntry<String, String>(k.toString(), v?.toString() ?? ''),
    ),
  );
}

AdapterResponseInfo _adapterResponseFromMap(Map<Object?, Object?> map) {
  final Map<Object?, Object?>? rawErr = map['error'] as Map<Object?, Object?>?;
  final Map<Object?, Object?> rawCreds =
      (map['credentials'] as Map<Object?, Object?>?) ??
          const <Object?, Object?>{};
  return AdapterResponseInfo(
    adapterClassName: (map['adapterClassName'] as String?) ?? '',
    latencyMillis: (map['latencyMillis'] as num?)?.toInt() ?? 0,
    adSourceName: (map['adSourceName'] as String?) ?? '',
    adSourceId: (map['adSourceId'] as String?) ?? '',
    adSourceInstanceName: (map['adSourceInstanceName'] as String?) ?? '',
    adSourceInstanceId: (map['adSourceInstanceId'] as String?) ?? '',
    credentials: rawCreds.map(
      (Object? k, Object? v) =>
          MapEntry<String, String>(k.toString(), v?.toString() ?? ''),
    ),
    error: rawErr == null
        ? null
        : AdapterError(
            code: (rawErr['code'] as num?)?.toInt() ?? -1,
            domain: (rawErr['domain'] as String?) ?? '',
            message: (rawErr['message'] as String?) ?? '',
          ),
  );
}

AdLoadException loadExceptionFromMap({
  required Map<Object?, Object?> errorMap,
  required String adUnitId,
  required AdFormat format,
  required Duration latency,
}) {
  final int code = (errorMap['code'] as num?)?.toInt() ?? -1;
  final String domain =
      (errorMap['domain'] as String?) ?? 'com.google.android.libraries.ads.mobile.sdk';
  final String message = (errorMap['message'] as String?) ?? 'Ad failed to load.';
  final ResponseInfo? responseInfo =
      responseInfoFromMap(errorMap['responseInfo'] as Map<Object?, Object?>?);
  final AdLoadFailureReason reason =
      PlatformErrorNormalizer.normalizeLoadErrorCode(
    platform: NativeAdPlatform.android,
    code: code,
  );
  return PlatformErrorNormalizer.buildLoadException(
    reason: reason,
    adUnitId: adUnitId,
    format: format,
    message: message,
    latency: latency,
    responseInfo: responseInfo,
    rawPlatformCode: code,
    rawPlatformDomain: domain,
  );
}
