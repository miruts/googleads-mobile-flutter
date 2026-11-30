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
import android.os.Handler
import android.os.Looper
import android.view.View
import com.google.android.libraries.ads.mobile.sdk.appopen.AppOpenAd
import com.google.android.libraries.ads.mobile.sdk.appopen.AppOpenAdEventCallback
import com.google.android.libraries.ads.mobile.sdk.appopen.AppOpenAdPreloader
import com.google.android.libraries.ads.mobile.sdk.banner.AdView
import com.google.android.libraries.ads.mobile.sdk.banner.BannerAd
import com.google.android.libraries.ads.mobile.sdk.banner.BannerAdEventCallback
import com.google.android.libraries.ads.mobile.sdk.common.AdLoadCallback
import com.google.android.libraries.ads.mobile.sdk.common.AdValue
import com.google.android.libraries.ads.mobile.sdk.common.FullScreenContentError
import com.google.android.libraries.ads.mobile.sdk.common.LoadAdError
import com.google.android.libraries.ads.mobile.sdk.common.PreloadCallback
import com.google.android.libraries.ads.mobile.sdk.common.PreloadConfiguration
import com.google.android.libraries.ads.mobile.sdk.common.ResponseInfo
import com.google.android.libraries.ads.mobile.sdk.interstitial.InterstitialAd
import com.google.android.libraries.ads.mobile.sdk.interstitial.InterstitialAdEventCallback
import com.google.android.libraries.ads.mobile.sdk.interstitial.InterstitialAdPreloader
import com.google.android.libraries.ads.mobile.sdk.nativead.NativeAd
import com.google.android.libraries.ads.mobile.sdk.nativead.NativeAdEventCallback
import com.google.android.libraries.ads.mobile.sdk.nativead.NativeAdLoader
import com.google.android.libraries.ads.mobile.sdk.nativead.NativeAdLoaderCallback
import com.google.android.libraries.ads.mobile.sdk.nativead.NativeAdView
import com.google.android.libraries.ads.mobile.sdk.rewarded.RewardedAd
import com.google.android.libraries.ads.mobile.sdk.rewarded.RewardedAdEventCallback
import com.google.android.libraries.ads.mobile.sdk.rewarded.RewardedAdPreloader
import com.google.android.libraries.ads.mobile.sdk.rewarded.ServerSideVerificationOptions
import com.google.android.libraries.ads.mobile.sdk.rewardedinterstitial.RewardedInterstitialAd
import com.google.android.libraries.ads.mobile.sdk.rewardedinterstitial.RewardedInterstitialAdEventCallback
import com.google.android.libraries.ads.mobile.sdk.rewardedinterstitial.RewardedInterstitialAdPreloader
import io.flutter.plugin.common.BinaryMessenger
import io.flutter.plugin.platform.PlatformView
import java.util.concurrent.ConcurrentHashMap

internal interface AdPlatformViewProvider {
  fun asPlatformView(): PlatformView?
}

/** GC-tracked Decagon Banner host bound to Pigeon's `BannerAdProxy`. */
class BannerAdHost : AdPlatformViewProvider {
  internal var adView: AdView? = null
  internal var bannerAd: BannerAd? = null

  override fun asPlatformView(): PlatformView? {
    val view = adView ?: return null
    return object : PlatformView {
      override fun getView(): View = view
      override fun dispose() {}
    }
  }

  internal fun dispose() {
    bannerAd = null
    adView?.destroy()
    adView = null
  }
}

/** GC-tracked Decagon NativeAd host bound to Pigeon's `NativeAdProxy`. */
class NativeAdHost : AdPlatformViewProvider {
  internal var nativeAd: NativeAd? = null
  internal var nativeAdView: NativeAdView? = null

  override fun asPlatformView(): PlatformView? {
    val view = nativeAdView ?: return null
    return object : PlatformView {
      override fun getView(): View = view
      override fun dispose() {}
    }
  }

  internal fun dispose() {
    nativeAdView?.destroy()
    nativeAdView = null
    nativeAd?.destroy()
    nativeAd = null
  }
}

