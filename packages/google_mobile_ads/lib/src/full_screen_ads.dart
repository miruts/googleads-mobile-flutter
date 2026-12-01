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

import 'dart:async';

import 'package:google_mobile_ads_platform_interface/google_mobile_ads_platform_interface.dart';

import 'ad_unit_id.dart';
import 'diagnostics.dart';
import 'full_screen_presentation_guard.dart';
import 'google_ads.dart';

/// Shared helper that presents a [FullScreenAdHandle], awaits dismissal or
/// failure, records diagnostics, and automatically disposes the native handle.
Future<AdShowOutcome> presentNonRewardedHandle(
  FullScreenAdHandle handle, {
  void Function()? onImpression,
  void Function()? onClicked,
  void Function(AdValue value)? onPaid,
  void Function(String name, String data)? onAppEvent,
}) {
  return FullScreenPresentationGuard.instance.runExclusive(() async {
    final Completer<AdShowOutcome> completer = Completer<AdShowOutcome>();
    AdValue? paidValue;
    bool clicked = false;
    bool impression = false;

    final StreamSubscription<AdLifecycleEvent> sub = handle.events.listen(
      (AdLifecycleEvent event) {
        switch (event) {
          case AdImpressionEvent():
            impression = true;
            onImpression?.call();
          case AdClickedEvent():
            clicked = true;
            onClicked?.call();
          case AdPaidEvent(:final AdValue value):
            paidValue = value;
            GoogleAds.instance.diagnostics.recordPaid(
              adUnitId: handle.adUnitId,
              format: handle.format,
              value: value,
              responseInfo: handle.responseInfo,
            );
            onPaid?.call(value);
          case AdAppEvent(:final String name, :final String data):
            onAppEvent?.call(name, data);
          case AdDismissedEvent():
            if (!completer.isCompleted) {
              completer.complete(
                AdDismissed(
                  responseInfo: handle.responseInfo,
                  paidValue: paidValue,
                  clicked: clicked,
                  impressionRecorded: impression,
                ),
              );
            }
          case AdFailedToShowEvent(:final AdPresentationException error):
            GoogleAds.instance.diagnostics.recordPresentationFailure(error);
            if (!completer.isCompleted) {
              completer.complete(AdShowFailed(error));
            }
          default:
            break;
        }
      },
    );

    try {
      await handle.show();
      return await completer.future;
    } finally {
      await sub.cancel();
      GoogleAds.instance.diagnostics.unregisterActiveAd(handle.instanceId);
      await handle.dispose();
    }
  });
}

/// Shared helper for Rewarded and RewardedInterstitial presentation.
Future<RewardedShowOutcome> presentRewardedHandle(
  FullScreenAdHandle handle, {
  ServerSideVerificationOptions? serverSideVerificationOptions,
  void Function()? onImpression,
  void Function()? onClicked,
  void Function(AdValue value)? onPaid,
}) {
  return FullScreenPresentationGuard.instance.runExclusive(() async {
    if (serverSideVerificationOptions != null) {
      await handle.setServerSideVerificationOptions(
        serverSideVerificationOptions,
      );
    }

    final Completer<RewardedShowOutcome> completer =
        Completer<RewardedShowOutcome>();
    RewardItem? earnedReward;
    AdValue? paidValue;
    bool clicked = false;
    bool impression = false;

    final StreamSubscription<AdLifecycleEvent> sub = handle.events.listen(
      (AdLifecycleEvent event) {
        switch (event) {
          case AdImpressionEvent():
            impression = true;
            onImpression?.call();
          case AdClickedEvent():
            clicked = true;
            onClicked?.call();
          case AdPaidEvent(:final AdValue value):
            paidValue = value;
            GoogleAds.instance.diagnostics.recordPaid(
              adUnitId: handle.adUnitId,
              format: handle.format,
              value: value,
              responseInfo: handle.responseInfo,
            );
            onPaid?.call(value);
          case AdEarnedRewardEvent(:final RewardItem reward):
            earnedReward = reward;
          case AdDismissedEvent():
            if (!completer.isCompleted) {
              if (earnedReward != null) {
                completer.complete(
                  RewardedEarned(
                    earnedReward!,
                    responseInfo: handle.responseInfo,
                    paidValue: paidValue,
                    clicked: clicked,
                    impressionRecorded: impression,
                  ),
                );
              } else {
                completer.complete(
                  RewardedDismissedWithoutReward(
                    responseInfo: handle.responseInfo,
                    paidValue: paidValue,
                    clicked: clicked,
                    impressionRecorded: impression,
                  ),
                );
              }
            }
          case AdFailedToShowEvent(:final AdPresentationException error):
            GoogleAds.instance.diagnostics.recordPresentationFailure(error);
            if (!completer.isCompleted) {
              completer.complete(RewardedShowFailed(error));
            }
          default:
            break;
        }
      },
    );

    try {
      await handle.show();
      return await completer.future;
    } finally {
      await sub.cancel();
      GoogleAds.instance.diagnostics.unregisterActiveAd(handle.instanceId);
      await handle.dispose();
    }
  });
}

