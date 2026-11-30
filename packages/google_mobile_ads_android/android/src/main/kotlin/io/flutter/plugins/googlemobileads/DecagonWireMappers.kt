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

package io.flutter.plugins.googlemobileads

import android.content.Context
import android.os.Bundle
import com.google.android.libraries.ads.mobile.sdk.banner.AdSize
import com.google.android.libraries.ads.mobile.sdk.banner.BannerAdRequest
import com.google.android.libraries.ads.mobile.sdk.common.AdChoicesPlacement
import com.google.android.libraries.ads.mobile.sdk.common.AdRequest
import com.google.android.libraries.ads.mobile.sdk.common.AdSourceResponseInfo
import com.google.android.libraries.ads.mobile.sdk.common.AdValue
import com.google.android.libraries.ads.mobile.sdk.common.AgeRestrictedTreatment
import com.google.android.libraries.ads.mobile.sdk.common.BaseRequestBuilder
import com.google.android.libraries.ads.mobile.sdk.common.FullScreenContentError
import com.google.android.libraries.ads.mobile.sdk.common.LoadAdError
import com.google.android.libraries.ads.mobile.sdk.common.PrecisionType
import com.google.android.libraries.ads.mobile.sdk.common.RequestConfiguration
import com.google.android.libraries.ads.mobile.sdk.common.ResponseInfo
import com.google.android.libraries.ads.mobile.sdk.common.VideoOptions
import com.google.android.libraries.ads.mobile.sdk.initialization.AdapterStatus
import com.google.android.libraries.ads.mobile.sdk.initialization.InitializationStatus
import com.google.android.libraries.ads.mobile.sdk.nativead.NativeAd
import com.google.android.libraries.ads.mobile.sdk.nativead.NativeAdRequest
import com.google.android.libraries.ads.mobile.sdk.rewarded.RewardItem
import com.google.android.ump.ConsentDebugSettings
import com.google.android.ump.ConsentInformation
import com.google.android.ump.ConsentRequestParameters

/**
 * Pure Decagon Android wire mappers and request/error normalizers.
 */
internal object DecagonErrorMapper {
  /**
   * Maps Decagon [LoadAdError.ErrorCode] to the canonical Android integer wire code
   * consumed by `PlatformErrorNormalizer.normalizeLoadErrorCode(platform: android)`.
   */
  fun mapLoadErrorCode(code: LoadAdError.ErrorCode): Int = when (code) {
    LoadAdError.ErrorCode.INTERNAL_ERROR -> 0
    LoadAdError.ErrorCode.INVALID_REQUEST -> 1
    LoadAdError.ErrorCode.NETWORK_ERROR -> 2
    LoadAdError.ErrorCode.NO_FILL -> 3
    LoadAdError.ErrorCode.TIMEOUT -> 4
    LoadAdError.ErrorCode.CANCELLED -> 5
    LoadAdError.ErrorCode.NOT_FOUND -> 6
    LoadAdError.ErrorCode.APP_ID_MISSING -> 8
    LoadAdError.ErrorCode.REQUEST_ID_MISMATCH -> 1
    LoadAdError.ErrorCode.INVALID_AD_RESPONSE -> 10
    LoadAdError.ErrorCode.AD_RESPONSE_ALREADY_USED -> 11
  }

  /**
   * Maps Decagon [FullScreenContentError.ErrorCode] to canonical Android wire code.
   */
  fun mapPresentationErrorCode(code: FullScreenContentError.ErrorCode): Int = when (code) {
    FullScreenContentError.ErrorCode.INTERNAL_ERROR -> 0
    FullScreenContentError.ErrorCode.AD_REUSED -> 1
    FullScreenContentError.ErrorCode.APP_NOT_FOREGROUND -> 2
    FullScreenContentError.ErrorCode.MEDIATION_SHOW_ERROR -> 3
    FullScreenContentError.ErrorCode.H5_SHOW_AD_NOT_LOADED -> 4
  }

  fun toErrorMap(error: LoadAdError): Map<String, Any?> {
    val responseInfo = error.responseInfo
    return mapOf(
      "code" to mapLoadErrorCode(error.code),
      "domain" to (responseInfo?.adapterClassName ?: Constants.DECAGON_DOMAIN),
      "message" to error.message,
      "responseInfo" to responseInfo?.let(DecagonWireMappers::toResponseInfoMap),
    )
  }
}

