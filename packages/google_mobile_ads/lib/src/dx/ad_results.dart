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

import '../ad_containers.dart';
import '../ad_listeners.dart';
import '../diagnostics/ad_exceptions.dart';

/// Sealed result returned by `loadResult()` methods without throwing on runtime NoFill.
sealed class AdLoadResult<T extends Ad> {
  /// Creates an [AdLoadResult].
  const AdLoadResult();

  /// True when the ad loaded successfully.
  bool get isSuccess => this is AdLoaded<T>;

  /// Loaded ad instance if successful, otherwise `null`.
  T? get adOrNull => switch (this) {
    AdLoaded<T>(:final T ad) => ad,
    AdLoadFailed<T>() => null,
  };

  /// Load error if failed, otherwise `null`.
  AdLoadException? get errorOrNull => switch (this) {
    AdLoaded<T>() => null,
    AdLoadFailed<T>(:final AdLoadException error) => error,
  };

  /// Returns the loaded ad or throws the underlying [AdLoadException].
  T getOrThrow() => switch (this) {
    AdLoaded<T>(:final T ad) => ad,
    AdLoadFailed<T>(:final AdLoadException error) => throw error,
  };
}

/// Successful ad load containing the loaded [ad] and measured [latency].
final class AdLoaded<T extends Ad> extends AdLoadResult<T> {
  /// Creates an [AdLoaded] result.
  const AdLoaded(this.ad, {this.latency = Duration.zero});

  /// Loaded ad instance.
  final T ad;

  /// End-to-end load duration.
  final Duration latency;
}

/// Failed ad load containing the normalized [error].
final class AdLoadFailed<T extends Ad> extends AdLoadResult<T> {
  /// Creates an [AdLoadFailed] result.
  const AdLoadFailed(this.error);

  /// Normalized cross-platform load failure.
  final AdLoadException error;
}

/// Sealed outcome of presenting a non-rewarded full-screen ad (`Interstitial`, `AppOpen`).
sealed class AdShowOutcome {
  /// Creates an [AdShowOutcome].
  const AdShowOutcome();
}

/// Ad was presented and subsequently dismissed by the user.
final class AdShownAndDismissed extends AdShowOutcome {
  /// Creates an [AdShownAndDismissed] outcome.
  const AdShownAndDismissed({this.responseInfo});

  /// Loaded ad's [ResponseInfo], if available.
  final ResponseInfo? responseInfo;
}

/// No ready ad was available to present.
final class AdNotAvailable extends AdShowOutcome {
  /// Creates an [AdNotAvailable] outcome.
  const AdNotAvailable({this.lastError});

  /// Most recent load/preload error, if known.
  final AdLoadException? lastError;
}

/// Presenting the ad failed with a normalized [AdPresentationException].
final class AdShowFailed extends AdShowOutcome {
  /// Creates an [AdShowFailed] outcome.
  const AdShowFailed(this.error);

  /// Presentation error details.
  final AdPresentationException error;
}

/// Sealed outcome of presenting a rewarded full-screen ad (`Rewarded`, `RewardedInterstitial`).
sealed class RewardedShowOutcome {
  /// Creates a [RewardedShowOutcome].
  const RewardedShowOutcome();
}

/// User completed the rewarded experience and earned [reward].
final class RewardedEarned extends RewardedShowOutcome {
  /// Creates a [RewardedEarned] outcome.
  const RewardedEarned(this.reward, {this.responseInfo});

  /// Earned reward item.
  final RewardItem reward;

  /// Loaded ad's [ResponseInfo], if available.
  final ResponseInfo? responseInfo;
}

/// Ad was dismissed before the user earned a reward.
final class RewardedDismissedWithoutReward extends RewardedShowOutcome {
  /// Creates a [RewardedDismissedWithoutReward] outcome.
  const RewardedDismissedWithoutReward({this.responseInfo});

  /// Loaded ad's [ResponseInfo], if available.
  final ResponseInfo? responseInfo;
}

/// No ready rewarded ad was available to present.
final class RewardedAdNotAvailable extends RewardedShowOutcome {
  /// Creates a [RewardedAdNotAvailable] outcome.
  const RewardedAdNotAvailable({this.lastError});

  /// Most recent load/preload error, if known.
  final AdLoadException? lastError;
}

/// Presenting the rewarded ad failed with a normalized [AdPresentationException].
final class RewardedShowFailed extends RewardedShowOutcome {
  /// Creates a [RewardedShowFailed] outcome.
  const RewardedShowFailed(this.error);

  /// Presentation error details.
  final AdPresentationException error;
}

/// Normalized impression-level ad revenue payload.
class AdPaidValue {
  /// Creates an [AdPaidValue].
  const AdPaidValue({
    required this.valueMicros,
    required this.precision,
    required this.currencyCode,
    this.responseInfo,
  });

  /// Estimated revenue in micro-units (1,000,000 micros = 1 currency unit).
  final int valueMicros;

  /// Revenue precision reported by the SDK.
  final PrecisionType precision;

  /// ISO 4217 currency code.
  final String currencyCode;

  /// Associated [ResponseInfo], if available.
  final ResponseInfo? responseInfo;
}
