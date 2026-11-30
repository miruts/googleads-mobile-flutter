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

import '../ad_containers.dart';
import '../ad_listeners.dart';
import '../diagnostics/ad_exceptions.dart';
import '../diagnostics/ad_format.dart';
import '../placements/fullscreen_ad_mutex.dart';
import 'ad_results.dart';
import 'ad_unit_id.dart';

/// Resolves either a raw `String` ad unit ID or an [AdUnitId].
String resolveAdUnitIdInput(
  Object adUnitId, {
  required AdFormat format,
  bool useTestIdsInDebug = false,
}) {
  if (adUnitId is AdUnitId) {
    return adUnitId.resolve(
      useTestIdsInDebug: useTestIdsInDebug,
      format: format,
    );
  }
  if (adUnitId is String) {
    if (useTestIdsInDebug) {
      return AdUnitId.fixed(
        adUnitId,
      ).resolve(useTestIdsInDebug: true, format: format);
    }
    return adUnitId;
  }
  throw AdConfigurationException(
    message: 'adUnitId must be a String or AdUnitId, got ${adUnitId.runtimeType}.',
    remediationHint: 'Pass a String or AdUnitId.platform(android: ..., ios: ...).',
    documentationUri: Uri.parse('https://developers.google.com/admob/flutter/quick-start'),
  );
}

/// Internal helpers powering `*.loadResult(...)` on full-screen ad classes.
abstract final class FullScreenAdAsyncLoader {
  /// Loads an [InterstitialAd] returning a sealed [AdLoadResult].
  static Future<AdLoadResult<InterstitialAd>> loadInterstitial({
    required Object adUnitId,
    AdRequest request = const AdRequest(),
    bool useTestIdsInDebug = false,
  }) async {
    final String resolvedUnit = resolveAdUnitIdInput(
      adUnitId,
      format: AdFormat.interstitial,
      useTestIdsInDebug: useTestIdsInDebug,
    );
    final Stopwatch stopwatch = Stopwatch()..start();
    final Completer<AdLoadResult<InterstitialAd>> completer =
        Completer<AdLoadResult<InterstitialAd>>();
    await InterstitialAd.load(
      adUnitId: resolvedUnit,
      request: request,
      adLoadCallback: InterstitialAdLoadCallback(
        onAdLoaded: (InterstitialAd ad) {
          stopwatch.stop();
          if (!completer.isCompleted) {
            completer.complete(AdLoaded<InterstitialAd>(ad, latency: stopwatch.elapsed));
          }
        },
        onAdFailedToLoad: (LoadAdError error) {
          stopwatch.stop();
          if (!completer.isCompleted) {
            completer.complete(
              AdLoadFailed<InterstitialAd>(
                error.toAdException(
                  adUnitId: resolvedUnit,
                  format: AdFormat.interstitial,
                  latency: stopwatch.elapsed,
                ),
              ),
            );
          }
        },
      ),
    );
    return completer.future;
  }

  /// Loads a [RewardedAd] returning a sealed [AdLoadResult].
  static Future<AdLoadResult<RewardedAd>> loadRewarded({
    required Object adUnitId,
    AdRequest request = const AdRequest(),
    bool useTestIdsInDebug = false,
  }) async {
    final String resolvedUnit = resolveAdUnitIdInput(
      adUnitId,
      format: AdFormat.rewarded,
      useTestIdsInDebug: useTestIdsInDebug,
    );
    final Stopwatch stopwatch = Stopwatch()..start();
    final Completer<AdLoadResult<RewardedAd>> completer =
        Completer<AdLoadResult<RewardedAd>>();
    final RewardedAdLoadCallback callback = RewardedAdLoadCallback(
      onAdLoaded: (RewardedAd ad) {
        stopwatch.stop();
        if (!completer.isCompleted) {
          completer.complete(AdLoaded<RewardedAd>(ad, latency: stopwatch.elapsed));
        }
      },
      onAdFailedToLoad: (LoadAdError error) {
        stopwatch.stop();
        if (!completer.isCompleted) {
          completer.complete(
            AdLoadFailed<RewardedAd>(
              error.toAdException(
                adUnitId: resolvedUnit,
                format: AdFormat.rewarded,
                latency: stopwatch.elapsed,
              ),
            ),
          );
        }
      },
    );
    if (request is AdManagerAdRequest) {
      await RewardedAd.loadWithAdManagerAdRequest(
        adUnitId: resolvedUnit,
        adManagerRequest: request,
        rewardedAdLoadCallback: callback,
      );
    } else {
      await RewardedAd.load(
        adUnitId: resolvedUnit,
        request: request,
        rewardedAdLoadCallback: callback,
      );
    }
    return completer.future;
  }

