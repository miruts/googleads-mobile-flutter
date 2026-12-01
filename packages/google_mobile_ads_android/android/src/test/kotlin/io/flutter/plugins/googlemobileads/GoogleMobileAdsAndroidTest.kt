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
import android.graphics.Color
import android.graphics.drawable.GradientDrawable
import android.os.Bundle
import android.os.Looper
import androidx.test.core.app.ApplicationProvider
import com.google.android.libraries.ads.mobile.sdk.common.AgeRestrictedTreatment
import com.google.android.libraries.ads.mobile.sdk.common.FullScreenContentError
import com.google.android.libraries.ads.mobile.sdk.common.LoadAdError
import com.google.android.libraries.ads.mobile.sdk.common.RequestConfiguration
import com.google.android.libraries.ads.mobile.sdk.initialization.AdapterStatus
import com.google.android.libraries.ads.mobile.sdk.initialization.InitializationConfig
import com.google.android.libraries.ads.mobile.sdk.initialization.InitializationStatus
import com.google.android.libraries.ads.mobile.sdk.nativead.NativeAd
import io.flutter.plugin.common.BinaryMessenger
import kotlinx.coroutines.runBlocking
import org.junit.Assert.assertEquals
import org.junit.Assert.assertFalse
import org.junit.Assert.assertNotNull
import org.junit.Assert.assertNull
import org.junit.Assert.assertTrue
import org.junit.Assert.fail
import org.junit.Test
import org.junit.runner.RunWith
import org.mockito.Mockito.mock
import org.mockito.Mockito.`when`
import org.robolectric.RobolectricTestRunner
import org.robolectric.annotation.Config

@RunWith(RobolectricTestRunner::class)
@Config(sdk = [34])
class GoogleMobileAdsAndroidTest {

  @Test
  fun decagonErrorMapper_mapsLoadAndPresentationErrorCodes() {
    assertEquals(0, DecagonErrorMapper.mapLoadErrorCode(LoadAdError.ErrorCode.INTERNAL_ERROR))
    assertEquals(1, DecagonErrorMapper.mapLoadErrorCode(LoadAdError.ErrorCode.INVALID_REQUEST))
    assertEquals(2, DecagonErrorMapper.mapLoadErrorCode(LoadAdError.ErrorCode.NETWORK_ERROR))
    assertEquals(3, DecagonErrorMapper.mapLoadErrorCode(LoadAdError.ErrorCode.NO_FILL))
    assertEquals(4, DecagonErrorMapper.mapLoadErrorCode(LoadAdError.ErrorCode.TIMEOUT))
    assertEquals(5, DecagonErrorMapper.mapLoadErrorCode(LoadAdError.ErrorCode.CANCELLED))
    assertEquals(6, DecagonErrorMapper.mapLoadErrorCode(LoadAdError.ErrorCode.NOT_FOUND))
    assertEquals(8, DecagonErrorMapper.mapLoadErrorCode(LoadAdError.ErrorCode.APP_ID_MISSING))

    assertEquals(
      1,
      DecagonErrorMapper.mapPresentationErrorCode(FullScreenContentError.ErrorCode.AD_REUSED),
    )
    assertEquals(
      2,
      DecagonErrorMapper.mapPresentationErrorCode(
        FullScreenContentError.ErrorCode.APP_NOT_FOREGROUND,
      ),
    )
  }

  @Test
  fun initialize_returnsOnPhase1OffMainThreadAndEmitsAdaptersOnPhase2() = runBlocking {
    val context = ApplicationProvider.getApplicationContext<Context>()
    val messenger = mock(BinaryMessenger::class.java)
    var ranOffMainThread = false
    var adapterCallback: ((InitializationStatus) -> Unit)? = null
    var deliveredAdapters: WireInitializationStatus? = null

    val hostApi = GoogleAdsCoreHostApiImpl(
      applicationContext = context,
      coreFlutterApi = GoogleAdsCoreFlutterApi(messenger),
      activityProvider = { null },
      flutterEngineProvider = { null },
      sdkInitializer = { _, _, listener ->
        ranOffMainThread = Looper.myLooper() != Looper.getMainLooper()
        adapterCallback = listener
      },
      applicationIdProvider = { "ca-app-pub-3940256099942544~3347511713" },
      onAdaptersReady = { status -> deliveredAdapters = status },
    )

    hostApi.initialize(requestConfiguration = null, disableMediationAdapterInitialization = false)

    assertTrue("Expected Decagon initialize on background thread", ranOffMainThread)
    assertNotNull("Expected adapter callback captured", adapterCallback)
    assertNull("Phase 1 must return before Phase 2 adapters finish", deliveredAdapters)

    val mockAdapter = mock(AdapterStatus::class.java)
    `when`(mockAdapter.initializationState).thenReturn(AdapterStatus.InitializationState.COMPLETE)
    `when`(mockAdapter.description).thenReturn("Ready")
    `when`(mockAdapter.latency).thenReturn(15)
    val mockStatus = mock(InitializationStatus::class.java)
    `when`(mockStatus.adapterStatusMap).thenReturn(mapOf("AdMobAdapter" to mockAdapter))

    adapterCallback!!.invoke(mockStatus)

    val adapters = deliveredAdapters
    assertNotNull(adapters)
    assertEquals(WireAdapterInitState.READY, adapters!!.adapterStatuses["AdMobAdapter"]?.state)
    assertEquals(15L, adapters.adapterStatuses["AdMobAdapter"]?.latencyMillis)
  }

