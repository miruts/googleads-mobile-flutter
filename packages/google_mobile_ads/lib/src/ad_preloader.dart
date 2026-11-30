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

part of 'ad_containers.dart';

/// Callback interface for ad preloading events.
class PreloadCallback {
  /// Callback when an ad has been successfully preloaded.
  final void Function(String preloadId, ResponseInfo responseInfo)?
  onAdPreloaded;

  /// Callback when preloaded ads have been exhausted.
  final void Function(String preloadId)? onAdsExhausted;

  /// Callback when preloading an ad has failed.
  final void Function(String preloadId, AdError error)? onAdFailedToPreload;

  /// Creates a [PreloadCallback].
  const PreloadCallback({
    this.onAdPreloaded,
    this.onAdsExhausted,
    this.onAdFailedToPreload,
  });
}

/// Configuration class for ad preloading.
class PreloadConfiguration {
  /// The ad unit ID to preload ads for.
  final String adUnitId;

  /// Targeting information used to fetch an [Ad].
  final AdRequest request;

  /// The buffer size for the preloader.
  final int bufferSize;

  /// Creates a [PreloadConfiguration].
  const PreloadConfiguration({
    required this.adUnitId,
    this.request = const AdRequest(),
    this.bufferSize = 2,
  });
}

/// An internal class managing the preloading of fullscreen ads.
abstract class _AdPreloader {
  static final Map<(String, String), PreloadConfiguration> _configurations =
      <(String, String), PreloadConfiguration>{};

  static String _getClassName<T extends PreloadableAd>() {
    if (T == InterstitialAd) {
      return 'InterstitialAd';
    } else if (T == RewardedAd) {
      return 'RewardedAd';
    } else if (T == RewardedInterstitialAd) {
      return 'RewardedInterstitialAd';
    } else if (T == AppOpenAd) {
      return 'AppOpenAd';
    }
    throw ArgumentError('Unsupported PreloadableAd type: $T');
  }

  static AdFormat _getAdFormat<T extends PreloadableAd>() {
    if (T == InterstitialAd) {
      return AdFormat.interstitial;
    } else if (T == RewardedAd) {
      return AdFormat.rewarded;
    } else if (T == RewardedInterstitialAd) {
      return AdFormat.rewardedInterstitial;
    } else if (T == AppOpenAd) {
      return AdFormat.appOpen;
    }
    throw ArgumentError('Unsupported PreloadableAd type: $T');
  }

  static PreloadableAd? _createAd<T extends PreloadableAd>(
    PreloadConfiguration config,
  ) {
    if (T == InterstitialAd) {
      return InterstitialAd._(
        adUnitId: config.adUnitId,
        request: config.request,
        adLoadCallback: InterstitialAdLoadCallback(
          onAdLoaded: (_) {},
          onAdFailedToLoad: (_) {},
        ),
      );
    } else if (T == RewardedAd) {
      return RewardedAd._(
        adUnitId: config.adUnitId,
        request: config.request,
        rewardedAdLoadCallback: RewardedAdLoadCallback(
          onAdLoaded: (_) {},
          onAdFailedToLoad: (_) {},
        ),
      );
    } else if (T == RewardedInterstitialAd) {
      return RewardedInterstitialAd._(
        adUnitId: config.adUnitId,
        request: config.request,
        rewardedInterstitialAdLoadCallback: RewardedInterstitialAdLoadCallback(
          onAdLoaded: (_) {},
          onAdFailedToLoad: (_) {},
        ),
      );
    } else if (T == AppOpenAd) {
      return AppOpenAd._(
        adUnitId: config.adUnitId,
        request: config.request,
        adLoadCallback: AppOpenAdLoadCallback(
          onAdLoaded: (_) {},
          onAdFailedToLoad: (_) {},
        ),
      );
    }
    return null;
  }

