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

package io.flutter.plugins.googlemobileads;

import android.app.Activity;
import android.content.Context;
import android.content.pm.ApplicationInfo;
import android.content.pm.PackageManager;
import android.os.Bundle;
import android.os.Handler;
import android.os.Looper;
import android.util.Log;
import android.webkit.WebView;
import androidx.annotation.NonNull;
import androidx.annotation.Nullable;
import androidx.annotation.VisibleForTesting;
import com.google.android.libraries.ads.mobile.sdk.MobileAds;
import com.google.android.libraries.ads.mobile.sdk.common.OnAdInspectorClosedListener;
import com.google.android.libraries.ads.mobile.sdk.common.RequestConfiguration;
import com.google.android.libraries.ads.mobile.sdk.initialization.AdapterStatus;
import com.google.android.libraries.ads.mobile.sdk.initialization.InitializationConfig;
import com.google.android.libraries.ads.mobile.sdk.initialization.InitializationStatus;
import com.google.android.libraries.ads.mobile.sdk.initialization.OnAdapterInitializationCompleteListener;
import io.flutter.embedding.engine.FlutterEngine;
import io.flutter.plugins.webviewflutter.WebViewFlutterAndroidExternalApi;
import java.lang.reflect.Method;
import java.util.ArrayDeque;
import java.util.Collections;
import java.util.HashMap;
import java.util.Map;
import java.util.Queue;

/** A wrapper around static methods in {@link MobileAds}. */
public class FlutterMobileAdsWrapper {

  private static final String TAG = "FlutterMobileAdsWrapper";
  private static final String APPLICATION_ID_KEY = "com.google.android.gms.ads.APPLICATION_ID";
  private static final String SAMPLE_APP_ID = "ca-app-pub-3940256099942544~3347511713";
  private static boolean disableMediationAdapterInitialization = false;

  private final Handler mainHandler = new Handler(Looper.getMainLooper());
  private final Object gateLock = new Object();
  private final Queue<Runnable> pendingTasks = new ArrayDeque<>();
  private volatile boolean initInProgress = false;

  public FlutterMobileAdsWrapper() {}

  /** Returns true while Decagon SDK core initialization is still in flight. */
  public boolean isInitInProgress() {
    return initInProgress;
  }

  /** Queues a task until Decagon SDK initialization finishes, or runs immediately if ready. */
  public void runWhenSdkReady(@NonNull Runnable task) {
    synchronized (gateLock) {
      if (initInProgress) {
        pendingTasks.add(task);
        return;
      }
    }
    task.run();
  }

  private void markSdkReady() {
    final Queue<Runnable> toDrain;
    synchronized (gateLock) {
      initInProgress = false;
      if (pendingTasks.isEmpty()) {
        return;
      }
      toDrain = new ArrayDeque<>(pendingTasks);
      pendingTasks.clear();
    }
    mainHandler.post(
        () -> {
          while (!toDrain.isEmpty()) {
            Runnable task = toDrain.poll();
            if (task != null) {
              task.run();
            }
          }
        });
  }

  /** Initializes the sdk. */
  public void initialize(
      @NonNull Context context, @NonNull OnAdapterInitializationCompleteListener listener) {
    final String appId = getApplicationMetaData(context, APPLICATION_ID_KEY);

    if (appId == null || appId.trim().isEmpty()) {
      final String message =
          "Missing com.google.android.gms.ads.APPLICATION_ID meta-data in AndroidManifest.xml.";
      Log.e(TAG, message);
      markSdkReady();
      if (listener instanceof FlutterInitializationListener) {
        ((FlutterInitializationListener) listener).onInitializationError("APP_ID_MISSING", message);
      } else {
        listener.onAdapterInitializationComplete(
            new InitializationStatus() {
              @NonNull
              @Override
              public Map<String, AdapterStatus> getAdapterStatusMap() {
                return Collections.emptyMap();
              }

              @Override
              public int getTotalLatency() {
                return 0;
              }
            });
      }
      return;
    }

    InitializationConfig.Builder configBuilder = new InitializationConfig.Builder(appId);
    if (disableMediationAdapterInitialization) {
      configBuilder.disableMediationAdapterInitialization();
    }
    configBuilder.setRequestConfiguration(
        FlutterRequestConfiguration.getCurrentRequestConfiguration());
    FlutterRequestConfiguration.clearPendingRequestConfiguration();
    setPlugin(configBuilder);
    InitializationConfig config = configBuilder.build();
    synchronized (gateLock) {
      initInProgress = true;
    }
    new Thread(
            () -> {
              try {
                MobileAds.initialize(context, config, listener);
              } finally {
                markSdkReady();
              }
            })
        .start();
  }