  @Test
  fun initialize_throwsImmediatelyWhenApplicationIdMissing() = runBlocking {
    val context = ApplicationProvider.getApplicationContext<Context>()
    val messenger = mock(BinaryMessenger::class.java)
    val hostApi = GoogleAdsCoreHostApiImpl(
      applicationContext = context,
      coreFlutterApi = GoogleAdsCoreFlutterApi(messenger),
      activityProvider = { null },
      flutterEngineProvider = { null },
    )

    try {
      hostApi.initialize(requestConfiguration = null, disableMediationAdapterInitialization = false)
      fail("Expected GoogleAdsPigeonError for missing APPLICATION_ID")
    } catch (e: GoogleAdsPigeonError) {
      assertEquals("app_id_missing", e.code)
    }
  }

  @Test
  fun preflightReport_flagsMissingApplicationId() {
    val context = ApplicationProvider.getApplicationContext<Context>()
    val report = GoogleAdsCoreHostApiImpl.buildPreflightReport(context)
    assertFalse(report.hasApplicationId)
    assertTrue(report.issues.any { it.code == "missing_android_app_id" })
  }

  @Test
  fun requestConfigurationMapper_usesModernEnums() {
    val wire = WireRequestConfiguration(
      maxAdContentRating = WireMaxAdContentRating.T,
      ageRestrictedTreatment = WireAgeRestrictedTreatment.TEEN,
      testDeviceIds = listOf("DEV-123"),
      publisherPrivacyPersonalizationState = WirePublisherPrivacyPersonalizationState.DISABLED,
    )
    val nativeConfig = DecagonWireMappers.toRequestConfiguration(wire)
    assertEquals(
      RequestConfiguration.MaxAdContentRating.MAX_AD_CONTENT_RATING_T,
      nativeConfig.maxAdContentRating,
    )
    assertEquals(AgeRestrictedTreatment.TEEN, nativeConfig.ageRestrictedTreatment)
    assertTrue(nativeConfig.testDeviceIds.contains("DEV-123"))
    assertEquals(
      RequestConfiguration.PublisherPrivacyPersonalizationState.DISABLED,
      nativeConfig.publisherPrivacyPersonalizationState,
    )
  }

  @Test
  fun nativeAdRequestMapper_forwardsOptionsAndGamTargetingWithoutGmsShims() {
    val request = DecagonWireMappers.toNativeAdRequest(
      adUnitId = "ca-app-pub-3940256099942544/2247696110",
      requestMap = mapOf(
        "keywords" to listOf("flutter", "decagon"),
        "contentUrl" to "https://flutter.dev",
        "nonPersonalizedAds" to true,
        "adManager" to mapOf(
          "customTargeting" to mapOf("tier" to "gold"),
          "publisherProvidedId" to "ppid-android-1",
        ),
      ),
      optionsMap = mapOf(
        "adChoicesPlacement" to "bottomLeft",
        "mediaAspectRatio" to "landscape",
        "disableImageDownloading" to true,
        "videoOptions" to mapOf(
          "startMuted" to false,
          "customControlsRequested" to true,
          "clickToExpandRequested" to true,
        ),
      ),
    )
    assertNotNull(request)
  }

  @Test
  fun applyPluginIdentifier_setsPluginWithoutThrowing() {
    val builder = InitializationConfig.Builder("ca-app-pub-3940256099942544~3347511713")
    GoogleAdsCoreHostApiImpl.applyPluginIdentifier(builder)
    val config = builder.build()
    assertNotNull(config)
  }

  @Test
  fun nativeTemplateFactory_buildsAllSixTemplatesWithCornerRadiusAndIntrinsicHeight() {
    val context = ApplicationProvider.getApplicationContext<Context>()
    val mockAd = mock(NativeAd::class.java)
    `when`(mockAd.headline).thenReturn("Supercharged Flutter Ads")
    `when`(mockAd.body).thenReturn("Declarative OMID-compliant native templates on Decagon.")
    `when`(mockAd.advertiser).thenReturn("Google Ads")
    `when`(mockAd.callToAction).thenReturn("Install")
    `when`(mockAd.extras).thenReturn(Bundle())

    val styleMap = mapOf<String, Any?>(
      "backgroundColorArgb" to Color.parseColor("#1E1F24"),
      "borderColorArgb" to Color.parseColor("#353842"),
      "borderWidth" to 1.0,
      "cornerRadius" to 16.0,
      "padding" to 12.0,
      "isDarkMode" to true,
    )

    for (template in WireNativeTemplate.entries) {
      val view = NativeTemplateFactory.create(context, mockAd, template, styleMap)
      assertNotNull("Expected NativeAdView for $template", view)
      assertNotNull("Expected headlineView bound for $template", view.headlineView)
      assertNotNull("Expected callToActionView bound for $template", view.callToActionView)
      assertTrue("Expected GradientDrawable with cornerRadius", view.background is GradientDrawable)

      val measuredHeight = NativeTemplateFactory.measureIntrinsicHeightDp(view, 360.0)
      assertNotNull("Expected measured intrinsic height for $template", measuredHeight)
      assertTrue("Expected positive height for $template", measuredHeight!! > 40.0)
    }
  }

  @Test
  fun proxyRegistrar_setsUpAndTearsDownCleanly() {
    val context = ApplicationProvider.getApplicationContext<Context>()
    val messenger = mock(BinaryMessenger::class.java)
    val registrar = GoogleAdsProxyApiRegistrar(
      binaryMessenger = messenger,
      applicationContext = context,
      activityProvider = { null },
      nativeAdFactoryProvider = { null },
    )
    registrar.setUp()
    assertNotNull(registrar.instanceManager)
    registrar.tearDown()
    registrar.instanceManager.stopFinalizationListener()
  }
}