  /// Loads a [RewardedInterstitialAd] returning a sealed [AdLoadResult].
  static Future<AdLoadResult<RewardedInterstitialAd>> loadRewardedInterstitial({
    required Object adUnitId,
    AdRequest request = const AdRequest(),
    bool useTestIdsInDebug = false,
  }) async {
    final String resolvedUnit = resolveAdUnitIdInput(
      adUnitId,
      format: AdFormat.rewardedInterstitial,
      useTestIdsInDebug: useTestIdsInDebug,
    );
    final Stopwatch stopwatch = Stopwatch()..start();
    final Completer<AdLoadResult<RewardedInterstitialAd>> completer =
        Completer<AdLoadResult<RewardedInterstitialAd>>();
    final RewardedInterstitialAdLoadCallback callback =
        RewardedInterstitialAdLoadCallback(
          onAdLoaded: (RewardedInterstitialAd ad) {
            stopwatch.stop();
            if (!completer.isCompleted) {
              completer.complete(
                AdLoaded<RewardedInterstitialAd>(ad, latency: stopwatch.elapsed),
              );
            }
          },
          onAdFailedToLoad: (LoadAdError error) {
            stopwatch.stop();
            if (!completer.isCompleted) {
              completer.complete(
                AdLoadFailed<RewardedInterstitialAd>(
                  error.toAdException(
                    adUnitId: resolvedUnit,
                    format: AdFormat.rewardedInterstitial,
                    latency: stopwatch.elapsed,
                  ),
                ),
              );
            }
          },
        );
    if (request is AdManagerAdRequest) {
      await RewardedInterstitialAd.loadWithAdManagerAdRequest(
        adUnitId: resolvedUnit,
        adManagerRequest: request,
        rewardedInterstitialAdLoadCallback: callback,
      );
    } else {
      await RewardedInterstitialAd.load(
        adUnitId: resolvedUnit,
        request: request,
        rewardedInterstitialAdLoadCallback: callback,
      );
    }
    return completer.future;
  }

  /// Loads an [AppOpenAd] returning a sealed [AdLoadResult].
  static Future<AdLoadResult<AppOpenAd>> loadAppOpen({
    required Object adUnitId,
    AdRequest request = const AdRequest(),
    bool useTestIdsInDebug = false,
  }) async {
    final String resolvedUnit = resolveAdUnitIdInput(
      adUnitId,
      format: AdFormat.appOpen,
      useTestIdsInDebug: useTestIdsInDebug,
    );
    final Stopwatch stopwatch = Stopwatch()..start();
    final Completer<AdLoadResult<AppOpenAd>> completer =
        Completer<AdLoadResult<AppOpenAd>>();
    final AppOpenAdLoadCallback callback = AppOpenAdLoadCallback(
      onAdLoaded: (AppOpenAd ad) {
        stopwatch.stop();
        if (!completer.isCompleted) {
          completer.complete(AdLoaded<AppOpenAd>(ad, latency: stopwatch.elapsed));
        }
      },
      onAdFailedToLoad: (LoadAdError error) {
        stopwatch.stop();
        if (!completer.isCompleted) {
          completer.complete(
            AdLoadFailed<AppOpenAd>(
              error.toAdException(
                adUnitId: resolvedUnit,
                format: AdFormat.appOpen,
                latency: stopwatch.elapsed,
              ),
            ),
          );
        }
      },
    );
    if (request is AdManagerAdRequest) {
      await AppOpenAd.loadWithAdManagerAdRequest(
        adUnitId: resolvedUnit,
        adManagerAdRequest: request,
        adLoadCallback: callback,
      );
    } else {
      await AppOpenAd.load(
        adUnitId: resolvedUnit,
        request: request,
        adLoadCallback: callback,
      );
    }
    return completer.future;
  }
}