  /// Starts preloading ads for the given [preloadId] and [preloadConfiguration].
  static Future<void> start<T extends PreloadableAd>({
    required String preloadId,
    required PreloadConfiguration preloadConfiguration,
    required PreloadCallback callback,
  }) async {
    final String className = _getClassName<T>();
    final AdFormat format = _getAdFormat<T>();
    _configurations[(className, preloadId)] = preloadConfiguration;
    instanceManager.registerPreloadCallback(
      preloadId,
      callback,
      className: className,
    );
    AdDiagnostics.instance.updatePreloadBuffer(
      PreloaderBufferSnapshot(
        preloadId: preloadId,
        adUnitId: preloadConfiguration.adUnitId,
        format: format,
        bufferSize: preloadConfiguration.bufferSize,
        availableCount: 0,
      ),
    );
    AdDiagnostics.instance.record(
      AdPreloadEvent(
        preloadId: preloadId,
        format: format,
        action: 'started',
        bufferSize: preloadConfiguration.bufferSize,
      ),
    );
    await instanceManager.channel
        .invokeMethod<void>('MobileAds#startPreloading', <String, dynamic>{
          'preloadId': preloadId,
          'adUnitId': preloadConfiguration.adUnitId,
          'bufferSize': preloadConfiguration.bufferSize,
          'request': preloadConfiguration.request,
          'className': className,
        });
  }

  /// Polls a preloaded ad for the given [preloadId].
  static Future<T?> pollAd<T extends PreloadableAd>(String preloadId) async {
    final String className = _getClassName<T>();
    final AdFormat format = _getAdFormat<T>();
    final int adId = instanceManager.nextAdId();
    final Map<dynamic, dynamic>? res = await instanceManager.channel
        .invokeMethod<Map<dynamic, dynamic>>(
          'MobileAds#pollAd',
          <String, dynamic>{
            'preloadId': preloadId,
            'className': className,
            'adId': adId,
          },
        );

    if (res != null) {
      final String adUnitId = res['adUnitId'] as String? ?? '';
      final PreloadConfiguration config =
          _configurations[(className, preloadId)] ??
          PreloadConfiguration(adUnitId: adUnitId);
      final T? ad = _createAd<T>(config) as T?;
      if (ad != null) {
        ad.responseInfo = res['responseInfo'] as ResponseInfo?;
        final RewardItem? rewardItem = res['rewardItem'] as RewardItem?;
        if (rewardItem != null) {
          if (ad is RewardedAd) {
            ad.rewardItem = rewardItem;
          } else if (ad is RewardedInterstitialAd) {
            ad.rewardItem = rewardItem;
          }
        }
        instanceManager.trackAd(ad, adId);
        AdDiagnostics.instance.record(
          AdPreloadEvent(
            preloadId: preloadId,
            format: format,
            action: 'polled',
          ),
        );
        return ad;
      }
    }
    return null;
  }

  /// Destroys the preloader for the given [preloadId].
  static Future<void> destroy<T extends PreloadableAd>(String preloadId) async {
    final String className = _getClassName<T>();
    final AdFormat format = _getAdFormat<T>();
    _configurations.remove((className, preloadId));
    instanceManager.unregisterPreloadCallback(preloadId, className: className);
    AdDiagnostics.instance.removePreloadBuffer(format, preloadId);
    AdDiagnostics.instance.record(
      AdPreloadEvent(
        preloadId: preloadId,
        format: format,
        action: 'destroyed',
      ),
    );
    await instanceManager.channel.invokeMethod<void>(
      'MobileAds#destroyPreloader',
      <String, dynamic>{'preloadId': preloadId, 'className': className},
    );
  }

  /// Destroys all preloaders for the given class type [T].
  static Future<void> destroyAll<T extends PreloadableAd>() async {
    final String className = _getClassName<T>();
    final AdFormat format = _getAdFormat<T>();
    _configurations.removeWhere(((String, String) key, _) => key.$1 == className);
    instanceManager.clearPreloadCallbacksForFormat(className);
    AdDiagnostics.instance.clearPreloadBuffersForFormat(format);
    await instanceManager.channel.invokeMethod<void>(
      'MobileAds#destroyAllPreloaders',
      <String, dynamic>{'className': className},
    );
  }