internal object DecagonWireMappers {
  fun toPrecision(precisionType: PrecisionType): WireValuePrecision = when (precisionType) {
    PrecisionType.ESTIMATED -> WireValuePrecision.ESTIMATED
    PrecisionType.PUBLISHER_PROVIDED -> WireValuePrecision.PUBLISHER_PROVIDED
    PrecisionType.PRECISE -> WireValuePrecision.PRECISE
    PrecisionType.UNKNOWN -> WireValuePrecision.UNKNOWN
  }

  fun toAdValueTuple(adValue: AdValue): Triple<Long, WireValuePrecision, String> =
    Triple(adValue.valueMicros, toPrecision(adValue.precisionType), adValue.currencyCode)

  fun toRewardItemMap(rewardItem: RewardItem?): Map<String, Any?>? {
    if (rewardItem == null) return null
    return mapOf(
      "amount" to rewardItem.amount,
      "type" to rewardItem.type,
    )
  }

  fun toResponseInfoMap(info: ResponseInfo?): Map<String, Any?>? {
    if (info == null) return null
    val extrasMap = mutableMapOf<String, String>()
    info.responseExtras.keySet().forEach { key ->
      info.responseExtras.getString(key)?.let { extrasMap[key] = it }
    }
    return mapOf(
      "responseId" to info.responseId,
      "mediationAdapterClassName" to info.adapterClassName,
      "adapterResponses" to info.adSourceResponses.map(::toAdapterResponseMap),
      "loadedAdapterResponseInfo" to info.loadedAdSourceResponseInfo?.let(::toAdapterResponseMap),
      "responseExtras" to extrasMap,
    )
  }

  private fun toAdapterResponseMap(adapter: AdSourceResponseInfo): Map<String, Any?> {
    val creds = mutableMapOf<String, String>()
    adapter.credentials.keySet().forEach { key ->
      adapter.credentials.getString(key)?.let { creds[key] = it }
    }
    val adError = adapter.adError
    val errorMap = adError?.let {
      mapOf(
        "code" to it.component1(),
        "domain" to it.domain,
        "message" to it.message,
      )
    }
    return mapOf(
      "adapterClassName" to adapter.adapterClassName,
      "latencyMillis" to adapter.latencyMillis,
      "adSourceName" to adapter.name,
      "adSourceId" to adapter.id,
      "adSourceInstanceName" to adapter.instanceName,
      "adSourceInstanceId" to adapter.instanceId,
      "credentials" to creds,
      "error" to errorMap,
    )
  }

  fun toWireInitializationStatus(status: InitializationStatus): WireInitializationStatus {
    val mapped = status.adapterStatusMap.mapValues { (_, adapter) ->
      WireAdapterInitStatus(
        state = if (adapter.initializationState == AdapterStatus.InitializationState.COMPLETE) {
          WireAdapterInitState.READY
        } else {
          WireAdapterInitState.NOT_READY
        },
        description = adapter.description,
        latencyMillis = adapter.latency.toLong(),
      )
    }
    return WireInitializationStatus(adapterStatuses = mapped)
  }

  fun toRequestConfiguration(wire: WireRequestConfiguration): RequestConfiguration {
    val builder = RequestConfiguration.Builder()
      .setMaxAdContentRating(
        when (wire.maxAdContentRating) {
          WireMaxAdContentRating.G -> RequestConfiguration.MaxAdContentRating.MAX_AD_CONTENT_RATING_G
          WireMaxAdContentRating.PG -> RequestConfiguration.MaxAdContentRating.MAX_AD_CONTENT_RATING_PG
          WireMaxAdContentRating.T -> RequestConfiguration.MaxAdContentRating.MAX_AD_CONTENT_RATING_T
          WireMaxAdContentRating.MA -> RequestConfiguration.MaxAdContentRating.MAX_AD_CONTENT_RATING_MA
          WireMaxAdContentRating.UNSPECIFIED ->
            RequestConfiguration.MaxAdContentRating.MAX_AD_CONTENT_RATING_UNSPECIFIED
        },
      )
      .setAgeRestrictedTreatment(
        when (wire.ageRestrictedTreatment) {
          WireAgeRestrictedTreatment.CHILD -> AgeRestrictedTreatment.CHILD
          WireAgeRestrictedTreatment.TEEN -> AgeRestrictedTreatment.TEEN
          WireAgeRestrictedTreatment.UNSPECIFIED -> AgeRestrictedTreatment.UNSPECIFIED
        },
      )
      .setPublisherPrivacyPersonalizationState(
        when (wire.publisherPrivacyPersonalizationState) {
          WirePublisherPrivacyPersonalizationState.ENABLED ->
            RequestConfiguration.PublisherPrivacyPersonalizationState.ENABLED
          WirePublisherPrivacyPersonalizationState.DISABLED ->
            RequestConfiguration.PublisherPrivacyPersonalizationState.DISABLED
          WirePublisherPrivacyPersonalizationState.DEFAULT_STATE ->
            RequestConfiguration.PublisherPrivacyPersonalizationState.DEFAULT
        },
      )
      .setTestDeviceIds(wire.testDeviceIds)
    return builder.build()
  }