/// Async presentation extension on [InterstitialAd].
extension InterstitialAdShowAndWait on InterstitialAd {
  /// Presents the ad, waits for dismissal or show failure, and auto-disposes it.
  Future<AdShowOutcome> showAndWait({
    void Function(AdPaidValue value)? onPaid,
  }) async {
    if (!FullScreenAdMutex.tryAcquireAd()) {
      return AdShowFailed(
        AdPresentationException(
          reason: AdPresentationFailureReason.invalidPresentationState,
          adUnitId: adUnitId,
          format: AdFormat.interstitial,
          message: 'Another full-screen ad or consent form is already active.',
          remediationHint:
              'Wait until the current full-screen experience closes before calling showAndWait().',
          documentationUri: Uri.parse('https://support.google.com/admob/answer/9905175'),
        ),
      );
    }
    final FullScreenContentCallback<InterstitialAd>? prior =
        fullScreenContentCallback;
    final OnPaidEventCallback? priorPaid = onPaidEvent;
    if (onPaid != null) {
      onPaidEvent = (
        Ad ad,
        double valueMicros,
        PrecisionType precision,
        String currencyCode,
      ) {
        priorPaid?.call(ad, valueMicros, precision, currencyCode);
        onPaid(
          AdPaidValue(
            valueMicros: valueMicros.round(),
            precision: precision,
            currencyCode: currencyCode,
            responseInfo: ad.responseInfo,
          ),
        );
      };
    }

    final Completer<AdShowOutcome> completer = Completer<AdShowOutcome>();
    fullScreenContentCallback = FullScreenContentCallback<InterstitialAd>(
      onAdShowedFullScreenContent: (InterstitialAd ad) {
        prior?.onAdShowedFullScreenContent?.call(ad);
      },
      onAdImpression: (InterstitialAd ad) {
        prior?.onAdImpression?.call(ad);
      },
      onAdClicked: (InterstitialAd ad) {
        prior?.onAdClicked?.call(ad);
      },
      onAdWillDismissFullScreenContent: (InterstitialAd ad) {
        prior?.onAdWillDismissFullScreenContent?.call(ad);
      },
      onAdDismissedFullScreenContent: (InterstitialAd ad) {
        prior?.onAdDismissedFullScreenContent?.call(ad);
        FullScreenAdMutex.releaseAd();
        unawaited(ad.dispose());
        if (!completer.isCompleted) {
          completer.complete(AdShownAndDismissed(responseInfo: ad.responseInfo));
        }
      },
      onAdFailedToShowFullScreenContent: (InterstitialAd ad, AdError error) {
        prior?.onAdFailedToShowFullScreenContent?.call(ad, error);
        FullScreenAdMutex.releaseAd();
        unawaited(ad.dispose());
        if (!completer.isCompleted) {
          completer.complete(
            AdShowFailed(
              error.toPresentationException(
                adUnitId: ad.adUnitId,
                format: AdFormat.interstitial,
              ),
            ),
          );
        }
      },
    );

    try {
      await show();
    } catch (e) {
      FullScreenAdMutex.releaseAd();
      unawaited(dispose());
      if (!completer.isCompleted) {
        completer.complete(
          AdShowFailed(
            AdPresentationException(
              reason: AdPresentationFailureReason.internalError,
              adUnitId: adUnitId,
              format: AdFormat.interstitial,
              message: e.toString(),
              remediationHint:
                  AdErrorNormalizer.remediationHintForPresentation(
                    AdPresentationFailureReason.internalError,
                  ),
              documentationUri: Uri.parse(
                'https://support.google.com/admob/answer/9905175',
              ),
            ),
          ),
        );
      }
    }
    return completer.future;
  }
}