  /// Checks if an ad is available for the given [preloadId].
  static Future<bool> isAdAvailable<T extends PreloadableAd>(
    String preloadId,
  ) async {
    final bool? available = await instanceManager.channel.invokeMethod<bool>(
      'MobileAds#isPreloadedAdAvailable',
      <String, dynamic>{
        'preloadId': preloadId,
        'className': _getClassName<T>(),
      },
    );
    return available ?? false;
  }

  /// Returns the number of preloaded ads available for the given [preloadId].
  static Future<int> getNumAdsAvailable<T extends PreloadableAd>(
    String preloadId,
  ) async {
    final int? count = await instanceManager.channel.invokeMethod<int>(
      'MobileAds#getNumAdsAvailable',
      <String, dynamic>{
        'preloadId': preloadId,
        'className': _getClassName<T>(),
      },
    );
    return count ?? 0;
  }

  /// Peeks at the [ResponseInfo] of the next buffered ad without consuming it.
  static Future<ResponseInfo?> peekAdResponseInfo<T extends PreloadableAd>(
    String preloadId,
  ) async {
    return instanceManager.peekPreloadedResponseInfo(
      _getClassName<T>(),
      preloadId,
    );
  }

  /// Returns the configuration for the given [preloadId].
  static Future<PreloadConfiguration?>
  getConfiguration<T extends PreloadableAd>(String preloadId) async {
    final String className = _getClassName<T>();
    final Map<dynamic, dynamic>? map = await instanceManager.channel
        .invokeMethod<Map<dynamic, dynamic>>(
          'MobileAds#getPreloadConfiguration',
          <String, dynamic>{'preloadId': preloadId, 'className': className},
        );
    if (map == null) {
      return null;
    }
    final PreloadConfiguration? cached = _configurations[(className, preloadId)];
    return PreloadConfiguration(
      adUnitId: map['adUnitId'] as String,
      bufferSize: map['bufferSize'] as int,
      request: cached?.request ?? const AdRequest(),
    );
  }

  /// Returns all active configurations.
  static Future<Map<String, PreloadConfiguration>>
  getConfigurations<T extends PreloadableAd>() async {
    final String className = _getClassName<T>();
    final Map<dynamic, dynamic>? map = await instanceManager.channel
        .invokeMethod<Map<dynamic, dynamic>>(
          'MobileAds#getPreloadConfigurations',
          <String, dynamic>{'className': className},
        );
    if (map == null) {
      return <String, PreloadConfiguration>{};
    }
    final Map<String, PreloadConfiguration> result =
        <String, PreloadConfiguration>{};
    for (final MapEntry<dynamic, dynamic> entry in map.entries) {
      final String key = entry.key as String;
      final Map<dynamic, dynamic> configMap =
          entry.value as Map<dynamic, dynamic>;
      final PreloadConfiguration? cached = _configurations[(className, key)];
      result[key] = PreloadConfiguration(
        adUnitId: configMap['adUnitId'] as String,
        bufferSize: configMap['bufferSize'] as int,
        request: cached?.request ?? const AdRequest(),
      );
    }
    return result;
  }
}

/// A preloader for [InterstitialAd]s.
abstract class InterstitialAdPreloader extends _AdPreloader {
  /// Starts preloading ads for the given [preloadId] and [preloadConfiguration].
  static Future<void> start({
    required String preloadId,
    required PreloadConfiguration preloadConfiguration,
    required PreloadCallback callback,
  }) {
    return _AdPreloader.start<InterstitialAd>(
      preloadId: preloadId,
      preloadConfiguration: preloadConfiguration,
      callback: callback,
    );
  }

  /// Polls a preloaded ad for the given [preloadId].
  static Future<InterstitialAd?> pollAd(String preloadId) {
    return _AdPreloader.pollAd<InterstitialAd>(preloadId);
  }

