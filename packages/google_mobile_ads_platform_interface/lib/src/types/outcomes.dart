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

import 'package:meta/meta.dart';

import 'ad_value.dart';
import 'errors.dart';
import 'response_info.dart';

/// Sealed Dart 3 result returned by every asynchronous ad load operation.
@immutable
sealed class AdLoadResult<T> {
  const AdLoadResult();

  bool get isLoaded => this is AdLoaded<T>;
  bool get isFailed => this is AdLoadFailed<T>;

  T? get valueOrNull => switch (this) {
        AdLoaded<T>(:final T ad) => ad,
        AdLoadFailed<T>() => null,
      };

  AdLoadException? get errorOrNull => switch (this) {
        AdLoaded<T>() => null,
        AdLoadFailed<T>(:final AdLoadException error) => error,
      };

  /// Returns the loaded ad or throws [AdLoadException].
  T getOrThrow() => switch (this) {
        AdLoaded<T>(:final T ad) => ad,
        AdLoadFailed<T>(:final AdLoadException error) => throw error,
      };
}

/// Successful ad load containing the loaded ad handle and response metadata.
final class AdLoaded<T> extends AdLoadResult<T> {
  const AdLoaded(
    this.ad, {
    this.responseInfo,
    this.latency = Duration.zero,
  });

  final T ad;
  final ResponseInfo? responseInfo;
  final Duration latency;
}

/// Failed ad load containing a canonical [AdLoadException].
final class AdLoadFailed<T> extends AdLoadResult<T> {
  const AdLoadFailed(this.error);

  final AdLoadException error;
}

/// Sealed outcome for Interstitial and App Open full-screen presentations.
@immutable
sealed class AdShowOutcome {
  const AdShowOutcome();
}

/// The full-screen ad was presented and dismissed by the user.
final class AdDismissed extends AdShowOutcome {
  const AdDismissed({
    this.responseInfo,
    this.paidValue,
    this.clicked = false,
    this.impressionRecorded = false,
  });

  final ResponseInfo? responseInfo;
  final AdValue? paidValue;
  final bool clicked;
  final bool impressionRecorded;
}

/// No preloaded ad was available to present.
final class AdNotAvailable extends AdShowOutcome {
  const AdNotAvailable({this.lastError});

  final AdLoadException? lastError;
}

/// Presenting the full-screen ad failed.
final class AdShowFailed extends AdShowOutcome {
  const AdShowFailed(this.error);

  final AdPresentationException error;
}

/// Sealed outcome for Rewarded and Rewarded Interstitial presentations.
@immutable
sealed class RewardedShowOutcome {
  const RewardedShowOutcome();
}

/// The user completed the rewarded experience and earned [reward].
final class RewardedEarned extends RewardedShowOutcome {
  const RewardedEarned(
    this.reward, {
    this.responseInfo,
    this.paidValue,
    this.clicked = false,
    this.impressionRecorded = false,
  });

  final RewardItem reward;
  final ResponseInfo? responseInfo;
  final AdValue? paidValue;
  final bool clicked;
  final bool impressionRecorded;
}

/// The rewarded ad was dismissed before the user earned a reward.
final class RewardedDismissedWithoutReward extends RewardedShowOutcome {
  const RewardedDismissedWithoutReward({
    this.responseInfo,
    this.paidValue,
    this.clicked = false,
    this.impressionRecorded = false,
  });

  final ResponseInfo? responseInfo;
  final AdValue? paidValue;
  final bool clicked;
  final bool impressionRecorded;
}

/// No preloaded rewarded ad was available to present.
final class RewardedNotAvailable extends RewardedShowOutcome {
  const RewardedNotAvailable({this.lastError});

  final AdLoadException? lastError;
}

/// Presenting the rewarded ad failed.
final class RewardedShowFailed extends RewardedShowOutcome {
  const RewardedShowFailed(this.error);

  final AdPresentationException error;
}