/** GC-tracked Decagon full-screen ad host (single-load or polled from Preloader). */
class FullScreenAdHost {
  internal var interstitialAd: InterstitialAd? = null
  internal var rewardedAd: RewardedAd? = null
  internal var rewardedInterstitialAd: RewardedInterstitialAd? = null
  internal var appOpenAd: AppOpenAd? = null

  internal fun responseInfo(): ResponseInfo? =
    interstitialAd?.getResponseInfo()
      ?: rewardedAd?.getResponseInfo()
      ?: rewardedInterstitialAd?.getResponseInfo()
      ?: appOpenAd?.getResponseInfo()

  internal fun rewardItemMap(): Map<String, Any?>? {
    val reward = rewardedAd?.getRewardItem() ?: rewardedInterstitialAd?.getRewardItem()
    return DecagonWireMappers.toRewardItemMap(reward)
  }

  internal fun dispose() {
    interstitialAd = null
    rewardedAd = null
    rewardedInterstitialAd = null
    appOpenAd = null
  }
}

/** Host managing all 4 Decagon preloaders cleanly without cross-format wipe bugs. */
class PreloaderHost {
  internal val adUnitsByKey = ConcurrentHashMap<String, String>()

  internal fun key(format: WirePreloadableFormat, preloadId: String): String =
    "${format.name}::$preloadId"
}

internal class GoogleAdsProxyApiRegistrar(
  binaryMessenger: BinaryMessenger,
  private val applicationContext: Context,
  private val sdkReadyGate: SdkReadyGate,
  private val activityProvider: () -> Activity?,
  private val nativeAdFactoryProvider: (String) -> NativeAdFactory?,
) : GoogleAdsApiPigeonProxyApiRegistrar(binaryMessenger) {

  private val mainHandler = Handler(Looper.getMainLooper())
  private val bannerApi by lazy { BannerAdProxyApiImpl(this) }
  private val nativeApi by lazy { NativeAdProxyApiImpl(this) }
  private val fullScreenApi by lazy { FullScreenAdProxyApiImpl(this) }
  private val preloaderApi by lazy { PreloaderProxyApiImpl(this) }

  internal fun runOnMain(block: () -> Unit) {
    if (Looper.myLooper() == Looper.getMainLooper()) {
      block()
    } else {
      mainHandler.post(block)
    }
  }

  internal fun currentContext(): Context = activityProvider() ?: applicationContext
  internal fun currentActivity(): Activity? = activityProvider()
  internal fun sdkGate(): SdkReadyGate = sdkReadyGate
  internal fun nativeFactory(factoryId: String): NativeAdFactory? = nativeAdFactoryProvider(factoryId)

  override fun getPigeonApiBannerAdProxy(): PigeonApiBannerAdProxy = bannerApi
  override fun getPigeonApiNativeAdProxy(): PigeonApiNativeAdProxy = nativeApi
  override fun getPigeonApiFullScreenAdProxy(): PigeonApiFullScreenAdProxy = fullScreenApi
  override fun getPigeonApiPreloaderProxy(): PigeonApiPreloaderProxy = preloaderApi
}