  /// Peeks at the [ResponseInfo] of the next preloaded ad without consuming it.
  static Future<ResponseInfo?> peekAdResponseInfo(String preloadId) {
    return _AdPreloader.peekAdResponseInfo<InterstitialAd>(preloadId);
  }

  /// Destroys the preloader for the given [preloadId].
  static Future<void> destroy(String preloadId) {
    return _AdPreloader.destroy<InterstitialAd>(preloadId);
  }

  /// Destroys all preloaders of this format.
  static Future<void> destroyAll() {
    return _AdPreloader.destroyAll<InterstitialAd>();
  }

  /// Checks if an ad is available for the given [preloadId].
  static Future<bool> isAdAvailable(String preloadId) {
    return _AdPreloader.isAdAvailable<InterstitialAd>(preloadId);
  }

  /// Returns the number of preloaded ads available for the given [preloadId].
  static Future<int> getNumAdsAvailable(String preloadId) {
    return _AdPreloader.getNumAdsAvailable<InterstitialAd>(preloadId);
  }

  /// Returns the configuration for the given [preloadId].
  static Future<PreloadConfiguration?> getConfiguration(String preloadId) {
    return _AdPreloader.getConfiguration<InterstitialAd>(preloadId);
  }

  /// Returns all active configurations.
  static Future<Map<String, PreloadConfiguration>> getConfigurations() {
    return _AdPreloader.getConfigurations<InterstitialAd>();
  }
}

/// A preloader for [RewardedAd]s.
abstract class RewardedAdPreloader extends _AdPreloader {
  /// Starts preloading ads for the given [preloadId] and [preloadConfiguration].
  static Future<void> start({
    required String preloadId,
    required PreloadConfiguration preloadConfiguration,
    required PreloadCallback callback,
  }) {
    return _AdPreloader.start<RewardedAd>(
      preloadId: preloadId,
      preloadConfiguration: preloadConfiguration,
      callback: callback,
    );
  }

  /// Polls a preloaded ad for the given [preloadId].
  static Future<RewardedAd?> pollAd(String preloadId) {
    return _AdPreloader.pollAd<RewardedAd>(preloadId);
  }

  /// Peeks at the [ResponseInfo] of the next preloaded ad without consuming it.
  static Future<ResponseInfo?> peekAdResponseInfo(String preloadId) {
    return _AdPreloader.peekAdResponseInfo<RewardedAd>(preloadId);
  }

  /// Destroys the preloader for the given [preloadId].
  static Future<void> destroy(String preloadId) {
    return _AdPreloader.destroy<RewardedAd>(preloadId);
  }

  /// Destroys all preloaders of this format.
  static Future<void> destroyAll() {
    return _AdPreloader.destroyAll<RewardedAd>();
  }

  /// Checks if an ad is available for the given [preloadId].
  static Future<bool> isAdAvailable(String preloadId) {
    return _AdPreloader.isAdAvailable<RewardedAd>(preloadId);
  }

  /// Returns the number of preloaded ads available for the given [preloadId].
  static Future<int> getNumAdsAvailable(String preloadId) {
    return _AdPreloader.getNumAdsAvailable<RewardedAd>(preloadId);
  }

  /// Returns the configuration for the given [preloadId].
  static Future<PreloadConfiguration?> getConfiguration(String preloadId) {
    return _AdPreloader.getConfiguration<RewardedAd>(preloadId);
  }

  /// Returns all active configurations.
  static Future<Map<String, PreloadConfiguration>> getConfigurations() {
    return _AdPreloader.getConfigurations<RewardedAd>();
  }
}

/// A preloader for [RewardedInterstitialAd]s.
abstract class RewardedInterstitialAdPreloader extends _AdPreloader {
  /// Starts preloading ads for the given [preloadId] and [preloadConfiguration].
  static Future<void> start({
    required String preloadId,
    required PreloadConfiguration preloadConfiguration,
    required PreloadCallback callback,
  }) {
    return _AdPreloader.start<RewardedInterstitialAd>(
      preloadId: preloadId,
      preloadConfiguration: preloadConfiguration,
      callback: callback,
    );
  }

