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

import 'ad_format.dart';
import 'ad_value.dart';
import 'errors.dart';
import 'response_info.dart';

/// Application foreground/background state reported by native lifecycle hooks.
enum AppState {
  foreground,
  background,
}

/// Severity of a startup configuration preflight finding.
enum PreflightSeverity {
  info,
  warning,
  error,
}

/// Single configuration check finding from native startup preflight.
@immutable
final class PreflightIssue {
  const PreflightIssue({
    required this.code,
    required this.severity,
    required this.message,
    required this.remediation,
  });

  final String code;
  final PreflightSeverity severity;
  final String message;
  final String remediation;
}

/// Native platform startup configuration check result.
@immutable
final class PreflightCheckResult {
  const PreflightCheckResult({
    required this.hasApplicationId,
    this.applicationId,
    this.skAdNetworkCount = 0,
    this.issues = const <PreflightIssue>[],
  });

  final bool hasApplicationId;
  final String? applicationId;
  final int skAdNetworkCount;
  final List<PreflightIssue> issues;

  bool get hasErrors =>
      issues.any((PreflightIssue i) => i.severity == PreflightSeverity.error);
}

/// Sealed runtime events emitted by an active ad handle.
@immutable
sealed class AdLifecycleEvent {
  const AdLifecycleEvent();
}

final class AdImpressionEvent extends AdLifecycleEvent {
  const AdImpressionEvent();
}

final class AdClickedEvent extends AdLifecycleEvent {
  const AdClickedEvent();
}

final class AdPaidEvent extends AdLifecycleEvent {
  const AdPaidEvent(this.value);

  final AdValue value;
}

final class AdOpenedEvent extends AdLifecycleEvent {
  const AdOpenedEvent();
}

final class AdClosedEvent extends AdLifecycleEvent {
  const AdClosedEvent();
}

final class AdShowedEvent extends AdLifecycleEvent {
  const AdShowedEvent();
}

final class AdDismissedEvent extends AdLifecycleEvent {
  const AdDismissedEvent();
}

final class AdFailedToShowEvent extends AdLifecycleEvent {
  const AdFailedToShowEvent(this.error);

  final AdPresentationException error;
}

final class AdEarnedRewardEvent extends AdLifecycleEvent {
  const AdEarnedRewardEvent(this.reward);

  final RewardItem reward;
}

final class AdAppEvent extends AdLifecycleEvent {
  const AdAppEvent({required this.name, required this.data});

  final String name;
  final String data;
}

final class AdHeightChangedEvent extends AdLifecycleEvent {
  const AdHeightChangedEvent(this.height);

  final double height;
}

/// Sealed events streamed by native `*AdPreloader` implementations.
@immutable
sealed class PreloadEvent {
  const PreloadEvent({
    required this.preloadId,
    required this.format,
  });

  final String preloadId;
  final PreloadableAdFormat format;
}

final class AdPreloadedEvent extends PreloadEvent {
  const AdPreloadedEvent({
    required super.preloadId,
    required super.format,
    this.responseInfo,
  });

  final ResponseInfo? responseInfo;
}

final class AdFailedToPreloadEvent extends PreloadEvent {
  const AdFailedToPreloadEvent({
    required super.preloadId,
    required super.format,
    required this.error,
  });

  final AdLoadException error;
}

final class AdsExhaustedEvent extends PreloadEvent {
  const AdsExhaustedEvent({
    required super.preloadId,
    required super.format,
  });
}