private class BannerAdProxyApiImpl(
  private val registrar: GoogleAdsProxyApiRegistrar,
) : PigeonApiBannerAdProxy(registrar) {

  override fun pigeon_defaultConstructor(): BannerAdHost = BannerAdHost()

  override fun load(
    pigeon_instance: BannerAdHost,
    adUnitId: String,
    sizes: List<Map<String, Any?>>,
    request: Map<String, Any?>,
    callback: (Result<Map<String, Any?>>) -> Unit,
  ) {
    registrar.sdkGate().runWhenReady(
      onReady = {
        val ctx = registrar.currentContext()
        val adView = AdView(ctx)
        pigeon_instance.adView = adView
        val bannerRequest = DecagonWireMappers.toBannerAdRequest(ctx, adUnitId, sizes, request)

        adView.loadAd(
          bannerRequest,
          object : AdLoadCallback<BannerAd> {
            override fun onAdLoaded(ad: BannerAd) {
              registrar.runOnMain {
                val activity = registrar.currentActivity()
                if (activity == null) {
                  callback(
                    Result.success(
                      mapOf(
                        "error" to mapOf(
                          "code" to 0,
                          "domain" to Constants.DECAGON_DOMAIN,
                          "message" to "No Activity attached to register BannerAd.",
                        ),
                      ),
                    ),
                  )
                  return@runOnMain
                }
                pigeon_instance.bannerAd = ad
                ad.adEventCallback = object : BannerAdEventCallback {
                  override fun onAdImpression() {
                    registrar.runOnMain { onImpression(pigeon_instance) {} }
                  }

                  override fun onAdClicked() {
                    registrar.runOnMain { onClicked(pigeon_instance) {} }
                  }

                  override fun onAdPaid(value: AdValue) {
                    val (micros, precision, currency) = DecagonWireMappers.toAdValueTuple(value)
                    registrar.runOnMain {
                      onPaid(pigeon_instance, micros, precision, currency) {}
                    }
                  }

                  override fun onAppEvent(name: String, data: String?) {
                    registrar.runOnMain {
                      onAppEvent(pigeon_instance, name, data.orEmpty()) {}
                    }
                  }
                }
                adView.registerBannerAd(ad, activity)
                callback(
                  Result.success(
                    mapOf(
                      "responseInfo" to DecagonWireMappers.toResponseInfoMap(ad.getResponseInfo()),
                      "resolvedSize" to DecagonWireMappers.toAdSizeMap(ad.getAdSize()),
                      "isCollapsible" to ad.isCollapsible(),
                    ),
                  ),
                )
              }
            }

            override fun onAdFailedToLoad(adError: LoadAdError) {
              registrar.runOnMain {
                callback(Result.success(mapOf("error" to DecagonErrorMapper.toErrorMap(adError))))
              }
            }
          },
        )
      },
      onFailure = { reason ->
        callback(
          Result.success(
            mapOf(
              "error" to mapOf(
                "code" to 8,
                "domain" to Constants.DECAGON_DOMAIN,
                "message" to reason,
              ),
            ),
          ),
        )
      },
    )
  }

  override fun disposeAd(pigeon_instance: BannerAdHost) {
    registrar.runOnMain { pigeon_instance.dispose() }
  }
}

private class NativeAdProxyApiImpl(
  private val registrar: GoogleAdsProxyApiRegistrar,
) : PigeonApiNativeAdProxy(registrar) {

  override fun pigeon_defaultConstructor(): NativeAdHost = NativeAdHost()

  override fun load(
    pigeon_instance: NativeAdHost,
    adUnitId: String,
    request: Map<String, Any?>,
    options: Map<String, Any?>,
    template: WireNativeTemplate?,
    style: Map<String, Any?>?,
    factoryId: String?,
    customOptions: Map<String, Any?>?,
    initialWidth: Double?,
    callback: (Result<Map<String, Any?>>) -> Unit,
  ) {
    registrar.sdkGate().runWhenReady(
      onReady = {
        val nativeRequest = DecagonWireMappers.toNativeAdRequest(adUnitId, request, options)
        NativeAdLoader.load(
          nativeRequest,
          object : NativeAdLoaderCallback {
            override fun onNativeAdLoaded(nativeAd: NativeAd) {
              registrar.runOnMain {
                val ctx = registrar.currentContext()
                val view: NativeAdView? = when {
                  factoryId != null -> {
                    val factory = registrar.nativeFactory(factoryId)
                    factory?.createNativeAd(nativeAd, customOptions)
                  }
                  else -> NativeTemplateFactory.create(
                    ctx,
                    nativeAd,
                    template ?: WireNativeTemplate.CARD_MEDIA_TOP,
                    style,
                  )
                }

                if (view == null) {
                  nativeAd.destroy()
                  callback(
                    Result.success(
                      mapOf(
                        "error" to mapOf(
                          "code" to 1,
                          "domain" to Constants.DECAGON_DOMAIN,
                          "message" to "No NativeAdFactory registered for factoryId=\"$factoryId\".",
                        ),
                      ),
                    ),
                  )
                  return@runOnMain
                }

                pigeon_instance.nativeAd = nativeAd
                pigeon_instance.nativeAdView = view
                nativeAd.adEventCallback = object : NativeAdEventCallback {
                  override fun onAdImpression() {
                    registrar.runOnMain { onImpression(pigeon_instance) {} }
                  }

                  override fun onAdClicked() {
                    registrar.runOnMain { onClicked(pigeon_instance) {} }
                  }

                  override fun onAdPaid(value: AdValue) {
                    val (micros, precision, currency) = DecagonWireMappers.toAdValueTuple(value)
                    registrar.runOnMain {
                      onPaid(pigeon_instance, micros, precision, currency) {}
                    }
                  }

                  override fun onAdShowedFullScreenContent() {
                    registrar.runOnMain { onOpened(pigeon_instance) {} }
                  }

                  override fun onAdDismissedFullScreenContent() {
                    registrar.runOnMain { onClosed(pigeon_instance) {} }
                  }
                }

                val measuredHeight = initialWidth?.let {
                  NativeTemplateFactory.measureIntrinsicHeightDp(view, it)
                }

                callback(
                  Result.success(
                    mapOf(
                      "responseInfo" to
                        DecagonWireMappers.toResponseInfoMap(nativeAd.getResponseInfo()),
                      "intrinsicHeight" to measuredHeight,
                    ),
                  ),
                )
              }
            }

            override fun onAdFailedToLoad(adError: LoadAdError) {
              registrar.runOnMain {
                callback(Result.success(mapOf("error" to DecagonErrorMapper.toErrorMap(adError))))
              }
            }
          },
        )
      },
      onFailure = { reason ->
        callback(
          Result.success(
            mapOf(
              "error" to mapOf(
                "code" to 8,
                "domain" to Constants.DECAGON_DOMAIN,
                "message" to reason,
              ),
            ),
          ),
        )
      },
    )
  }

  override fun measureHeight(pigeon_instance: NativeAdHost, width: Double): Double? {
    val view = pigeon_instance.nativeAdView ?: return null
    return NativeTemplateFactory.measureIntrinsicHeightDp(view, width)
  }

  override fun disposeAd(pigeon_instance: NativeAdHost) {
    registrar.runOnMain { pigeon_instance.dispose() }
  }
}

