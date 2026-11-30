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

import android.content.Context;
import android.os.Handler;
import android.os.Looper;
import androidx.annotation.NonNull;
import androidx.annotation.Nullable;
import com.google.android.gms.ads.AdError;
import com.google.android.gms.ads.AdRequest;
import com.google.android.gms.ads.LoadAdError;
import com.google.android.gms.ads.ResponseInfo;
import com.google.android.gms.ads.appopen.AppOpenAd;
import com.google.android.gms.ads.appopen.AppOpenAdPreloader;
import com.google.android.gms.ads.interstitial.InterstitialAd;
import com.google.android.gms.ads.interstitial.InterstitialAdPreloader;
import com.google.android.gms.ads.preload.PreloadCallbackV2;
import com.google.android.gms.ads.preload.PreloadConfiguration;
import com.google.android.gms.ads.rewarded.RewardItem;
import com.google.android.gms.ads.rewarded.RewardedAd;
import com.google.android.gms.ads.rewarded.RewardedAdPreloader;
import com.google.android.gms.ads.rewardedinterstitial.RewardedInterstitialAd;
import com.google.android.gms.ads.rewardedinterstitial.RewardedInterstitialAdLoadCallback;
import io.flutter.plugin.common.MethodCall;
import io.flutter.plugin.common.MethodChannel;
import java.util.ArrayDeque;
import java.util.HashMap;
import java.util.Iterator;
import java.util.Map;
import java.util.Queue;

class FlutterAdPreloader {

  private final Context context;
  private final AdInstanceManager instanceManager;
  private final MethodChannel channel;
  private final Map<String, Queue<FlutterAd.FlutterResponseInfo>> peekResponseInfos =
      new HashMap<>();

  // Play Services 25.5.0 lacks a native RewardedInterstitialAdPreloader class; maintain a
  // bounded FIFO buffer that loads once on start() and replenishes only when an ad is polled
  // (never retrying automatically on failure).
  private static final class RewardedInterstitialEntry {
    final String preloadId;
    final String adUnitId;
    final AdRequest adRequest;
    final int bufferSize;
    final Queue<RewardedInterstitialAd> readyAds = new ArrayDeque<>();
    int inFlightLoads = 0;
    boolean destroyed = false;

    RewardedInterstitialEntry(
        String preloadId, String adUnitId, AdRequest adRequest, int bufferSize) {
      this.preloadId = preloadId;
      this.adUnitId = adUnitId;
      this.adRequest = adRequest;
      this.bufferSize = Math.max(1, bufferSize);
    }
  }

  private final Map<String, RewardedInterstitialEntry> rewardedInterstitialEntries =
      new HashMap<>();

  FlutterAdPreloader(
      @NonNull Context context,
      @NonNull AdInstanceManager instanceManager,
      @NonNull MethodChannel channel) {
    this.context = context;
    this.instanceManager = instanceManager;
    this.channel = channel;
  }

  private static String preloadKey(@NonNull String className, @NonNull String preloadId) {
    return className + ":" + preloadId;
  }

  private void recordPeekResponseInfo(
      String className, String preloadId, @Nullable ResponseInfo info) {
    if (info == null) {
      return;
    }
    String key = preloadKey(className, preloadId);
    Queue<FlutterAd.FlutterResponseInfo> queue = peekResponseInfos.get(key);
    if (queue == null) {
      queue = new ArrayDeque<>();
      peekResponseInfos.put(key, queue);
    }
    queue.add(new FlutterAd.FlutterResponseInfo(info));
  }

  private void consumePeekResponseInfo(String className, String preloadId) {
    Queue<FlutterAd.FlutterResponseInfo> queue =
        peekResponseInfos.get(preloadKey(className, preloadId));
    if (queue != null && !queue.isEmpty()) {
      queue.poll();
    }
  }

  private void clearPeekResponseInfosForFormat(String className) {
    String prefix = className + ":";
    Iterator<String> it = peekResponseInfos.keySet().iterator();
    while (it.hasNext()) {
      if (it.next().startsWith(prefix)) {
        it.remove();
      }
    }
  }