/// Async presentation extension on [AppOpenAd].
extension AppOpenAdShowAndWait on AppOpenAd {
  /// Presents the app open ad, waits for dismissal or failure, and auto-disposes it.
  Future<AdShowOutcome> showAndWait({
    void Function(AdPaidValue value)? onPaid,
  }) async {
    if (!FullScreenAdMutex.tryAcquireAd()) {
      return AdShowFailed(
        AdPresentationException(
          reason: AdPresentationFailureReason.invalidPresentationState,
          adUnitId: adUnitId,
          format: AdFormat.appOpen,
          message: 'Another full-screen ad or consent form is already active.',
          remediationHint:
              'Wait until the current full-screen experience closes before calling showAndWait().',
          documentationUri: Uri.parse('https://support.google.com/admob/answer/9905175'),
        ),
      );
    }
    final FullScreenContentCallback<AppOpenAd>? prior =
        fullScreenContentCallback;
    final OnPaidEventCallback? priorPaid = onPaidEvent;
    if (onPaid != null) {
      onPaidEvent = (
        Ad ad,
        double valueMicros,
        PrecisionType precision,
        String currencyCode,
      ) {
        priorPaid?.call(ad, valueMicros, precision, currencyCode);
        onPaid(
          AdPaidValue(
            valueMicros: valueMicros.round(),
            precision: precision,
            currencyCode: currencyCode,
            responseInfo: ad.responseInfo,
          ),
        );
      };
    }

    final Completer<AdShowOutcome> completer = Completer<AdShowOutcome>();
    fullScreenContentCallback = FullScreenContentCallback<AppOpenAd>(
      onAdShowedFullScreenContent: (AppOpenAd ad) {
        prior?.onAdShowedFullScreenContent?.call(ad);
      },
      onAdImpression: (AppOpenAd ad) {
        prior?.onAdImpression?.call(ad);
      },
      onAdClicked: (AppOpenAd ad) {
        prior?.onAdClicked?.call(ad);
      },
      onAdWillDismissFullScreenContent: (AppOpenAd ad) {
        prior?.onAdWillDismissFullScreenContent?.call(ad);
      },
      onAdDismissedFullScreenContent: (AppOpenAd ad) {
        prior?.onAdDismissedFullScreenContent?.call(ad);
        FullScreenAdMutex.releaseAd();
        unawaited(ad.dispose());
        if (!completer.isCompleted) {
          completer.complete(AdShownAndDismissed(responseInfo: ad.responseInfo));
        }
      },
      onAdFailedToShowFullScreenContent: (AppOpenAd ad, AdError error) {
        prior?.onAdFailedToShowFullScreenContent?.call(ad, error);
        FullScreenAdMutex.releaseAd();
        unawaited(ad.dispose());
        if (!completer.isCompleted) {
          completer.complete(
            AdShowFailed(
              error.toPresentationException(
                adUnitId: ad.adUnitId,
                format: AdFormat.appOpen,
              ),
            ),
          );
        }
      },
    );

    try {
      await show();
    } catch (e) {
      FullScreenAdMutex.releaseAd();
      unawaited(dispose());
      if (!completer.isCompleted) {
        completer.complete(
          AdShowFailed(
            AdPresentationException(
              reason: AdPresentationFailureReason.internalError,
              adUnitId: adUnitId,
              format: AdFormat.appOpen,
              message: e.toString(),
              remediationHint:
                  AdErrorNormalizer.remediationHintForPresentation(
                    AdPresentationFailureReason.internalError,
                  ),
              documentationUri: Uri.parse(
                'https://support.google.com/admob/answer/9905175',
              ),
            ),
          ),
        );
      }
    }
    return completer.future;
  }
}

