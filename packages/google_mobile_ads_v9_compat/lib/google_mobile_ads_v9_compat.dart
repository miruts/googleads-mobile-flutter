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

/// Incremental v9 compatibility shim backed by `google_mobile_ads` v10's
/// post-Play-Services Decagon Android + Nonagon iOS Pigeon engine.
library;

import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart' as v10;

export 'package:google_mobile_ads/google_mobile_ads.dart'
    show
        AdLoadException,
        AdRequest,
        AdSize,
        AdValue,
        InitializationStatus,
        RequestConfiguration,
        ResponseInfo,
        RewardItem;

/// Drop-in compatibility wrapper for v9's `MobileAds.instance.initialize()`.
@Deprecated('Migrate to GoogleAds.instance.start() in google_mobile_ads v10.')
class MobileAds {
  MobileAds._();

  static final MobileAds instance = MobileAds._();

  Future<v10.InitializationStatus> initialize() async {
    final v10.GoogleAdsStartResult result = await v10.GoogleAds.instance.start(
      consent: const v10.ConsentConfig.disabled(),
    );
    if (result.initializationStatus != null) {
      return result.initializationStatus!;
    }
    if (result.adaptersReady != null) {
      return result.adaptersReady!;
    }
    return const v10.InitializationStatus(
      adapterStatuses: <String, v10.AdapterInitStatus>{},
    );
  }

  Future<void> updateRequestConfiguration(
    v10.RequestConfiguration configuration,
  ) =>
      v10.GoogleAds.instance.updateRequestConfiguration(configuration);
}

/// Callback listener shim matching v9 `BannerAdListener`.
class BannerAdListener {
  const BannerAdListener({
    this.onAdLoaded,
    this.onAdFailedToLoad,
    this.onAdImpression,
    this.onAdClicked,
    this.onPaidEvent,
  });

  final void Function(BannerAd ad)? onAdLoaded;
  final void Function(BannerAd ad, v10.AdLoadException error)? onAdFailedToLoad;
  final void Function(BannerAd ad)? onAdImpression;
  final void Function(BannerAd ad)? onAdClicked;
  final void Function(BannerAd ad, v10.AdValue value)? onPaidEvent;
}

/// Drop-in compatibility wrapper for v9's imperative `BannerAd` + `AdWidget`.
@Deprecated('Migrate to AnchoredBannerAd or InlineBannerAd in v10.')
class BannerAd {
  BannerAd({
    required this.adUnitId,
    required this.size,
    this.request = const v10.AdRequest(),
    this.listener = const BannerAdListener(),
  });

  final String adUnitId;
  final v10.AdSize size;
  final v10.AdRequest request;
  final BannerAdListener listener;

  bool _disposed = false;
  bool get isDisposed => _disposed;

  Future<void> load() async {
    // Declarative widget handles loading cleanly when mounted via AdWidget.
  }

  Future<void> dispose() async {
    _disposed = true;
  }
}

/// Drop-in compatibility wrapper for v9's `AdWidget(ad: bannerAd)`.
@Deprecated('Migrate directly to AnchoredBannerAd / NativeTemplateAd in v10.')
class AdWidget extends StatelessWidget {
  const AdWidget({super.key, required this.ad});

  final BannerAd ad;

  @override
  Widget build(BuildContext context) {
    return v10.AnchoredBannerAd(
      adUnitId: v10.AdUnitId.fixed(ad.adUnitId),
      sizeOverride: ad.size,
      request: ad.request,
      onLoaded: (_, _) => ad.listener.onAdLoaded?.call(ad),
      onFailedToLoad: (v10.AdLoadException err) =>
          ad.listener.onAdFailedToLoad?.call(ad, err),
      onImpression: () => ad.listener.onAdImpression?.call(ad),
      onClicked: () => ad.listener.onAdClicked?.call(ad),
      onPaid: (v10.AdValue value) => ad.listener.onPaidEvent?.call(ad, value),
    );
  }
}

/// Callback shim matching v9 `InterstitialAdLoadCallback`.
class InterstitialAdLoadCallback {
  const InterstitialAdLoadCallback({
    required this.onAdLoaded,
    required this.onAdFailedToLoad,
  });

  final void Function(InterstitialAd ad) onAdLoaded;
  final void Function(v10.AdLoadException error) onAdFailedToLoad;
}

/// Drop-in compatibility wrapper for v9 `InterstitialAd.load(...)`.
@Deprecated('Migrate to InterstitialPlacement or v10 InterstitialAd.load().')
class InterstitialAd {
  InterstitialAd._(this._v10Ad);

  final v10.InterstitialAd _v10Ad;

  static Future<void> load({
    required String adUnitId,
    v10.AdRequest request = const v10.AdRequest(),
    required InterstitialAdLoadCallback adLoadCallback,
  }) async {
    final v10.AdLoadResult<v10.InterstitialAd> result =
        await v10.InterstitialAd.load(
      adUnitId: v10.AdUnitId.fixed(adUnitId),
      request: request,
    );
    switch (result) {
      case v10.AdLoaded<v10.InterstitialAd>(:final v10.InterstitialAd ad):
        adLoadCallback.onAdLoaded(InterstitialAd._(ad));
      case v10.AdLoadFailed<v10.InterstitialAd>(:final v10.AdLoadException error):
        adLoadCallback.onAdFailedToLoad(error);
    }
  }

  Future<void> show() async {
    await _v10Ad.show();
  }

  Future<void> dispose() => _v10Ad.dispose();
}

/// Callback shim matching v9 `RewardedAdLoadCallback`.
class RewardedAdLoadCallback {
  const RewardedAdLoadCallback({
    required this.onAdLoaded,
    required this.onAdFailedToLoad,
  });

  final void Function(RewardedAd ad) onAdLoaded;
  final void Function(v10.AdLoadException error) onAdFailedToLoad;
}

/// Drop-in compatibility wrapper for v9 `RewardedAd.load(...)`.
@Deprecated('Migrate to RewardedPlacement or v10 RewardedAd.load().')
class RewardedAd {
  RewardedAd._(this._v10Ad);

  final v10.RewardedAd _v10Ad;

  static Future<void> load({
    required String adUnitId,
    v10.AdRequest request = const v10.AdRequest(),
    required RewardedAdLoadCallback adLoadCallback,
  }) async {
    final v10.AdLoadResult<v10.RewardedAd> result = await v10.RewardedAd.load(
      adUnitId: v10.AdUnitId.fixed(adUnitId),
      request: request,
    );
    switch (result) {
      case v10.AdLoaded<v10.RewardedAd>(:final v10.RewardedAd ad):
        adLoadCallback.onAdLoaded(RewardedAd._(ad));
      case v10.AdLoadFailed<v10.RewardedAd>(:final v10.AdLoadException error):
        adLoadCallback.onAdFailedToLoad(error);
    }
  }

  Future<void> show({
    required void Function(RewardedAd ad, v10.RewardItem reward)
        onUserEarnedReward,
  }) async {
    final v10.RewardedShowOutcome outcome = await _v10Ad.show();
    if (outcome case v10.RewardedEarned(:final v10.RewardItem reward)) {
      onUserEarnedReward(this, reward);
    }
  }

  Future<void> dispose() => _v10Ad.dispose();
}