  private void fillRewardedInterstitialBuffer(final RewardedInterstitialEntry entry) {
    if (entry.destroyed) {
      return;
    }
    while (entry.readyAds.size() + entry.inFlightLoads < entry.bufferSize) {
      entry.inFlightLoads++;
      RewardedInterstitialAd.load(
          context,
          entry.adUnitId,
          entry.adRequest,
          new RewardedInterstitialAdLoadCallback() {
            @Override
            public void onAdLoaded(@NonNull RewardedInterstitialAd ad) {
              entry.inFlightLoads = Math.max(0, entry.inFlightLoads - 1);
              if (entry.destroyed) {
                return;
              }
              entry.readyAds.add(ad);
              recordPeekResponseInfo(
                  "RewardedInterstitialAd", entry.preloadId, ad.getResponseInfo());
              Map<Object, Object> arguments = new HashMap<>();
              arguments.put("preloadId", entry.preloadId);
              arguments.put("className", "RewardedInterstitialAd");
              arguments.put("eventName", "onAdPreloaded");
              arguments.put(
                  "responseInfo",
                  ad.getResponseInfo() == null
                      ? null
                      : new FlutterAd.FlutterResponseInfo(ad.getResponseInfo()));
              invokeOnPreloadEvent(arguments);
            }

            @Override
            public void onAdFailedToLoad(@NonNull LoadAdError loadAdError) {
              entry.inFlightLoads = Math.max(0, entry.inFlightLoads - 1);
              if (entry.destroyed) {
                return;
              }
              Map<Object, Object> arguments = new HashMap<>();
              arguments.put("preloadId", entry.preloadId);
              arguments.put("className", "RewardedInterstitialAd");
              arguments.put("eventName", "onAdFailedToPreload");
              arguments.put("error", new FlutterAd.FlutterLoadAdError(loadAdError));
              invokeOnPreloadEvent(arguments);
            }
          });
    }
  }