  fun toWireRequestConfiguration(config: RequestConfiguration): WireRequestConfiguration {
    val rating = when (config.maxAdContentRating) {
      RequestConfiguration.MaxAdContentRating.MAX_AD_CONTENT_RATING_G -> WireMaxAdContentRating.G
      RequestConfiguration.MaxAdContentRating.MAX_AD_CONTENT_RATING_PG -> WireMaxAdContentRating.PG
      RequestConfiguration.MaxAdContentRating.MAX_AD_CONTENT_RATING_T -> WireMaxAdContentRating.T
      RequestConfiguration.MaxAdContentRating.MAX_AD_CONTENT_RATING_MA -> WireMaxAdContentRating.MA
      else -> WireMaxAdContentRating.UNSPECIFIED
    }
    val age = when (config.ageRestrictedTreatment) {
      AgeRestrictedTreatment.CHILD -> WireAgeRestrictedTreatment.CHILD
      AgeRestrictedTreatment.TEEN -> WireAgeRestrictedTreatment.TEEN
      else -> WireAgeRestrictedTreatment.UNSPECIFIED
    }
    val privacy = when (config.publisherPrivacyPersonalizationState) {
      RequestConfiguration.PublisherPrivacyPersonalizationState.ENABLED ->
        WirePublisherPrivacyPersonalizationState.ENABLED
      RequestConfiguration.PublisherPrivacyPersonalizationState.DISABLED ->
        WirePublisherPrivacyPersonalizationState.DISABLED
      else -> WirePublisherPrivacyPersonalizationState.DEFAULT_STATE
    }
    return WireRequestConfiguration(
      maxAdContentRating = rating,
      ageRestrictedTreatment = age,
      testDeviceIds = config.testDeviceIds,
      publisherPrivacyPersonalizationState = privacy,
    )
  }

  fun toDecagonAdSize(context: Context, sizeMap: Map<String, Any?>): AdSize {
    val width = (sizeMap["width"] as? Number)?.toInt() ?: 320
    val height = (sizeMap["height"] as? Number)?.toInt() ?: 50
    val type = sizeMap["type"] as? String ?: "standard"
    val orientation = sizeMap["orientation"] as? String ?: "current"
    val maxHeight = (sizeMap["maxHeight"] as? Number)?.toInt()
    return when (type) {
      "fluid" -> AdSize.FLUID
      "largeAnchoredAdaptive" -> when (orientation) {
        "portrait" -> AdSize.getLargePortraitAnchoredAdaptiveBannerAdSize(context, width)
        "landscape" -> AdSize.getLargeLandscapeAnchoredAdaptiveBannerAdSize(context, width)
        else -> AdSize.getLargeAnchoredAdaptiveBannerAdSize(context, width)
      }
      "inlineAdaptive" -> when {
        maxHeight != null -> AdSize.getInlineAdaptiveBannerAdSize(width, maxHeight)
        orientation == "portrait" -> AdSize.getPortraitInlineAdaptiveBannerAdSize(context, width)
        orientation == "landscape" -> AdSize.getLandscapeInlineAdaptiveBannerAdSize(context, width)
        else -> AdSize.getCurrentOrientationInlineAdaptiveBannerAdSize(context, width)
      }
      else -> AdSize(width, height)
    }
  }

  fun toAdSizeMap(size: AdSize): Map<String, Any?> = mapOf(
    "width" to size.width,
    "height" to size.height,
    "type" to when {
      size.isFluid() -> "fluid"
      size.isLargeAnchoredAdaptiveBanner -> "largeAnchoredAdaptive"
      size.isInlineAdaptiveBanner -> "inlineAdaptive"
      else -> "standard"
    },
    "orientation" to "current",
  )