  /** Inspects Android manifest & SDK stack configuration for startup preflight diagnostics. */
  @NonNull
  public Map<String, Object> checkConfiguration(@NonNull Context context) {
    Map<String, Object> info = new HashMap<>();
    String appId = getApplicationMetaData(context, APPLICATION_ID_KEY);
    boolean hasAppId = appId != null && !appId.trim().isEmpty();
    info.put("platform", "android");
    info.put("sdkStack", "adsNextGenSdk");
    info.put("hasApplicationId", hasAppId);
    info.put("applicationId", hasAppId ? appId : null);
    info.put("isTestApplicationId", SAMPLE_APP_ID.equals(appId));
    try {
      info.put("sdkVersion", getVersionString());
    } catch (Throwable t) {
      info.put("sdkVersion", "unknown");
    }
    return info;
  }

  @VisibleForTesting
  static void setPlugin(@NonNull InitializationConfig.Builder configBuilder) {
    try {
      Method setPluginMethod =
          InitializationConfig.Builder.class.getDeclaredMethod("setPlugin", String.class);
      setPluginMethod.setAccessible(true);
      setPluginMethod.invoke(configBuilder, Constants.REQUEST_AGENT_PREFIX_VERSIONED);
    } catch (Exception e) {
      Log.w(TAG, "Failed to set plugin on InitializationConfig.Builder.", e);
    }
  }

  /** Wrapper for setAppMuted. */
  public void setAppMuted(boolean muted) {
    MobileAds.setUserMutedApp(muted);
  }

  /** Wrapper for setAppVolume. */
  public void setAppVolume(double volume) {
    MobileAds.setUserControlledAppVolume((float) volume);
  }

  /** Wrapper for disableMediationInitialization. */
  public void disableMediationInitialization(@NonNull Context context) {
    disableMediationAdapterInitialization = true;
  }

  /** Wrapper for getVersionString. */
  public String getVersionString() {
    return MobileAds.getVersion().toString();
  }

  /** Wrapper for getRequestConfiguration. */
  public FlutterRequestConfiguration getRequestConfiguration() {
    RequestConfiguration rc = FlutterRequestConfiguration.getCurrentRequestConfiguration();
    return new FlutterRequestConfiguration.Builder()
        .setMaxAdContentRating(
            rc.getMaxAdContentRating() != null ? rc.getMaxAdContentRating().getValue() : null)
        .setTagForChildDirectedTreatment(
            rc.getTagForChildDirectedTreatment() != null
                ? rc.getTagForChildDirectedTreatment().getValue()
                : null)
        .setTagForUnderAgeOfConsent(
            rc.getTagForUnderAgeOfConsent() != null
                ? rc.getTagForUnderAgeOfConsent().getValue()
                : null)
        .setTestDeviceIds(rc.getTestDeviceIds())
        .setAgeRestrictedTreatment(
            rc.getAgeRestrictedTreatment() != null
                ? rc.getAgeRestrictedTreatment().ordinal()
                : null)
        .build();
  }

  /** Wrapper for openDebugMenu. */
  public void openDebugMenu(Context context, String adUnitId) {
    if (!(context instanceof Activity)) {
      Log.w(TAG, "Cannot openDebugMenu before GMA SDK is attached to a Flutter Activity");
      return;
    }
    Activity activity = (Activity) context;
    MobileAds.openDebugMenu(activity, adUnitId);
  }

  /** Open the ad inspector. */
  public void openAdInspector(Context context, OnAdInspectorClosedListener listener) {
    MobileAds.openAdInspector(listener);
  }

  /** Register the webView for monetization. */
  public void registerWebView(int webViewId, FlutterEngine flutterEngine) {
    WebView webView = WebViewFlutterAndroidExternalApi.getWebView(flutterEngine, webViewId);
    if (webView == null) {
      Log.w(TAG, "MobileAds.registerWebView unable to find webView with id: " + webViewId);
    } else {
      MobileAds.registerWebView(webView);
    }
  }

  @Nullable
  private String getApplicationMetaData(Context context, String key) {
    try {
      ApplicationInfo appInfo =
          context
              .getPackageManager()
              .getApplicationInfo(context.getPackageName(), PackageManager.GET_META_DATA);
      Bundle bundle = appInfo.metaData;
      if (bundle != null && bundle.containsKey(key)) {
        return bundle.getString(key);
      } else {
        Log.e(TAG, "Application ID not found in manifest!");
      }
    } catch (Exception e) {
      Log.e(TAG, "Error reading application ID from manifest: " + e.getMessage());
    }
    return null;
  }
}