/// Secondary single-load Interstitial ad escape hatch.
final class InterstitialAd {
  InterstitialAd._(this._handle);

  final FullScreenAdHandle _handle;

  String get adUnitId => _handle.adUnitId;
  ResponseInfo? get responseInfo => _handle.responseInfo;
  bool get isDisposed => _handle.isDisposed;

  static Future<AdLoadResult<InterstitialAd>> load({
    required AdUnitId adUnitId,
    AdRequest request = const AdRequest(),
  }) async {
    await GoogleAds.instance.ensureReadyIfStarting();
    final String resolvedId = GoogleAds.instance.resolveAdUnitId(
      adUnitId,
      format: AdFormat.interstitial,
    );
    final AdLoadResult<FullScreenAdHandle> result =
        await GoogleAdsPlatform.instance.loadInterstitial(
      adUnitId: resolvedId,
      request: request,
    );
    return switch (result) {
      AdLoaded<FullScreenAdHandle>(
        :final FullScreenAdHandle ad,
        :final ResponseInfo? responseInfo,
        :final Duration latency,
      ) =>
        _trackAndWrap(ad, responseInfo, latency, InterstitialAd._),
      AdLoadFailed<FullScreenAdHandle>(:final AdLoadException error) =>
        _recordAndFail<InterstitialAd>(error),
    };
  }

  Future<void> setImmersiveMode(bool enabled) =>
      _handle.setImmersiveMode(enabled);

  /// Presents the ad, waits for dismissal, and auto-disposes native resources.
  Future<AdShowOutcome> show({
    void Function()? onImpression,
    void Function()? onClicked,
    void Function(AdValue value)? onPaid,
    void Function(String name, String data)? onAppEvent,
  }) =>
      presentNonRewardedHandle(
        _handle,
        onImpression: onImpression,
        onClicked: onClicked,
        onPaid: onPaid,
        onAppEvent: onAppEvent,
      );

  Future<void> dispose() async {
    GoogleAds.instance.diagnostics.unregisterActiveAd(_handle.instanceId);
    await _handle.dispose();
  }
}

/// Secondary single-load Rewarded ad escape hatch exposing pre-show [rewardItem].
final class RewardedAd {
  RewardedAd._(this._handle);

  final FullScreenAdHandle _handle;

  String get adUnitId => _handle.adUnitId;
  ResponseInfo? get responseInfo => _handle.responseInfo;
  RewardItem? get rewardItem => _handle.rewardItem;
  bool get isDisposed => _handle.isDisposed;

  static Future<AdLoadResult<RewardedAd>> load({
    required AdUnitId adUnitId,
    AdRequest request = const AdRequest(),
  }) async {
    await GoogleAds.instance.ensureReadyIfStarting();
    final String resolvedId = GoogleAds.instance.resolveAdUnitId(
      adUnitId,
      format: AdFormat.rewarded,
    );
    final AdLoadResult<FullScreenAdHandle> result =
        await GoogleAdsPlatform.instance.loadRewarded(
      adUnitId: resolvedId,
      request: request,
    );
    return switch (result) {
      AdLoaded<FullScreenAdHandle>(
        :final FullScreenAdHandle ad,
        :final ResponseInfo? responseInfo,
        :final Duration latency,
      ) =>
        _trackAndWrap(ad, responseInfo, latency, RewardedAd._),
      AdLoadFailed<FullScreenAdHandle>(:final AdLoadException error) =>
        _recordAndFail<RewardedAd>(error),
    };
  }

  Future<void> setImmersiveMode(bool enabled) =>
      _handle.setImmersiveMode(enabled);

  Future<void> setServerSideVerificationOptions(
    ServerSideVerificationOptions options,
  ) =>
      _handle.setServerSideVerificationOptions(options);

  Future<RewardedShowOutcome> show({
    ServerSideVerificationOptions? serverSideVerificationOptions,
    void Function()? onImpression,
    void Function()? onClicked,
    void Function(AdValue value)? onPaid,
  }) =>
      presentRewardedHandle(
        _handle,
        serverSideVerificationOptions: serverSideVerificationOptions,
        onImpression: onImpression,
        onClicked: onClicked,
        onPaid: onPaid,
      );

  Future<void> dispose() async {
    GoogleAds.instance.diagnostics.unregisterActiveAd(_handle.instanceId);
    await _handle.dispose();
  }
}

/// Secondary single-load Rewarded Interstitial escape hatch.
final class RewardedInterstitialAd {
  RewardedInterstitialAd._(this._handle);

  final FullScreenAdHandle _handle;

  String get adUnitId => _handle.adUnitId;
  ResponseInfo? get responseInfo => _handle.responseInfo;
  RewardItem? get rewardItem => _handle.rewardItem;
  bool get isDisposed => _handle.isDisposed;