  fun toWireConsentStatus(status: Int): WireConsentStatus = when (status) {
    ConsentInformation.ConsentStatus.NOT_REQUIRED -> WireConsentStatus.NOT_REQUIRED
    ConsentInformation.ConsentStatus.REQUIRED -> WireConsentStatus.REQUIRED
    ConsentInformation.ConsentStatus.OBTAINED -> WireConsentStatus.OBTAINED
    else -> WireConsentStatus.UNKNOWN
  }

  fun toWirePrivacyOptionsStatus(
    status: ConsentInformation.PrivacyOptionsRequirementStatus,
  ): WirePrivacyOptionsStatus = when (status) {
    ConsentInformation.PrivacyOptionsRequirementStatus.NOT_REQUIRED ->
      WirePrivacyOptionsStatus.NOT_REQUIRED
    ConsentInformation.PrivacyOptionsRequirementStatus.REQUIRED ->
      WirePrivacyOptionsStatus.REQUIRED
    ConsentInformation.PrivacyOptionsRequirementStatus.UNKNOWN ->
      WirePrivacyOptionsStatus.UNKNOWN
  }

  fun toConsentRequestParameters(
    context: Context,
    options: WireConsentRequestOptions,
  ): ConsentRequestParameters {
    val builder = ConsentRequestParameters.Builder()
      .setTagForUnderAgeOfConsent(options.tagForUnderAgeOfConsent)
    if (options.debugGeography != WireDebugGeography.DISABLED ||
      options.testDeviceHashedIds.isNotEmpty()
    ) {
      val debugBuilder = ConsentDebugSettings.Builder(context)
      debugBuilder.setDebugGeography(
        when (options.debugGeography) {
          WireDebugGeography.EEA -> ConsentDebugSettings.DebugGeography.DEBUG_GEOGRAPHY_EEA
          WireDebugGeography.REGULATED_US_STATE ->
            ConsentDebugSettings.DebugGeography.DEBUG_GEOGRAPHY_REGULATED_US_STATE
          WireDebugGeography.OTHER -> ConsentDebugSettings.DebugGeography.DEBUG_GEOGRAPHY_OTHER
          WireDebugGeography.DISABLED ->
            ConsentDebugSettings.DebugGeography.DEBUG_GEOGRAPHY_DISABLED
        },
      )
      options.testDeviceHashedIds.forEach(debugBuilder::addTestDeviceHashedId)
      builder.setConsentDebugSettings(debugBuilder.build())
    }
    return builder.build()
  }

  /** Applies shared targeting, GAM options, Google extras, and requestAgent cleanly. */
  private fun <T : BaseRequestBuilder<T>> applyCommonRequestFields(
    builder: T,
    requestMap: Map<String, Any?>,
  ): T {
    (requestMap["keywords"] as? List<*>)?.filterIsInstance<String>()?.forEach {
      builder.addKeyword(it)
    }
    (requestMap["contentUrl"] as? String)?.let { builder.setContentUrl(it) }
    val neighboring = (requestMap["neighboringContentUrls"] as? List<*>)
      ?.filterIsInstance<String>()
      ?.toSet()
    if (!neighboring.isNullOrEmpty()) {
      builder.setNeighboringContentUrls(neighboring)
    }

    val googleExtras = Bundle()
    @Suppress("UNCHECKED_CAST")
    (requestMap["adMobExtras"] as? Map<String, Any?>)?.forEach { (k, v) ->
      if (v != null) googleExtras.putString(k, v.toString())
    }
    if (requestMap["nonPersonalizedAds"] == true) {
      googleExtras.putString("npa", "1")
    }
    if (!googleExtras.isEmpty) {
      builder.setGoogleExtrasBundle(googleExtras)
    }

    @Suppress("UNCHECKED_CAST")
    val adManager = requestMap["adManager"] as? Map<String, Any?>
    if (adManager != null) {
      @Suppress("UNCHECKED_CAST")
      (adManager["customTargeting"] as? Map<String, Any?>)?.forEach { (k, v) ->
        if (v != null) builder.putCustomTargeting(k, v.toString())
      }
      @Suppress("UNCHECKED_CAST")
      (adManager["customTargetingLists"] as? Map<String, List<*>>)?.forEach { (k, list) ->
        builder.putCustomTargeting(k, list.filterIsInstance<String>())
      }
      (adManager["publisherProvidedId"] as? String)?.let {
        builder.setPublisherProvidedId(it)
      }
      (adManager["categoryExclusions"] as? List<*>)?.filterIsInstance<String>()?.forEach {
        builder.addCategoryExclusion(it)
      }
    }

    (requestMap["placementId"] as? Number)?.toLong()?.let {
      builder.setPlacementId(it)
    }

    (requestMap["mediationExtras"] as? List<*>)?.forEach { raw ->
      @Suppress("UNCHECKED_CAST")
      val entry = raw as? Map<String, Any?> ?: return@forEach
      val className = entry["androidClassName"] as? String ?: return@forEach
      try {
        val clazz = Class.forName(className)
        val instance = clazz.getDeclaredConstructor().newInstance()
        if (instance is FlutterMediationExtras) {
          @Suppress("UNCHECKED_CAST")
          val extras = (entry["extras"] as? Map<String, Any?>)
            ?.mapNotNull { (k, v) -> v?.let { k to it } }
            ?.toMap()
            ?.toMutableMap()
            ?: mutableMapOf()
          instance.setMediationExtras(extras)
          val pair = instance.getMediationExtras()
          builder.putAdSourceExtrasBundle(pair.first, pair.second)
        }
      } catch (_: Exception) {
        // Ignore unavailable optional mediation adapter classes.
      }
    }

    builder.setRequestAgent(Constants.REQUEST_AGENT)
    return builder
  }

