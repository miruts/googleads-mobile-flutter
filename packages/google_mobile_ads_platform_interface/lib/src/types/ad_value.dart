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

/// Precision level of impression-level ad revenue.
enum ValuePrecision {
  unknown,
  estimated,
  publisherProvided,
  precise,
}

/// Impression-level revenue normalized to integer micros on Android and iOS.
@immutable
final class AdValue {
  const AdValue({
    required this.valueMicros,
    required this.precision,
    required this.currencyCode,
  });

  final int valueMicros;
  final ValuePrecision precision;
  final String currencyCode;

  /// Revenue value in major currency units (e.g. USD).
  double get value => valueMicros / 1000000.0;

  @override
  bool operator ==(Object other) {
    return other is AdValue &&
        other.valueMicros == valueMicros &&
        other.precision == precision &&
        other.currencyCode == currencyCode;
  }

  @override
  int get hashCode => Object.hash(valueMicros, precision, currencyCode);

  @override
  String toString() =>
      'AdValue($valueMicros micros $currencyCode, ${precision.name})';
}

/// Reward granted by a rewarded or rewarded interstitial ad.
@immutable
final class RewardItem {
  const RewardItem({
    required this.amount,
    required this.type,
  });

  final int amount;
  final String type;

  @override
  bool operator ==(Object other) {
    return other is RewardItem && other.amount == amount && other.type == type;
  }

  @override
  int get hashCode => Object.hash(amount, type);

  @override
  String toString() => 'RewardItem($amount $type)';
}

/// Initialization state of a mediation adapter.
enum AdapterInitializationState {
  notReady,
  ready,
}

/// Initialization result for a single mediation adapter.
@immutable
final class AdapterInitStatus {
  const AdapterInitStatus({
    required this.state,
    required this.description,
    required this.latencyMillis,
  });

  final AdapterInitializationState state;
  final String description;
  final int latencyMillis;
}

/// SDK initialization result across all registered mediation adapters.
@immutable
final class InitializationStatus {
  const InitializationStatus({
    required this.adapterStatuses,
  });

  final Map<String, AdapterInitStatus> adapterStatuses;
}