  static Future<AdLoadResult<RewardedInterstitialAd>> load({
    required AdUnitId adUnitId,
    AdRequest request = const AdRequest(),
  }) async {
    await GoogleAds.instance.ensureReadyIfStarting();
    final String resolvedId = GoogleAds.instance.resolveAdUnitId(
      adUnitId,
      format: AdFormat.rewardedInterstitial,
    );
    final AdLoadResult<FullScreenAdHandle> result =
        await GoogleAdsPlatform.instance.loadRewardedInterstitial(
      adUnitId: resolvedId,
      request: request,
    );
    return switch (result) {
      AdLoaded<FullScreenAdHandle>(
        :final FullScreenAdHandle ad,
        :final ResponseInfo? responseInfo,
        :final Duration latency,
      ) =>
        _trackAndWrap(ad, responseInfo, latency, RewardedInterstitialAd._),
      AdLoadFailed<FullScreenAdHandle>(:final AdLoadException error) =>
        _recordAndFail<RewardedInterstitialAd>(error),
    };
  }

  Future<void> setImmersiveMode(bool enabled) =>
      _handle.setImmersiveMode(enabled);

  Future<void> setServerSideVerificationOptions(
    ServerSideVerificationOptions options,
  ) =>
      _handle.setServerSideVerificationOptions(options);

  Future<RewardedShowOutcome> show({
    ServerSideVerificationOptions? serverSideVerificationOptions,
    void Function()? onImpression,
    void Function()? onClicked,
    void Function(AdValue value)? onPaid,
  }) =>
      presentRewardedHandle(
        _handle,
        serverSideVerificationOptions: serverSideVerificationOptions,
        onImpression: onImpression,
        onClicked: onClicked,
        onPaid: onPaid,
      );

  Future<void> dispose() async {
    GoogleAds.instance.diagnostics.unregisterActiveAd(_handle.instanceId);
    await _handle.dispose();
  }
}

/// Secondary single-load App Open ad escape hatch.
final class AppOpenAd {
  AppOpenAd._(this._handle);

  final FullScreenAdHandle _handle;

  String get adUnitId => _handle.adUnitId;
  ResponseInfo? get responseInfo => _handle.responseInfo;
  bool get isDisposed => _handle.isDisposed;

  static Future<AdLoadResult<AppOpenAd>> load({
    required AdUnitId adUnitId,
    AdRequest request = const AdRequest(),
  }) async {
    await GoogleAds.instance.ensureReadyIfStarting();
    final String resolvedId = GoogleAds.instance.resolveAdUnitId(
      adUnitId,
      format: AdFormat.appOpen,
    );
    final AdLoadResult<FullScreenAdHandle> result =
        await GoogleAdsPlatform.instance.loadAppOpen(
      adUnitId: resolvedId,
      request: request,
    );
    return switch (result) {
      AdLoaded<FullScreenAdHandle>(
        :final FullScreenAdHandle ad,
        :final ResponseInfo? responseInfo,
        :final Duration latency,
      ) =>
        _trackAndWrap(ad, responseInfo, latency, AppOpenAd._),
      AdLoadFailed<FullScreenAdHandle>(:final AdLoadException error) =>
        _recordAndFail<AppOpenAd>(error),
    };
  }

  Future<void> setImmersiveMode(bool enabled) =>
      _handle.setImmersiveMode(enabled);

  Future<AdShowOutcome> show({
    void Function()? onImpression,
    void Function()? onClicked,
    void Function(AdValue value)? onPaid,
  }) =>
      presentNonRewardedHandle(
        _handle,
        onImpression: onImpression,
        onClicked: onClicked,
        onPaid: onPaid,
      );

  Future<void> dispose() async {
    GoogleAds.instance.diagnostics.unregisterActiveAd(_handle.instanceId);
    await _handle.dispose();
  }
}

AdLoaded<T> _trackAndWrap<T>(
  FullScreenAdHandle ad,
  ResponseInfo? responseInfo,
  Duration latency,
  T Function(FullScreenAdHandle) wrap,
) {
  GoogleAds.instance.diagnostics.registerActiveAd(
    TrackedAdSnapshot(
      instanceId: ad.instanceId,
      adUnitId: ad.adUnitId,
      format: ad.format,
      createdAt: DateTime.now(),
      isMounted: false,
      winningAdapter: responseInfo?.loadedAdapterResponseInfo?.displayName,
      latencyMs: latency.inMilliseconds,
    ),
  );
  GoogleAds.instance.diagnostics.recordLoadSuccess(
    instanceId: ad.instanceId,
    adUnitId: ad.adUnitId,
    format: ad.format,
    latency: latency,
    responseInfo: responseInfo,
  );
  return AdLoaded<T>(wrap(ad), responseInfo: responseInfo, latency: latency);
}

AdLoadFailed<T> _recordAndFail<T>(AdLoadException error) {
  GoogleAds.instance.diagnostics.recordLoadFailure(error);
  return AdLoadFailed<T>(error);
}