  fun toAdRequest(adUnitId: String, requestMap: Map<String, Any?>): AdRequest =
    applyCommonRequestFields(AdRequest.Builder(adUnitId), requestMap).build()

  fun toBannerAdRequest(
    context: Context,
    adUnitId: String,
    sizes: List<Map<String, Any?>>,
    requestMap: Map<String, Any?>,
  ): BannerAdRequest {
    val resolvedSizes = if (sizes.isEmpty()) {
      listOf(AdSize.BANNER)
    } else {
      sizes.map { toDecagonAdSize(context, it) }
    }
    val builder = BannerAdRequest.Builder(adUnitId, resolvedSizes)
    return applyCommonRequestFields(builder, requestMap).build()
  }

  /**
   * Builds a full Decagon [NativeAdRequest] — forwarding ALL targeting, GAM,
   * AdChoicesPlacement, MediaAspectRatio, VideoOptions, and image download flags.
   */
  fun toNativeAdRequest(
    adUnitId: String,
    requestMap: Map<String, Any?>,
    optionsMap: Map<String, Any?>,
  ): NativeAdRequest {
    val builder = NativeAdRequest.Builder(adUnitId, listOf(NativeAd.NativeAdType.NATIVE))
    applyCommonRequestFields(builder, requestMap)

    val placement = when (optionsMap["adChoicesPlacement"] as? String) {
      "topLeft" -> AdChoicesPlacement.TOP_LEFT
      "bottomRight" -> AdChoicesPlacement.BOTTOM_RIGHT
      "bottomLeft" -> AdChoicesPlacement.BOTTOM_LEFT
      else -> AdChoicesPlacement.TOP_RIGHT
    }
    builder.setAdChoicesPlacement(placement)

    val aspectRatio = when (optionsMap["mediaAspectRatio"] as? String) {
      "landscape" -> NativeAd.NativeMediaAspectRatio.LANDSCAPE
      "portrait" -> NativeAd.NativeMediaAspectRatio.PORTRAIT
      "square" -> NativeAd.NativeMediaAspectRatio.SQUARE
      "unknown" -> NativeAd.NativeMediaAspectRatio.UNKNOWN
      else -> NativeAd.NativeMediaAspectRatio.ANY
    }
    builder.setMediaAspectRatio(aspectRatio)

    if (optionsMap["disableImageDownloading"] == true) {
      builder.disableImageDownloading()
    }

    @Suppress("UNCHECKED_CAST")
    val videoMap = optionsMap["videoOptions"] as? Map<String, Any?>
    val videoOptions = VideoOptions.Builder()
      .setStartMuted(videoMap?.get("startMuted") as? Boolean ?: true)
      .setCustomControlsRequested(videoMap?.get("customControlsRequested") as? Boolean ?: false)
      .setClickToExpandRequested(videoMap?.get("clickToExpandRequested") as? Boolean ?: false)
      .build()
    builder.setVideoOptions(videoOptions)

    return builder.build()
  }
}
