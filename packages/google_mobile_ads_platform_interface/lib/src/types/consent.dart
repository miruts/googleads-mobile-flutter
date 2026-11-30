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

/// Normalized UMP consent status across Android and iOS.
enum ConsentStatus {
  unknown,
  notRequired,
  required,
  obtained,
}

/// Whether the app must surface a privacy options entry point.
enum PrivacyOptionsRequirementStatus {
  unknown,
  notRequired,
  required,
}

/// Simulated geography for testing UMP forms in debug builds.
enum DebugGeography {
  disabled,
  eea,
  regulatedUsState,
  other,
}

/// Parameters for requesting a UMP consent info update.
@immutable
final class ConsentRequestOptions {
  const ConsentRequestOptions({
    this.tagForUnderAgeOfConsent = false,
    this.debugGeography = DebugGeography.disabled,
    this.testDeviceHashedIds = const <String>[],
  });

  final bool tagForUnderAgeOfConsent;
  final DebugGeography debugGeography;
  final List<String> testDeviceHashedIds;
}

/// Point-in-time snapshot of UMP consent state.
@immutable
final class ConsentSnapshot {
  const ConsentSnapshot({
    required this.canRequestAds,
    required this.status,
    required this.privacyOptionsStatus,
  });

  final bool canRequestAds;
  final ConsentStatus status;
  final PrivacyOptionsRequirementStatus privacyOptionsStatus;
}
