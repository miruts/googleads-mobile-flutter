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

import android.app.Activity
import android.content.Context
import android.content.pm.PackageManager
import android.util.Log
import com.google.android.libraries.ads.mobile.sdk.MobileAds
import com.google.android.libraries.ads.mobile.sdk.banner.AdSize
import com.google.android.libraries.ads.mobile.sdk.common.RequestConfiguration
import com.google.android.libraries.ads.mobile.sdk.initialization.InitializationConfig
import com.google.android.ump.UserMessagingPlatform
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.plugins.webviewflutter.WebViewFlutterAndroidExternalApi
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.launch
import kotlinx.coroutines.suspendCancellableCoroutine
import kotlinx.coroutines.withContext
import kotlin.coroutines.resume
import kotlin.coroutines.resumeWithException

/**
 * Pure Kotlin + Coroutines Decagon & UMP 4.0.0 host API implementation.
 */
internal class GoogleAdsCoreHostApiImpl(
  private val applicationContext: Context,
  private val sdkReadyGate: SdkReadyGate,
  private val activityProvider: () -> Activity?,
  private val flutterEngineProvider: () -> FlutterEngine?,
) : GoogleAdsCoreHostApi {

  private var disableMediationInitFlag = false
  private var pendingRequestConfiguration: RequestConfiguration? = null

  companion object {
    private const val TAG = "GoogleAdsCoreHostApi"

    internal fun applyPluginIdentifier(builder: InitializationConfig.Builder) {
      try {
        val method = InitializationConfig.Builder::class.java
          .getDeclaredMethod("setPlugin", String::class.java)
        method.isAccessible = true
        method.invoke(builder, Constants.REQUEST_AGENT)
      } catch (e: Exception) {
        Log.w(TAG, "Unable to set plugin identifier on InitializationConfig.Builder.", e)
      }
    }

    internal fun readApplicationId(context: Context): String? {
      return try {
        val appInfo = context.packageManager.getApplicationInfo(
          context.packageName,
          PackageManager.GET_META_DATA,
        )
        appInfo.metaData?.getString(Constants.APPLICATION_ID_KEY)?.takeIf { it.isNotBlank() }
      } catch (_: Exception) {
        null
      }
    }

    internal fun buildPreflightReport(context: Context): WirePreflightReport {
      val appId = readApplicationId(context)
      val issues = mutableListOf<WirePreflightIssue>()
      if (appId == null) {
        issues.add(
          WirePreflightIssue(
            code = "missing_android_app_id",
            severity = WirePreflightSeverity.ERROR,
            message = "Missing com.google.android.gms.ads.APPLICATION_ID in AndroidManifest.xml.",
            remediation = "Add <meta-data android:name=\"com.google.android.gms.ads.APPLICATION_ID\" android:value=\"ca-app-pub-...\"/> under <application>.",
          ),
        )
      } else if (!appId.startsWith("ca-app-pub-") || !appId.contains("~")) {
        issues.add(
          WirePreflightIssue(
            code = "malformed_android_app_id",
            severity = WirePreflightSeverity.WARNING,
            message = "APPLICATION_ID \"$appId\" does not match expected ca-app-pub-XXXX~YYYY format.",
            remediation = "Verify your AdMob App ID (uses '~', not '/') in AndroidManifest.xml.",
          ),
        )
      }
      return WirePreflightReport(
        hasApplicationId = appId != null,
        applicationId = appId,
        skAdNetworkCount = 0,
        issues = issues,
      )
    }
  }

  override suspend fun initialize(
    requestConfiguration: WireRequestConfiguration?,
    disableMediationAdapterInitialization: Boolean,
  ): WireInitializationStatus {
    val appId = readApplicationId(applicationContext)
    if (appId == null) {
      val message =
        "Missing com.google.android.gms.ads.APPLICATION_ID in AndroidManifest.xml. " +
          "Cannot initialize Google Mobile Ads SDK."
      sdkReadyGate.markFailed(message)
      throw GoogleAdsPigeonError("app_id_missing", message, null)
    }

    val effectiveConfig = requestConfiguration?.let(DecagonWireMappers::toRequestConfiguration)
      ?: pendingRequestConfiguration
      ?: currentRequestConfiguration()
    pendingRequestConfiguration = null

    val builder = InitializationConfig.Builder(appId)
      .setRequestConfiguration(effectiveConfig)
    if (disableMediationAdapterInitialization || disableMediationInitFlag) {
      builder.disableMediationAdapterInitialization()
    }
    applyPluginIdentifier(builder)
    val config = builder.build()

    sdkReadyGate.markInitializing()
    return suspendCancellableCoroutine { cont ->
      // Decagon requires MobileAds.initialize() off the main thread.
      kotlinx.coroutines.CoroutineScope(Dispatchers.IO).launch {
        try {
          MobileAds.initialize(applicationContext, config) { status ->
            if (cont.isActive) {
              cont.resume(DecagonWireMappers.toWireInitializationStatus(status))
            }
          }
          // Unblock queued main-thread SDK calls as soon as initialize() returns.
          sdkReadyGate.markReady()
        } catch (t: Throwable) {
          sdkReadyGate.markFailed(t.message ?: "MobileAds.initialize failed")
          if (cont.isActive) {
            cont.resumeWithException(
              GoogleAdsPigeonError("init_failed", t.message ?: "MobileAds.initialize failed", null),
            )
          }
        }
      }
    }
  }

  private fun currentRequestConfiguration(): RequestConfiguration {
    pendingRequestConfiguration?.let { return it }
    return try {
      MobileAds.getRequestConfiguration()
    } catch (_: IllegalStateException) {
      RequestConfiguration.Builder().build()
    }
  }

  override fun runPreflightCheck(): WirePreflightReport =
    buildPreflightReport(applicationContext)

  override fun getVersionString(): String = MobileAds.getVersion().toString()

  override fun updateRequestConfiguration(configuration: WireRequestConfiguration) {
    val nativeConfig = DecagonWireMappers.toRequestConfiguration(configuration)
    sdkReadyGate.runWhenReady(
      onReady = {
        try {
          MobileAds.setRequestConfiguration(nativeConfig)
          pendingRequestConfiguration = null
        } catch (_: IllegalStateException) {
          pendingRequestConfiguration = nativeConfig
        }
      },
    )
  }

  override fun getRequestConfiguration(): WireRequestConfiguration =
    DecagonWireMappers.toWireRequestConfiguration(currentRequestConfiguration())

  override fun setAppMuted(muted: Boolean) {
    sdkReadyGate.runWhenReady(onReady = { MobileAds.setUserMutedApp(muted) })
  }

  override fun setAppVolume(volume: Double) {
    sdkReadyGate.runWhenReady(
      onReady = { MobileAds.setUserControlledAppVolume(volume.toFloat()) },
    )
  }

  override fun disableMediationInitialization() {
    disableMediationInitFlag = true
  }

  override suspend fun openAdInspector() {
    suspendCancellableCoroutine { cont ->
      sdkReadyGate.runWhenReady(
        onReady = {
          MobileAds.openAdInspector { error ->
            if (!cont.isActive) return@openAdInspector
            if (error != null) {
              cont.resumeWithException(
                GoogleAdsPigeonError(
                  error.code.value.toString(),
                  error.message,
                  Constants.DECAGON_DOMAIN,
                ),
              )
            } else {
              cont.resume(Unit)
            }
          }
        },
        onFailure = { reason ->
          if (cont.isActive) {
            cont.resumeWithException(GoogleAdsPigeonError("sdk_not_ready", reason, null))
          }
        },
      )
    }
  }

  override fun openDebugMenu(adUnitId: String) {
    val activity = activityProvider() ?: return
    sdkReadyGate.runWhenReady(onReady = { MobileAds.openDebugMenu(activity, adUnitId) })
  }

  override fun registerWebView(webViewId: Long) {
    val engine = flutterEngineProvider() ?: return
    val webView = WebViewFlutterAndroidExternalApi.getWebView(engine, webViewId) ?: return
    sdkReadyGate.runWhenReady(onReady = { MobileAds.registerWebView(webView) })
  }

  override fun resolveLargeAnchoredAdaptiveBannerSize(
    width: Long,
    orientation: WireAdOrientation,
  ): WireAdSize {
    val ctx = activityProvider() ?: applicationContext
    val adSize = when (orientation) {
      WireAdOrientation.PORTRAIT ->
        AdSize.getLargePortraitAnchoredAdaptiveBannerAdSize(ctx, width.toInt())
      WireAdOrientation.LANDSCAPE ->
        AdSize.getLargeLandscapeAnchoredAdaptiveBannerAdSize(ctx, width.toInt())
      WireAdOrientation.CURRENT ->
        AdSize.getLargeAnchoredAdaptiveBannerAdSize(ctx, width.toInt())
    }
    return WireAdSize(
      width = adSize.width.toLong(),
      height = adSize.height.toLong(),
      type = WireAdSizeType.LARGE_ANCHORED_ADAPTIVE,
      orientation = orientation,
      maxHeight = null,
    )
  }

  override fun resolveInlineAdaptiveBannerSize(
    width: Long,
    orientation: WireAdOrientation,
    maxHeight: Long?,
  ): WireAdSize {
    val ctx = activityProvider() ?: applicationContext
    val adSize = when {
      maxHeight != null -> AdSize.getInlineAdaptiveBannerAdSize(width.toInt(), maxHeight.toInt())
      orientation == WireAdOrientation.PORTRAIT ->
        AdSize.getPortraitInlineAdaptiveBannerAdSize(ctx, width.toInt())
      orientation == WireAdOrientation.LANDSCAPE ->
        AdSize.getLandscapeInlineAdaptiveBannerAdSize(ctx, width.toInt())
      else -> AdSize.getCurrentOrientationInlineAdaptiveBannerAdSize(ctx, width.toInt())
    }
    return WireAdSize(
      width = adSize.width.toLong(),
      height = adSize.height.toLong(),
      type = WireAdSizeType.INLINE_ADAPTIVE,
      orientation = orientation,
      maxHeight = maxHeight,
    )
  }

  private fun consentInformation() =
    UserMessagingPlatform.getConsentInformation(applicationContext)

  override suspend fun requestConsentInfoUpdate(options: WireConsentRequestOptions) {
    val activity = activityProvider()
      ?: throw GoogleAdsPigeonError(
        "4",
        "No Activity attached while requesting UMP consent info update.",
        Constants.UMP_DOMAIN,
      )
    val params = DecagonWireMappers.toConsentRequestParameters(activity, options)
    withContext(Dispatchers.Main) {
      suspendCancellableCoroutine { cont ->
        consentInformation().requestConsentInfoUpdate(
          activity,
          params,
          { if (cont.isActive) cont.resume(Unit) },
          { formError ->
            if (cont.isActive) {
              cont.resumeWithException(
                GoogleAdsPigeonError(
                  formError.errorCode.toString(),
                  formError.message,
                  Constants.UMP_DOMAIN,
                ),
              )
            }
          },
        )
      }
    }
  }

  override suspend fun loadAndShowConsentFormIfRequired() {
    val activity = activityProvider()
      ?: throw GoogleAdsPigeonError(
        "4",
        "No Activity attached while showing UMP consent form.",
        Constants.UMP_DOMAIN,
      )
    withContext(Dispatchers.Main) {
      suspendCancellableCoroutine { cont ->
        UserMessagingPlatform.loadAndShowConsentFormIfRequired(activity) { formError ->
          if (!cont.isActive) return@loadAndShowConsentFormIfRequired
          if (formError != null) {
            cont.resumeWithException(
              GoogleAdsPigeonError(
                formError.errorCode.toString(),
                formError.message,
                Constants.UMP_DOMAIN,
              ),
            )
          } else {
            cont.resume(Unit)
          }
        }
      }
    }
  }

  override suspend fun showPrivacyOptionsForm() {
    val activity = activityProvider()
      ?: throw GoogleAdsPigeonError(
        "4",
        "No Activity attached while showing UMP privacy options form.",
        Constants.UMP_DOMAIN,
      )
    withContext(Dispatchers.Main) {
      suspendCancellableCoroutine { cont ->
        UserMessagingPlatform.showPrivacyOptionsForm(activity) { formError ->
          if (!cont.isActive) return@showPrivacyOptionsForm
          if (formError != null) {
            cont.resumeWithException(
              GoogleAdsPigeonError(
                formError.errorCode.toString(),
                formError.message,
                Constants.UMP_DOMAIN,
              ),
            )
          } else {
            cont.resume(Unit)
          }
        }
      }
    }
  }

  override fun canRequestAds(): Boolean = consentInformation().canRequestAds()

  override fun getConsentStatus(): WireConsentStatus =
    DecagonWireMappers.toWireConsentStatus(consentInformation().consentStatus)

  override fun getPrivacyOptionsRequirementStatus(): WirePrivacyOptionsStatus =
    DecagonWireMappers.toWirePrivacyOptionsStatus(
      consentInformation().privacyOptionsRequirementStatus,
    )

  override fun resetConsent() {
    consentInformation().reset()
  }
}