private class FullScreenAdProxyApiImpl(
  private val registrar: GoogleAdsProxyApiRegistrar,
) : PigeonApiFullScreenAdProxy(registrar) {

  override fun pigeon_defaultConstructor(): FullScreenAdHost = FullScreenAdHost()

  override fun load(
    pigeon_instance: FullScreenAdHost,
    format: WireAdFormat,
    adUnitId: String,
    request: Map<String, Any?>,
    callback: (Result<Map<String, Any?>>) -> Unit,
  ) {
    registrar.sdkGate().runWhenReady(
      onReady = {
        val adRequest = DecagonWireMappers.toAdRequest(adUnitId, request)
        when (format) {
          WireAdFormat.INTERSTITIAL -> InterstitialAd.load(
            adRequest,
            object : AdLoadCallback<InterstitialAd> {
              override fun onAdLoaded(ad: InterstitialAd) {
                registrar.runOnMain {
                  pigeon_instance.interstitialAd = ad
                  callback(
                    Result.success(
                      mapOf(
                        "responseInfo" to
                          DecagonWireMappers.toResponseInfoMap(ad.getResponseInfo()),
                      ),
                    ),
                  )
                }
              }

              override fun onAdFailedToLoad(adError: LoadAdError) {
                registrar.runOnMain {
                  callback(Result.success(mapOf("error" to DecagonErrorMapper.toErrorMap(adError))))
                }
              }
            },
          )

          WireAdFormat.REWARDED -> RewardedAd.load(
            adRequest,
            object : AdLoadCallback<RewardedAd> {
              override fun onAdLoaded(ad: RewardedAd) {
                registrar.runOnMain {
                  pigeon_instance.rewardedAd = ad
                  callback(
                    Result.success(
                      mapOf(
                        "responseInfo" to
                          DecagonWireMappers.toResponseInfoMap(ad.getResponseInfo()),
                        "rewardItem" to DecagonWireMappers.toRewardItemMap(ad.getRewardItem()),
                      ),
                    ),
                  )
                }
              }

              override fun onAdFailedToLoad(adError: LoadAdError) {
                registrar.runOnMain {
                  callback(Result.success(mapOf("error" to DecagonErrorMapper.toErrorMap(adError))))
                }
              }
            },
          )

          WireAdFormat.REWARDED_INTERSTITIAL -> RewardedInterstitialAd.load(
            adRequest,
            object : AdLoadCallback<RewardedInterstitialAd> {
              override fun onAdLoaded(ad: RewardedInterstitialAd) {
                registrar.runOnMain {
                  pigeon_instance.rewardedInterstitialAd = ad
                  callback(
                    Result.success(
                      mapOf(
                        "responseInfo" to
                          DecagonWireMappers.toResponseInfoMap(ad.getResponseInfo()),
                        "rewardItem" to DecagonWireMappers.toRewardItemMap(ad.getRewardItem()),
                      ),
                    ),
                  )
                }
              }

              override fun onAdFailedToLoad(adError: LoadAdError) {
                registrar.runOnMain {
                  callback(Result.success(mapOf("error" to DecagonErrorMapper.toErrorMap(adError))))
                }
              }
            },
          )

          WireAdFormat.APP_OPEN -> AppOpenAd.load(
            adRequest,
            object : AdLoadCallback<AppOpenAd> {
              override fun onAdLoaded(ad: AppOpenAd) {
                registrar.runOnMain {
                  pigeon_instance.appOpenAd = ad
                  callback(
                    Result.success(
                      mapOf(
                        "responseInfo" to
                          DecagonWireMappers.toResponseInfoMap(ad.getResponseInfo()),
                      ),
                    ),
                  )
                }
              }

              override fun onAdFailedToLoad(adError: LoadAdError) {
                registrar.runOnMain {
                  callback(Result.success(mapOf("error" to DecagonErrorMapper.toErrorMap(adError))))
                }
              }
            },
          )

          else -> callback(
            Result.success(
              mapOf(
                "error" to mapOf(
                  "code" to 1,
                  "domain" to Constants.DECAGON_DOMAIN,
                  "message" to "Unsupported full-screen format: $format",
                ),
              ),
            ),
          )
        }
      },
      onFailure = { reason ->
        callback(
          Result.success(
            mapOf(
              "error" to mapOf(
                "code" to 8,
                "domain" to Constants.DECAGON_DOMAIN,
                "message" to reason,
              ),
            ),
          ),
        )
      },
    )
  }

  override fun getRewardItem(pigeon_instance: FullScreenAdHost): Map<String, Any?>? =
    pigeon_instance.rewardItemMap()

  override fun getResponseInfo(pigeon_instance: FullScreenAdHost): Map<String, Any?>? =
    DecagonWireMappers.toResponseInfoMap(pigeon_instance.responseInfo())

  override fun setImmersiveMode(pigeon_instance: FullScreenAdHost, enabled: Boolean) {
    pigeon_instance.interstitialAd?.setImmersiveMode(enabled)
    pigeon_instance.rewardedAd?.setImmersiveMode(enabled)
    pigeon_instance.rewardedInterstitialAd?.setImmersiveMode(enabled)
    pigeon_instance.appOpenAd?.setImmersiveMode(enabled)
  }

  override fun setServerSideVerificationOptions(
    pigeon_instance: FullScreenAdHost,
    userId: String?,
    customData: String?,
  ) {
    val options = ServerSideVerificationOptions(userId.orEmpty(), customData.orEmpty())
    pigeon_instance.rewardedAd?.setServerSideVerificationOptions(options)
    pigeon_instance.rewardedInterstitialAd?.setServerSideVerificationOptions(options)
  }

  override fun show(pigeon_instance: FullScreenAdHost) {
    registrar.runOnMain {
      val activity = registrar.currentActivity()
      if (activity == null) {
        onFailedToShow(
          pigeon_instance,
          2L,
          Constants.DECAGON_DOMAIN,
          "No Activity attached to present full-screen ad.",
        ) {}
        return@runOnMain
      }

      fun emitShowError(error: FullScreenContentError) {
        val code = DecagonErrorMapper.mapPresentationErrorCode(error.code).toLong()
        registrar.runOnMain {
          onFailedToShow(pigeon_instance, code, Constants.DECAGON_DOMAIN, error.message) {}
        }
      }

      fun emitPaid(value: AdValue) {
        val (micros, precision, currency) = DecagonWireMappers.toAdValueTuple(value)
        registrar.runOnMain { onPaid(pigeon_instance, micros, precision, currency) {} }
      }

      when {
        pigeon_instance.interstitialAd != null -> {
          val ad = pigeon_instance.interstitialAd!!
          ad.adEventCallback = object : InterstitialAdEventCallback {
            override fun onAdShowedFullScreenContent() {
              registrar.runOnMain { onShowed(pigeon_instance) {} }
            }

            override fun onAdDismissedFullScreenContent() {
              registrar.runOnMain { onDismissed(pigeon_instance) {} }
            }

            override fun onAdFailedToShowFullScreenContent(
              fullScreenContentError: FullScreenContentError,
            ) = emitShowError(fullScreenContentError)

            override fun onAdImpression() {
              registrar.runOnMain { onImpression(pigeon_instance) {} }
            }

            override fun onAdClicked() {
              registrar.runOnMain { onClicked(pigeon_instance) {} }
            }

            override fun onAdPaid(value: AdValue) = emitPaid(value)

            override fun onAppEvent(name: String, data: String?) {
              registrar.runOnMain { onAppEvent(pigeon_instance, name, data.orEmpty()) {} }
            }
          }
          ad.show(activity)
        }

        pigeon_instance.rewardedAd != null -> {
          val ad = pigeon_instance.rewardedAd!!
          ad.adEventCallback = object : RewardedAdEventCallback {
            override fun onAdShowedFullScreenContent() {
              registrar.runOnMain { onShowed(pigeon_instance) {} }
            }

            override fun onAdDismissedFullScreenContent() {
              registrar.runOnMain { onDismissed(pigeon_instance) {} }
            }

            override fun onAdFailedToShowFullScreenContent(
              fullScreenContentError: FullScreenContentError,
            ) = emitShowError(fullScreenContentError)

            override fun onAdImpression() {
              registrar.runOnMain { onImpression(pigeon_instance) {} }
            }

            override fun onAdClicked() {
              registrar.runOnMain { onClicked(pigeon_instance) {} }
            }

            override fun onAdPaid(value: AdValue) = emitPaid(value)
          }
          ad.show(activity) { reward ->
            registrar.runOnMain {
              onEarnedReward(pigeon_instance, reward.amount.toLong(), reward.type) {}
            }
          }
        }

        pigeon_instance.rewardedInterstitialAd != null -> {
          val ad = pigeon_instance.rewardedInterstitialAd!!
          ad.adEventCallback = object : RewardedInterstitialAdEventCallback {
            override fun onAdShowedFullScreenContent() {
              registrar.runOnMain { onShowed(pigeon_instance) {} }
            }

            override fun onAdDismissedFullScreenContent() {
              registrar.runOnMain { onDismissed(pigeon_instance) {} }
            }

            override fun onAdFailedToShowFullScreenContent(
              fullScreenContentError: FullScreenContentError,
            ) = emitShowError(fullScreenContentError)

            override fun onAdImpression() {
              registrar.runOnMain { onImpression(pigeon_instance) {} }
            }

            override fun onAdClicked() {
              registrar.runOnMain { onClicked(pigeon_instance) {} }
            }

            override fun onAdPaid(value: AdValue) = emitPaid(value)
          }
          ad.show(activity) { reward ->
            registrar.runOnMain {
              onEarnedReward(pigeon_instance, reward.amount.toLong(), reward.type) {}
            }
          }
        }

        pigeon_instance.appOpenAd != null -> {
          val ad = pigeon_instance.appOpenAd!!
          ad.adEventCallback = object : AppOpenAdEventCallback {
            override fun onAdShowedFullScreenContent() {
              registrar.runOnMain { onShowed(pigeon_instance) {} }
            }

            override fun onAdDismissedFullScreenContent() {
              registrar.runOnMain { onDismissed(pigeon_instance) {} }
            }

            override fun onAdFailedToShowFullScreenContent(
              fullScreenContentError: FullScreenContentError,
            ) = emitShowError(fullScreenContentError)

            override fun onAdImpression() {
              registrar.runOnMain { onImpression(pigeon_instance) {} }
            }

            override fun onAdClicked() {
              registrar.runOnMain { onClicked(pigeon_instance) {} }
            }

            override fun onAdPaid(value: AdValue) = emitPaid(value)
          }
          ad.show(activity)
        }

        else -> {
          onFailedToShow(
            pigeon_instance,
            4L,
            Constants.DECAGON_DOMAIN,
            "Full-screen ad has not been loaded or was already disposed.",
          ) {}
        }
      }
    }
  }

  override fun disposeAd(pigeon_instance: FullScreenAdHost) {
    pigeon_instance.dispose()
  }
}