/// Async presentation extension on [RewardedAd].
extension RewardedAdShowAndWait on RewardedAd {
  /// Presents the rewarded ad, waits for dismissal or failure, and auto-disposes it.
  Future<RewardedShowOutcome> showAndWait({
    void Function(AdPaidValue value)? onPaid,
  }) async {
    if (!FullScreenAdMutex.tryAcquireAd()) {
      return RewardedShowFailed(
        AdPresentationException(
          reason: AdPresentationFailureReason.invalidPresentationState,
          adUnitId: adUnitId,
          format: AdFormat.rewarded,
          message: 'Another full-screen ad or consent form is already active.',
          remediationHint:
              'Wait until the current full-screen experience closes before calling showAndWait().',
          documentationUri: Uri.parse('https://support.google.com/admob/answer/9905175'),
        ),
      );
    }
    final FullScreenContentCallback<RewardedAd>? prior =
        fullScreenContentCallback;
    final OnPaidEventCallback? priorPaid = onPaidEvent;
    if (onPaid != null) {
      onPaidEvent = (
        Ad ad,
        double valueMicros,
        PrecisionType precision,
        String currencyCode,
      ) {
        priorPaid?.call(ad, valueMicros, precision, currencyCode);
        onPaid(
          AdPaidValue(
            valueMicros: valueMicros.round(),
            precision: precision,
            currencyCode: currencyCode,
            responseInfo: ad.responseInfo,
          ),
        );
      };
    }

    RewardItem? earnedReward;
    final Completer<RewardedShowOutcome> completer =
        Completer<RewardedShowOutcome>();
    fullScreenContentCallback = FullScreenContentCallback<RewardedAd>(
      onAdShowedFullScreenContent: (RewardedAd ad) {
        prior?.onAdShowedFullScreenContent?.call(ad);
      },
      onAdImpression: (RewardedAd ad) {
        prior?.onAdImpression?.call(ad);
      },
      onAdClicked: (RewardedAd ad) {
        prior?.onAdClicked?.call(ad);
      },
      onAdWillDismissFullScreenContent: (RewardedAd ad) {
        prior?.onAdWillDismissFullScreenContent?.call(ad);
      },
      onAdDismissedFullScreenContent: (RewardedAd ad) {
        prior?.onAdDismissedFullScreenContent?.call(ad);
        FullScreenAdMutex.releaseAd();
        unawaited(ad.dispose());
        if (!completer.isCompleted) {
          if (earnedReward != null) {
            completer.complete(
              RewardedEarned(earnedReward!, responseInfo: ad.responseInfo),
            );
          } else {
            completer.complete(
              RewardedDismissedWithoutReward(responseInfo: ad.responseInfo),
            );
          }
        }
      },
      onAdFailedToShowFullScreenContent: (RewardedAd ad, AdError error) {
        prior?.onAdFailedToShowFullScreenContent?.call(ad, error);
        FullScreenAdMutex.releaseAd();
        unawaited(ad.dispose());
        if (!completer.isCompleted) {
          completer.complete(
            RewardedShowFailed(
              error.toPresentationException(
                adUnitId: ad.adUnitId,
                format: AdFormat.rewarded,
              ),
            ),
          );
        }
      },
    );

    try {
      await show(
        onUserEarnedReward: (AdWithoutView ad, RewardItem reward) {
          earnedReward = reward;
        },
      );
    } catch (e) {
      FullScreenAdMutex.releaseAd();
      unawaited(dispose());
      if (!completer.isCompleted) {
        completer.complete(
          RewardedShowFailed(
            AdPresentationException(
              reason: AdPresentationFailureReason.internalError,
              adUnitId: adUnitId,
              format: AdFormat.rewarded,
              message: e.toString(),
              remediationHint:
                  AdErrorNormalizer.remediationHintForPresentation(
                    AdPresentationFailureReason.internalError,
                  ),
              documentationUri: Uri.parse(
                'https://support.google.com/admob/answer/9905175',
              ),
            ),
          ),
        );
      }
    }
    return completer.future;
  }
}