  /// Polls a preloaded ad for the given [preloadId].
  static Future<RewardedInterstitialAd?> pollAd(String preloadId) {
    return _AdPreloader.pollAd<RewardedInterstitialAd>(preloadId);
  }

  /// Peeks at the [ResponseInfo] of the next preloaded ad without consuming it.
  static Future<ResponseInfo?> peekAdResponseInfo(String preloadId) {
    return _AdPreloader.peekAdResponseInfo<RewardedInterstitialAd>(preloadId);
  }

  /// Destroys the preloader for the given [preloadId].
  static Future<void> destroy(String preloadId) {
    return _AdPreloader.destroy<RewardedInterstitialAd>(preloadId);
  }

  /// Destroys all preloaders of this format.
  static Future<void> destroyAll() {
    return _AdPreloader.destroyAll<RewardedInterstitialAd>();
  }

  /// Checks if an ad is available for the given [preloadId].
  static Future<bool> isAdAvailable(String preloadId) {
    return _AdPreloader.isAdAvailable<RewardedInterstitialAd>(preloadId);
  }

  /// Returns the number of preloaded ads available for the given [preloadId].
  static Future<int> getNumAdsAvailable(String preloadId) {
    return _AdPreloader.getNumAdsAvailable<RewardedInterstitialAd>(preloadId);
  }

  /// Returns the configuration for the given [preloadId].
  static Future<PreloadConfiguration?> getConfiguration(String preloadId) {
    return _AdPreloader.getConfiguration<RewardedInterstitialAd>(preloadId);
  }

  /// Returns all active configurations.
  static Future<Map<String, PreloadConfiguration>> getConfigurations() {
    return _AdPreloader.getConfigurations<RewardedInterstitialAd>();
  }
}

/// A preloader for [AppOpenAd]s.
abstract class AppOpenAdPreloader extends _AdPreloader {
  /// Starts preloading ads for the given [preloadId] and [preloadConfiguration].
  static Future<void> start({
    required String preloadId,
    required PreloadConfiguration preloadConfiguration,
    required PreloadCallback callback,
  }) {
    return _AdPreloader.start<AppOpenAd>(
      preloadId: preloadId,
      preloadConfiguration: preloadConfiguration,
      callback: callback,
    );
  }

  /// Polls a preloaded ad for the given [preloadId].
  static Future<AppOpenAd?> pollAd(String preloadId) {
    return _AdPreloader.pollAd<AppOpenAd>(preloadId);
  }

  /// Peeks at the [ResponseInfo] of the next preloaded ad without consuming it.
  static Future<ResponseInfo?> peekAdResponseInfo(String preloadId) {
    return _AdPreloader.peekAdResponseInfo<AppOpenAd>(preloadId);
  }

  /// Destroys the preloader for the given [preloadId].
  static Future<void> destroy(String preloadId) {
    return _AdPreloader.destroy<AppOpenAd>(preloadId);
  }

  /// Destroys all preloaders of this format.
  static Future<void> destroyAll() {
    return _AdPreloader.destroyAll<AppOpenAd>();
  }

  /// Checks if an ad is available for the given [preloadId].
  static Future<bool> isAdAvailable(String preloadId) {
    return _AdPreloader.isAdAvailable<AppOpenAd>(preloadId);
  }

  /// Returns the number of preloaded ads available for the given [preloadId].
  static Future<int> getNumAdsAvailable(String preloadId) {
    return _AdPreloader.getNumAdsAvailable<AppOpenAd>(preloadId);
  }

  /// Returns the configuration for the given [preloadId].
  static Future<PreloadConfiguration?> getConfiguration(String preloadId) {
    return _AdPreloader.getConfiguration<AppOpenAd>(preloadId);
  }

  /// Returns all active configurations.
  static Future<Map<String, PreloadConfiguration>> getConfigurations() {
    return _AdPreloader.getConfigurations<AppOpenAd>();
  }
}