private class PreloaderProxyApiImpl(
  private val registrar: GoogleAdsProxyApiRegistrar,
) : PigeonApiPreloaderProxy(registrar) {

  override fun pigeon_defaultConstructor(): PreloaderHost = PreloaderHost()

  override fun startPreloading(
    pigeon_instance: PreloaderHost,
    format: WirePreloadableFormat,
    preloadId: String,
    adUnitId: String,
    request: Map<String, Any?>,
    bufferSize: Long,
  ): Boolean {
    val adRequest = DecagonWireMappers.toAdRequest(adUnitId, request)
    val config = PreloadConfiguration(adRequest, bufferSize.toInt())
    val callback = object : PreloadCallback {
      override fun onAdPreloaded(preloadId: String, responseInfo: ResponseInfo) {
        registrar.runOnMain {
          onAdPreloaded(
            pigeon_instance,
            format,
            preloadId,
            DecagonWireMappers.toResponseInfoMap(responseInfo),
          ) {}
        }
      }

      override fun onAdFailedToPreload(preloadId: String, adError: LoadAdError) {
        registrar.runOnMain {
          val code = DecagonErrorMapper.mapLoadErrorCode(adError.code).toLong()
          val domain = adError.responseInfo?.adapterClassName ?: Constants.DECAGON_DOMAIN
          onAdFailedToPreload(
            pigeon_instance,
            format,
            preloadId,
            code,
            domain,
            adError.message,
            DecagonWireMappers.toResponseInfoMap(adError.responseInfo),
          ) {}
        }
      }

      override fun onAdsExhausted(preloadId: String) {
        registrar.runOnMain {
          onAdsExhausted(pigeon_instance, format, preloadId) {}
        }
      }
    }

    pigeon_instance.adUnitsByKey[pigeon_instance.key(format, preloadId)] = adUnitId
    return when (format) {
      WirePreloadableFormat.INTERSTITIAL ->
        InterstitialAdPreloader.start(preloadId, config, callback)
      WirePreloadableFormat.REWARDED ->
        RewardedAdPreloader.start(preloadId, config, callback)
      WirePreloadableFormat.REWARDED_INTERSTITIAL ->
        RewardedInterstitialAdPreloader.start(preloadId, config, callback)
      WirePreloadableFormat.APP_OPEN ->
        AppOpenAdPreloader.start(preloadId, config, callback)
    }
  }

  override fun pollPreloadedAd(
    pigeon_instance: PreloaderHost,
    format: WirePreloadableFormat,
    preloadId: String,
    target: FullScreenAdHost,
  ): Map<String, Any?>? {
    val adUnitId = pigeon_instance.adUnitsByKey[pigeon_instance.key(format, preloadId)].orEmpty()
    return when (format) {
      WirePreloadableFormat.INTERSTITIAL -> {
        val ad = InterstitialAdPreloader.pollAd(preloadId) ?: return null
        target.interstitialAd = ad
        mapOf(
          "adUnitId" to adUnitId,
          "responseInfo" to DecagonWireMappers.toResponseInfoMap(ad.getResponseInfo()),
        )
      }
      WirePreloadableFormat.REWARDED -> {
        val ad = RewardedAdPreloader.pollAd(preloadId) ?: return null
        target.rewardedAd = ad
        mapOf(
          "adUnitId" to adUnitId,
          "responseInfo" to DecagonWireMappers.toResponseInfoMap(ad.getResponseInfo()),
          "rewardItem" to DecagonWireMappers.toRewardItemMap(ad.getRewardItem()),
        )
      }
      WirePreloadableFormat.REWARDED_INTERSTITIAL -> {
        val ad = RewardedInterstitialAdPreloader.pollAd(preloadId) ?: return null
        target.rewardedInterstitialAd = ad
        mapOf(
          "adUnitId" to adUnitId,
          "responseInfo" to DecagonWireMappers.toResponseInfoMap(ad.getResponseInfo()),
          "rewardItem" to DecagonWireMappers.toRewardItemMap(ad.getRewardItem()),
        )
      }
      WirePreloadableFormat.APP_OPEN -> {
        val ad = AppOpenAdPreloader.pollAd(preloadId) ?: return null
        target.appOpenAd = ad
        mapOf(
          "adUnitId" to adUnitId,
          "responseInfo" to DecagonWireMappers.toResponseInfoMap(ad.getResponseInfo()),
        )
      }
    }
  }

  override fun peekPreloadedResponseInfo(
    pigeon_instance: PreloaderHost,
    format: WirePreloadableFormat,
    preloadId: String,
  ): Map<String, Any?>? {
    val info = when (format) {
      WirePreloadableFormat.INTERSTITIAL -> InterstitialAdPreloader.peekAdResponseInfo(preloadId)
      WirePreloadableFormat.REWARDED -> RewardedAdPreloader.peekAdResponseInfo(preloadId)
      WirePreloadableFormat.REWARDED_INTERSTITIAL ->
        RewardedInterstitialAdPreloader.peekAdResponseInfo(preloadId)
      WirePreloadableFormat.APP_OPEN -> AppOpenAdPreloader.peekAdResponseInfo(preloadId)
    }
    return DecagonWireMappers.toResponseInfoMap(info)
  }

  override fun isPreloadedAdAvailable(
    pigeon_instance: PreloaderHost,
    format: WirePreloadableFormat,
    preloadId: String,
  ): Boolean = when (format) {
    WirePreloadableFormat.INTERSTITIAL -> InterstitialAdPreloader.isAdAvailable(preloadId)
    WirePreloadableFormat.REWARDED -> RewardedAdPreloader.isAdAvailable(preloadId)
    WirePreloadableFormat.REWARDED_INTERSTITIAL ->
      RewardedInterstitialAdPreloader.isAdAvailable(preloadId)
    WirePreloadableFormat.APP_OPEN -> AppOpenAdPreloader.isAdAvailable(preloadId)
  }

  override fun getNumPreloadedAdsAvailable(
    pigeon_instance: PreloaderHost,
    format: WirePreloadableFormat,
    preloadId: String,
  ): Long = when (format) {
    WirePreloadableFormat.INTERSTITIAL -> InterstitialAdPreloader.getNumAdsAvailable(preloadId)
    WirePreloadableFormat.REWARDED -> RewardedAdPreloader.getNumAdsAvailable(preloadId)
    WirePreloadableFormat.REWARDED_INTERSTITIAL ->
      RewardedInterstitialAdPreloader.getNumAdsAvailable(preloadId)
    WirePreloadableFormat.APP_OPEN -> AppOpenAdPreloader.getNumAdsAvailable(preloadId)
  }.toLong()

  override fun destroyPreloader(
    pigeon_instance: PreloaderHost,
    format: WirePreloadableFormat,
    preloadId: String,
  ) {
    pigeon_instance.adUnitsByKey.remove(pigeon_instance.key(format, preloadId))
    when (format) {
      WirePreloadableFormat.INTERSTITIAL -> InterstitialAdPreloader.destroy(preloadId)
      WirePreloadableFormat.REWARDED -> RewardedAdPreloader.destroy(preloadId)
      WirePreloadableFormat.REWARDED_INTERSTITIAL ->
        RewardedInterstitialAdPreloader.destroy(preloadId)
      WirePreloadableFormat.APP_OPEN -> AppOpenAdPreloader.destroy(preloadId)
    }
  }

  override fun destroyAllPreloaders(
    pigeon_instance: PreloaderHost,
    format: WirePreloadableFormat,
  ) {
    val prefix = "${format.name}::"
    pigeon_instance.adUnitsByKey.keys.removeAll { it.startsWith(prefix) }
    when (format) {
      WirePreloadableFormat.INTERSTITIAL -> InterstitialAdPreloader.destroyAll()
      WirePreloadableFormat.REWARDED -> RewardedAdPreloader.destroyAll()
      WirePreloadableFormat.REWARDED_INTERSTITIAL -> RewardedInterstitialAdPreloader.destroyAll()
      WirePreloadableFormat.APP_OPEN -> AppOpenAdPreloader.destroyAll()
    }
  }
}