/// Async presentation extension on [RewardedInterstitialAd].
extension RewardedInterstitialAdShowAndWait on RewardedInterstitialAd {
  /// Presents the rewarded interstitial ad, waits for dismissal or failure, and auto-disposes it.
  Future<RewardedShowOutcome> showAndWait({
    void Function(AdPaidValue value)? onPaid,
  }) async {
    if (!FullScreenAdMutex.tryAcquireAd()) {
      return RewardedShowFailed(
        AdPresentationException(
          reason: AdPresentationFailureReason.invalidPresentationState,
          adUnitId: adUnitId,
          format: AdFormat.rewardedInterstitial,
          message: 'Another full-screen ad or consent form is already active.',
          remediationHint:
              'Wait until the current full-screen experience closes before calling showAndWait().',
          documentationUri: Uri.parse('https://support.google.com/admob/answer/9905175'),
        ),
      );
    }
    final FullScreenContentCallback<RewardedInterstitialAd>? prior =
        fullScreenContentCallback;
    final OnPaidEventCallback? priorPaid = onPaidEvent;
    if (onPaid != null) {
      onPaidEvent = (
        Ad ad,
        double valueMicros,
        PrecisionType precision,
        String currencyCode,
      ) {
        priorPaid?.call(ad, valueMicros, precision, currencyCode);
        onPaid(
          AdPaidValue(
            valueMicros: valueMicros.round(),
            precision: precision,
            currencyCode: currencyCode,
            responseInfo: ad.responseInfo,
          ),
        );
      };
    }

    RewardItem? earnedReward;
    final Completer<RewardedShowOutcome> completer =
        Completer<RewardedShowOutcome>();
    fullScreenContentCallback =
        FullScreenContentCallback<RewardedInterstitialAd>(
          onAdShowedFullScreenContent: (RewardedInterstitialAd ad) {
            prior?.onAdShowedFullScreenContent?.call(ad);
          },
          onAdImpression: (RewardedInterstitialAd ad) {
            prior?.onAdImpression?.call(ad);
          },
          onAdClicked: (RewardedInterstitialAd ad) {
            prior?.onAdClicked?.call(ad);
          },
          onAdWillDismissFullScreenContent: (RewardedInterstitialAd ad) {
            prior?.onAdWillDismissFullScreenContent?.call(ad);
          },
          onAdDismissedFullScreenContent: (RewardedInterstitialAd ad) {
            prior?.onAdDismissedFullScreenContent?.call(ad);
            FullScreenAdMutex.releaseAd();
            unawaited(ad.dispose());
            if (!completer.isCompleted) {
              if (earnedReward != null) {
                completer.complete(
                  RewardedEarned(earnedReward!, responseInfo: ad.responseInfo),
                );
              } else {
                completer.complete(
                  RewardedDismissedWithoutReward(responseInfo: ad.responseInfo),
                );
              }
            }
          },
          onAdFailedToShowFullScreenContent:
              (RewardedInterstitialAd ad, AdError error) {
                prior?.onAdFailedToShowFullScreenContent?.call(ad, error);
                FullScreenAdMutex.releaseAd();
                unawaited(ad.dispose());
                if (!completer.isCompleted) {
                  completer.complete(
                    RewardedShowFailed(
                      error.toPresentationException(
                        adUnitId: ad.adUnitId,
                        format: AdFormat.rewardedInterstitial,
                      ),
                    ),
                  );
                }
              },
        );

    try {
      await show(
        onUserEarnedReward: (AdWithoutView ad, RewardItem reward) {
          earnedReward = reward;
        },
      );
    } catch (e) {
      FullScreenAdMutex.releaseAd();
      unawaited(dispose());
      if (!completer.isCompleted) {
        completer.complete(
          RewardedShowFailed(
            AdPresentationException(
              reason: AdPresentationFailureReason.internalError,
              adUnitId: adUnitId,
              format: AdFormat.rewardedInterstitial,
              message: e.toString(),
              remediationHint:
                  AdErrorNormalizer.remediationHintForPresentation(
                    AdPresentationFailureReason.internalError,
                  ),
              documentationUri: Uri.parse(
                'https://support.google.com/admob/answer/9905175',
              ),
            ),
          ),
        );
      }
    }
    return completer.future;
  }
}