  void onMethodCall(@NonNull MethodCall call, @NonNull MethodChannel.Result result) {
    switch (call.method) {
      case "MobileAds#startPreloading": {
        String preloadId = call.argument("preloadId");
        String adUnitId = call.argument("adUnitId");
        Integer bufferSize = call.argument("bufferSize");
        String className = call.argument("className");
        FlutterAdRequest request = call.argument("request");

        if (className == null) {
          result.error("PreloadError", "Missing className argument.", null);
          break;
        }

        if (className.equals("RewardedInterstitialAd")) {
          if (preloadId == null || adUnitId == null) {
            result.error("PreloadError", "Missing required arguments.", null);
            break;
          }
          AdRequest adRequest;
          if (request instanceof FlutterAdManagerAdRequest) {
            adRequest = ((FlutterAdManagerAdRequest) request).asAdManagerAdRequest(adUnitId);
          } else if (request != null) {
            adRequest = request.asAdRequest(adUnitId);
          } else {
            adRequest =
                new FlutterAdRequest.Builder()
                    .setRequestAgent(new FlutterRequestAgentProvider(context).getRequestAgent())
                    .build()
                    .asAdRequest(adUnitId);
          }
          RewardedInterstitialEntry existing = rewardedInterstitialEntries.remove(preloadId);
          if (existing != null) {
            existing.destroyed = true;
            existing.readyAds.clear();
          }
          peekResponseInfos.remove(preloadKey(className, preloadId));
          RewardedInterstitialEntry entry =
              new RewardedInterstitialEntry(
                  preloadId, adUnitId, adRequest, bufferSize != null ? bufferSize : 2);
          rewardedInterstitialEntries.put(preloadId, entry);
          fillRewardedInterstitialBuffer(entry);
          result.success(null);
          break;
        }

        PreloadConfiguration.Builder builder = new PreloadConfiguration.Builder(adUnitId);
        if (bufferSize != null) {
          builder.setBufferSize(bufferSize);
        }
        if (request != null) {
          AdRequest adRequest;
          if (request instanceof FlutterAdManagerAdRequest) {
            adRequest = ((FlutterAdManagerAdRequest) request).asAdManagerAdRequest(adUnitId);
          } else {
            adRequest = request.asAdRequest(adUnitId);
          }
          builder.setAdRequest(adRequest);
        }
        PreloadConfiguration config = builder.build();

        final String formatClassName = className;
        PreloadCallbackV2 callback =
            new PreloadCallbackV2() {
              @Override
              public void onAdPreloaded(@NonNull String id, @NonNull ResponseInfo responseInfo) {
                recordPeekResponseInfo(formatClassName, id, responseInfo);
                Map<Object, Object> arguments = new HashMap<>();
                arguments.put("preloadId", id);
                arguments.put("className", formatClassName);
                arguments.put("eventName", "onAdPreloaded");
                arguments.put("responseInfo", new FlutterAd.FlutterResponseInfo(responseInfo));
                invokeOnPreloadEvent(arguments);
              }

              @Override
              public void onAdsExhausted(@NonNull String id) {
                peekResponseInfos.remove(preloadKey(formatClassName, id));
                Map<Object, Object> arguments = new HashMap<>();
                arguments.put("preloadId", id);
                arguments.put("className", formatClassName);
                arguments.put("eventName", "onAdsExhausted");
                invokeOnPreloadEvent(arguments);
              }

              @Override
              public void onAdFailedToPreload(@NonNull String id, @NonNull AdError adError) {
                Map<Object, Object> arguments = new HashMap<>();
                arguments.put("preloadId", id);
                arguments.put("className", formatClassName);
                arguments.put("eventName", "onAdFailedToPreload");
                arguments.put("error", new FlutterAd.FlutterAdError(adError));
                invokeOnPreloadEvent(arguments);
              }
            };

        if (className.equals("InterstitialAd")) {
          InterstitialAdPreloader.start(preloadId, config, callback);
        } else if (className.equals("RewardedAd")) {
          RewardedAdPreloader.start(preloadId, config, callback);
        } else if (className.equals("AppOpenAd")) {
          AppOpenAdPreloader.start(preloadId, config, callback);
        } else {
          result.error("PreloadError", "Unsupported className: " + className, null);
          break;
        }
        result.success(null);
        break;
      }
      case "MobileAds#destroyPreloader": {
        String preloadId = call.argument("preloadId");
        String className = call.argument("className");

        if (className == null) {
          result.error("PreloadError", "Missing className argument.", null);
          break;
        }

        if (className.equals("InterstitialAd")) {
          InterstitialAdPreloader.destroy(preloadId);
        } else if (className.equals("RewardedAd")) {
          RewardedAdPreloader.destroy(preloadId);
        } else if (className.equals("RewardedInterstitialAd")) {
          RewardedInterstitialEntry entry = rewardedInterstitialEntries.remove(preloadId);
          if (entry != null) {
            entry.destroyed = true;
            entry.readyAds.clear();
          }
        } else if (className.equals("AppOpenAd")) {
          AppOpenAdPreloader.destroy(preloadId);
        } else {
          result.error("PreloadError", "Unsupported className: " + className, null);
          break;
        }
        if (preloadId != null) {
          peekResponseInfos.remove(preloadKey(className, preloadId));
        }
        result.success(null);
        break;
      }
      case "MobileAds#destroyAllPreloaders": {
        String className = call.argument("className");

        if (className == null) {
          result.error("PreloadError", "Missing className argument.", null);
          break;
        }

        if (className.equals("InterstitialAd")) {
          InterstitialAdPreloader.destroyAll();
        } else if (className.equals("RewardedAd")) {
          RewardedAdPreloader.destroyAll();
        } else if (className.equals("RewardedInterstitialAd")) {
          for (RewardedInterstitialEntry entry : rewardedInterstitialEntries.values()) {
            entry.destroyed = true;
            entry.readyAds.clear();
          }
          rewardedInterstitialEntries.clear();
        } else if (className.equals("AppOpenAd")) {
          AppOpenAdPreloader.destroyAll();
        } else {
          result.error("PreloadError", "Unsupported className: " + className, null);
          break;
        }
        clearPeekResponseInfosForFormat(className);
        result.success(null);
        break;
      }
      case "MobileAds#isPreloadedAdAvailable": {
        String preloadId = call.argument("preloadId");
        String className = call.argument("className");

        if (className == null) {
          result.error("PreloadError", "Missing className argument.", null);
          break;
        }

        boolean available;
        if (className.equals("InterstitialAd")) {
          available = InterstitialAdPreloader.isAdAvailable(preloadId);
        } else if (className.equals("RewardedAd")) {
          available = RewardedAdPreloader.isAdAvailable(preloadId);
        } else if (className.equals("RewardedInterstitialAd")) {
          RewardedInterstitialEntry entry = rewardedInterstitialEntries.get(preloadId);
          available = entry != null && !entry.readyAds.isEmpty();
        } else if (className.equals("AppOpenAd")) {
          available = AppOpenAdPreloader.isAdAvailable(preloadId);
        } else {
          result.error("PreloadError", "Unsupported className: " + className, null);
          break;
        }
        result.success(available);
        break;
      }
      case "MobileAds#getNumAdsAvailable": {
        String preloadId = call.argument("preloadId");
        String className = call.argument("className");

        if (className == null || preloadId == null) {
          result.error("PreloadError", "Missing required argument.", null);
          break;
        }

        int count;
        if (className.equals("InterstitialAd")) {
          count = InterstitialAdPreloader.getNumAdsAvailable(preloadId);
        } else if (className.equals("RewardedAd")) {
          count = RewardedAdPreloader.getNumAdsAvailable(preloadId);
        } else if (className.equals("RewardedInterstitialAd")) {
          RewardedInterstitialEntry entry = rewardedInterstitialEntries.get(preloadId);
          count = entry != null ? entry.readyAds.size() : 0;
        } else if (className.equals("AppOpenAd")) {
          count = AppOpenAdPreloader.getNumAdsAvailable(preloadId);
        } else {
          result.error("PreloadError", "Unsupported className: " + className, null);
          break;
        }
        result.success(count);
        break;
      }
      case "MobileAds#peekAdResponseInfo": {
        String preloadId = call.argument("preloadId");
        String className = call.argument("className");

        if (className == null || preloadId == null) {
          result.error("PreloadError", "Missing required argument.", null);
          break;
        }

        if (className.equals("RewardedInterstitialAd")) {
          RewardedInterstitialEntry entry = rewardedInterstitialEntries.get(preloadId);
          RewardedInterstitialAd nextAd = entry == null ? null : entry.readyAds.peek();
          ResponseInfo info = nextAd == null ? null : nextAd.getResponseInfo();
          result.success(info == null ? null : new FlutterAd.FlutterResponseInfo(info));
          break;
        }
        Queue<FlutterAd.FlutterResponseInfo> queue =
            peekResponseInfos.get(preloadKey(className, preloadId));
        result.success(queue != null ? queue.peek() : null);
        break;
      }
      case "MobileAds#getPreloadConfiguration": {
        String preloadId = call.argument("preloadId");
        String className = call.argument("className");

        if (className == null || preloadId == null) {
          result.error("PreloadError", "Missing required argument.", null);
          break;
        }

        if (className.equals("RewardedInterstitialAd")) {
          RewardedInterstitialEntry entry = rewardedInterstitialEntries.get(preloadId);
          if (entry == null) {
            result.success(null);
          } else {
            Map<String, Object> map = new HashMap<>();
            map.put("adUnitId", entry.adUnitId);
            map.put("bufferSize", entry.bufferSize);
            result.success(map);
          }
          break;
        }

        PreloadConfiguration config;
        if (className.equals("InterstitialAd")) {
          config = InterstitialAdPreloader.getConfiguration(preloadId);
        } else if (className.equals("RewardedAd")) {
          config = RewardedAdPreloader.getConfiguration(preloadId);
        } else if (className.equals("AppOpenAd")) {
          config = AppOpenAdPreloader.getConfiguration(preloadId);
        } else {
          result.error("PreloadError", "Unsupported className: " + className, null);
          break;
        }
        result.success(serializeConfig(config));
        break;
      }
      case "MobileAds#getPreloadConfigurations": {
        String className = call.argument("className");

        if (className == null) {
          result.error("PreloadError", "Missing required argument.", null);
          break;
        }

        if (className.equals("RewardedInterstitialAd")) {
          Map<String, Map<String, Object>> response = new HashMap<>();
          for (Map.Entry<String, RewardedInterstitialEntry> entry :
              rewardedInterstitialEntries.entrySet()) {
            Map<String, Object> map = new HashMap<>();
            map.put("adUnitId", entry.getValue().adUnitId);
            map.put("bufferSize", entry.getValue().bufferSize);
            response.put(entry.getKey(), map);
          }
          result.success(response);
          break;
        }

        Map<String, PreloadConfiguration> configs;
        if (className.equals("InterstitialAd")) {
          configs = InterstitialAdPreloader.getConfigurations();
        } else if (className.equals("RewardedAd")) {
          configs = RewardedAdPreloader.getConfigurations();
        } else if (className.equals("AppOpenAd")) {
          configs = AppOpenAdPreloader.getConfigurations();
        } else {
          result.error("PreloadError", "Unsupported className: " + className, null);
          break;
        }

        Map<String, Map<String, Object>> response = new HashMap<>();
        if (configs != null) {
          for (Map.Entry<String, PreloadConfiguration> entry : configs.entrySet()) {
            response.put(entry.getKey(), serializeConfig(entry.getValue()));
          }
        }
        result.success(response);
        break;
      }
      case "MobileAds#pollAd": {
        String preloadId = call.argument("preloadId");
        String className = call.argument("className");
        Integer adId = call.argument("adId");

        if (preloadId == null || className == null || adId == null) {
          result.error("PreloadError", "Missing arguments.", null);
          break;
        }

        Map<String, Object> response = null;
        if (className.equals("InterstitialAd")) {
          InterstitialAd preloadedAd = InterstitialAdPreloader.pollAd(preloadId);
          if (preloadedAd != null) {
            consumePeekResponseInfo(className, preloadId);
            String adUnitId = preloadedAd.getAdUnitId();
            FlutterInterstitialAd adWrapper =
                new FlutterInterstitialAd(
                    adId,
                    instanceManager,
                    adUnitId != null ? adUnitId : "",
                    new FlutterAdRequest.Builder().build(),
                    new FlutterAdLoader(context));
            adWrapper.onAdLoaded(preloadedAd);
            instanceManager.trackAd(adWrapper, adId);
            response = new HashMap<>();
            response.put("adUnitId", adUnitId != null ? adUnitId : "");
            ResponseInfo responseInfo = preloadedAd.getResponseInfo();
            if (responseInfo != null) {
              response.put("responseInfo", new FlutterAd.FlutterResponseInfo(responseInfo));
            }
          }
        } else if (className.equals("RewardedAd")) {
          RewardedAd preloadedAd = RewardedAdPreloader.pollAd(preloadId);
          if (preloadedAd != null) {
            consumePeekResponseInfo(className, preloadId);
            String adUnitId = preloadedAd.getAdUnitId();
            FlutterRewardedAd adWrapper =
                new FlutterRewardedAd(
                    adId,
                    instanceManager,
                    adUnitId != null ? adUnitId : "",
                    new FlutterAdRequest.Builder().build(),
                    new FlutterAdLoader(context));
            adWrapper.onAdLoaded(preloadedAd);
            instanceManager.trackAd(adWrapper, adId);
            response = new HashMap<>();
            response.put("adUnitId", adUnitId != null ? adUnitId : "");
            ResponseInfo responseInfo = preloadedAd.getResponseInfo();
            if (responseInfo != null) {
              response.put("responseInfo", new FlutterAd.FlutterResponseInfo(responseInfo));
            }
            RewardItem rewardItem = preloadedAd.getRewardItem();
            if (rewardItem != null) {
              response.put(
                  "rewardItem",
                  new FlutterRewardedAd.FlutterRewardItem(
                      rewardItem.getAmount(), rewardItem.getType()));
            }
          }
        } else if (className.equals("RewardedInterstitialAd")) {
          RewardedInterstitialEntry entry = rewardedInterstitialEntries.get(preloadId);
          RewardedInterstitialAd preloadedAd = entry == null ? null : entry.readyAds.poll();
          if (preloadedAd != null) {
            consumePeekResponseInfo(className, preloadId);
            String adUnitId = preloadedAd.getAdUnitId();
            FlutterRewardedInterstitialAd adWrapper =
                new FlutterRewardedInterstitialAd(
                    adId,
                    instanceManager,
                    adUnitId != null ? adUnitId : "",
                    new FlutterAdRequest.Builder().build(),
                    new FlutterAdLoader(context));
            adWrapper.onAdLoaded(preloadedAd);
            instanceManager.trackAd(adWrapper, adId);
            response = new HashMap<>();
            response.put("adUnitId", adUnitId != null ? adUnitId : "");
            ResponseInfo responseInfo = preloadedAd.getResponseInfo();
            if (responseInfo != null) {
              response.put("responseInfo", new FlutterAd.FlutterResponseInfo(responseInfo));
            }
            RewardItem rewardItem = preloadedAd.getRewardItem();
            if (rewardItem != null) {
              response.put(
                  "rewardItem",
                  new FlutterRewardedAd.FlutterRewardItem(
                      rewardItem.getAmount(), rewardItem.getType()));
            }
            if (entry.readyAds.isEmpty()) {
              Map<Object, Object> exhaustedArgs = new HashMap<>();
              exhaustedArgs.put("preloadId", preloadId);
              exhaustedArgs.put("className", "RewardedInterstitialAd");
              exhaustedArgs.put("eventName", "onAdsExhausted");
              invokeOnPreloadEvent(exhaustedArgs);
            }
            // Replenish buffer after consumption (never on load failure).
            fillRewardedInterstitialBuffer(entry);
          }
        } else if (className.equals("AppOpenAd")) {
          AppOpenAd preloadedAd = AppOpenAdPreloader.pollAd(preloadId);
          if (preloadedAd != null) {
            consumePeekResponseInfo(className, preloadId);
            String adUnitId = preloadedAd.getAdUnitId();
            FlutterAppOpenAd adWrapper =
                new FlutterAppOpenAd(
                    adId,
                    instanceManager,
                    adUnitId != null ? adUnitId : "",
                    new FlutterAdRequest.Builder().build(),
                    null,
                    new FlutterAdLoader(context));
            adWrapper.onAdLoaded(preloadedAd);
            instanceManager.trackAd(adWrapper, adId);
            response = new HashMap<>();
            response.put("adUnitId", adUnitId != null ? adUnitId : "");
            ResponseInfo responseInfo = preloadedAd.getResponseInfo();
            if (responseInfo != null) {
              response.put("responseInfo", new FlutterAd.FlutterResponseInfo(responseInfo));
            }
          }
        }
        result.success(response);
        break;
      }
      default:
        result.notImplemented();
    }
  }

  private void invokeOnPreloadEvent(final Map<Object, Object> arguments) {
    new Handler(Looper.getMainLooper())
        .post(() -> channel.invokeMethod("onPreloadEvent", arguments));
  }

  private Map<String, Object> serializeConfig(PreloadConfiguration config) {
    if (config == null) {
      return null;
    }
    Map<String, Object> map = new HashMap<>();
    map.put("adUnitId", config.getAdUnitId());
    map.put("bufferSize", config.getBufferSize());
    return map;
  }
}
