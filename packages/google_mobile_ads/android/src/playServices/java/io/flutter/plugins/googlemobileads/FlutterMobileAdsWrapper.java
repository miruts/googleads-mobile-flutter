// Copyright 2021 Google LLC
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

import android.content.Context;
import android.content.pm.ApplicationInfo;
import android.content.pm.PackageManager;
import android.os.Bundle;
import android.util.Log;
import android.webkit.WebView;
import androidx.annotation.NonNull;
import androidx.annotation.Nullable;
import com.google.android.gms.ads.MobileAds;
import com.google.android.gms.ads.OnAdInspectorClosedListener;
import com.google.android.gms.ads.RequestConfiguration;
import com.google.android.gms.ads.initialization.OnInitializationCompleteListener;
import io.flutter.embedding.engine.FlutterEngine;
import io.flutter.plugins.webviewflutter.WebViewFlutterAndroidExternalApi;
import java.util.HashMap;
import java.util.Map;

/** A wrapper around static methods in {@link com.google.android.gms.ads.MobileAds}. */
public class FlutterMobileAdsWrapper {

  private static final String TAG = "FlutterMobileAdsWrapper";
  private static final String APPLICATION_ID_KEY = "com.google.android.gms.ads.APPLICATION_ID";
  private static final String SAMPLE_APP_ID = "ca-app-pub-3940256099942544~3347511713";

  public FlutterMobileAdsWrapper() {}

  /** Play Services does not require an init gate; always returns false. */
  public boolean isInitInProgress() {
    return false;
  }

  /** Executes immediately on Play Services. */
  public void runWhenSdkReady(@NonNull Runnable task) {
    task.run();
  }

  /** Inspects Android manifest & SDK stack configuration for startup preflight diagnostics. */
  @NonNull
  public Map<String, Object> checkConfiguration(@NonNull Context context) {
    Map<String, Object> info = new HashMap<>();
    String appId = getApplicationMetaData(context, APPLICATION_ID_KEY);
    boolean hasAppId = appId != null && !appId.trim().isEmpty();
    info.put("platform", "android");
    info.put("sdkStack", "playServices");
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

  @Nullable
  private String getApplicationMetaData(@NonNull Context context, @NonNull String key) {
    try {
      ApplicationInfo appInfo =
          context
              .getPackageManager()
              .getApplicationInfo(context.getPackageName(), PackageManager.GET_META_DATA);
      Bundle bundle = appInfo.metaData;
      if (bundle != null && bundle.containsKey(key)) {
        return bundle.getString(key);
      }
    } catch (Exception e) {
      Log.w(TAG, "Error reading manifest meta-data: " + e.getMessage());
    }
    return null;
  }

  /** Initializes the sdk. */
  public void initialize(
      @NonNull Context context, @NonNull OnInitializationCompleteListener listener) {
    new Thread(
            new Runnable() {
              @Override
              public void run() {
                MobileAds.initialize(context, listener);
              }
            })
        .start();
  }

  /** Wrapper for setAppMuted. */
  public void setAppMuted(boolean muted) {
    MobileAds.setAppMuted(muted);
  }

  /** Wrapper for setAppVolume. */
  public void setAppVolume(double volume) {
    MobileAds.setAppVolume((float) volume);
  }

  /** Wrapper for disableMediationInitialization. */
  public void disableMediationInitialization(@NonNull Context context) {
    MobileAds.disableMediationAdapterInitialization(context);
  }

  /** Wrapper for getVersionString. */
  public String getVersionString() {
    return MobileAds.getVersion().toString();
  }

  /** Wrapper for getRequestConfiguration. */
  public FlutterRequestConfiguration getRequestConfiguration() {
    RequestConfiguration rc = MobileAds.getRequestConfiguration();
    return new FlutterRequestConfiguration.Builder()
        .setMaxAdContentRating(rc.getMaxAdContentRating())
        .setTagForChildDirectedTreatment(rc.getTagForChildDirectedTreatment())
        .setTagForUnderAgeOfConsent(rc.getTagForUnderAgeOfConsent())
        .setTestDeviceIds(rc.getTestDeviceIds())
        .setAgeRestrictedTreatment(rc.getAgeRestrictedTreatment() != null ? rc.getAgeRestrictedTreatment().ordinal() : null)
        .build();
  }

  /** Wrapper for openDebugMenu. */
  public void openDebugMenu(Context context, String adUnitId) {
    MobileAds.openDebugMenu(context, adUnitId);
  }

  /** Open the ad inspector. */
  public void openAdInspector(Context context, OnAdInspectorClosedListener listener) {
    MobileAds.openAdInspector(context, listener);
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
}
