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
import android.view.View
import androidx.lifecycle.DefaultLifecycleObserver
import androidx.lifecycle.LifecycleOwner
import androidx.lifecycle.ProcessLifecycleOwner
import io.flutter.embedding.engine.FlutterEngine
import io.flutter.embedding.engine.plugins.FlutterPlugin
import io.flutter.embedding.engine.plugins.activity.ActivityAware
import io.flutter.embedding.engine.plugins.activity.ActivityPluginBinding
import io.flutter.plugin.common.StandardMessageCodec
import io.flutter.plugin.platform.PlatformView
import io.flutter.plugin.platform.PlatformViewFactory
import java.util.concurrent.ConcurrentHashMap
import kotlinx.coroutines.CoroutineScope
import kotlinx.coroutines.Dispatchers
import kotlinx.coroutines.launch

/**
 * Post-Play-Services v10 Android plugin targeting Decagon (`ads-mobile-sdk`)
 * and UMP 4.0.0 exclusively over Pigeon `@ProxyApi`.
 */
class GoogleMobileAdsAndroidPlugin : FlutterPlugin, ActivityAware, DefaultLifecycleObserver {

  private var pluginBinding: FlutterPlugin.FlutterPluginBinding? = null
  private var activity: Activity? = null
  private var coreFlutterApi: GoogleAdsCoreFlutterApi? = null
  private var proxyRegistrar: GoogleAdsProxyApiRegistrar? = null
  private val sdkReadyGate = SdkReadyGate()

  companion object {
    private val nativeAdFactories = ConcurrentHashMap<String, NativeAdFactory>()

    /** Registers a custom native ad factory for `NativeTemplateAd.custom(factoryId:)`. */
    @JvmStatic
    fun registerNativeAdFactory(factoryId: String, factory: NativeAdFactory): Boolean {
      return nativeAdFactories.putIfAbsent(factoryId, factory) == null
    }

    /** Unregisters a previously registered custom native ad factory. */
    @JvmStatic
    fun unregisterNativeAdFactory(factoryId: String): NativeAdFactory? {
      return nativeAdFactories.remove(factoryId)
    }
  }

  override fun onAttachedToEngine(binding: FlutterPlugin.FlutterPluginBinding) {
    pluginBinding = binding
    coreFlutterApi = GoogleAdsCoreFlutterApi(binding.binaryMessenger)

    val coreApi = GoogleAdsCoreHostApiImpl(
      applicationContext = binding.applicationContext,
      sdkReadyGate = sdkReadyGate,
      activityProvider = { activity },
      flutterEngineProvider = { pluginBinding?.flutterEngine },
    )
    GoogleAdsCoreHostApi.setUp(binding.binaryMessenger, coreApi)

    val registrar = GoogleAdsProxyApiRegistrar(
      binaryMessenger = binding.binaryMessenger,
      applicationContext = binding.applicationContext,
      sdkReadyGate = sdkReadyGate,
      activityProvider = { activity },
      nativeAdFactoryProvider = { factoryId -> nativeAdFactories[factoryId] },
    )
    registrar.setUp()
    proxyRegistrar = registrar

    binding.platformViewRegistry.registerViewFactory(
      Constants.PLATFORM_VIEW_TYPE,
      AdProxyPlatformViewFactory(registrar.instanceManager),
    )

    ProcessLifecycleOwner.get().lifecycle.addObserver(this)
  }

  override fun onDetachedFromEngine(binding: FlutterPlugin.FlutterPluginBinding) {
    ProcessLifecycleOwner.get().lifecycle.removeObserver(this)
    GoogleAdsCoreHostApi.setUp(binding.binaryMessenger, null)
    proxyRegistrar?.let {
      it.tearDown()
      it.instanceManager.stopFinalizationListener()
    }
    proxyRegistrar = null
    coreFlutterApi = null
    pluginBinding = null
  }

  override fun onAttachedToActivity(binding: ActivityPluginBinding) {
    activity = binding.activity
  }

  override fun onDetachedFromActivityForConfigChanges() {
    activity = null
  }

  override fun onReattachedToActivityForConfigChanges(binding: ActivityPluginBinding) {
    activity = binding.activity
  }

  override fun onDetachedFromActivity() {
    activity = null
  }

  override fun onStart(owner: LifecycleOwner) {
    CoroutineScope(Dispatchers.Main).launch {
      try {
        coreFlutterApi?.onAppStateChanged(WireAppState.FOREGROUND)
      } catch (_: Throwable) {}
    }
  }

  override fun onStop(owner: LifecycleOwner) {
    CoroutineScope(Dispatchers.Main).launch {
      try {
        coreFlutterApi?.onAppStateChanged(WireAppState.BACKGROUND)
      } catch (_: Throwable) {}
    }
  }

  private class AdProxyPlatformViewFactory(
    private val instanceManager: GoogleAdsApiPigeonInstanceManager,
  ) : PlatformViewFactory(StandardMessageCodec.INSTANCE) {
    override fun create(context: Context, viewId: Int, args: Any?): PlatformView {
      val identifier = (args as? Number)?.toLong()
        ?: throw IllegalStateException("Expected numeric Pigeon instance identifier for AdView.")
      val host = instanceManager.getInstance<Any>(identifier)
      if (host is AdPlatformViewProvider) {
        host.asPlatformView()?.let { return it }
      }
      return object : PlatformView {
        override fun getView(): View = View(context)
        override fun dispose() {}
      }
    }
  }
}
