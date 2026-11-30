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

/// Maximum ad content rating filter.
enum MaxAdContentRating {
  unspecified(''),
  g('G'),
  pg('PG'),
  t('T'),
  ma('MA');

  const MaxAdContentRating(this.wireValue);

  final String wireValue;

  static MaxAdContentRating fromWireValue(String? value) {
    return switch (value) {
      'G' => MaxAdContentRating.g,
      'PG' => MaxAdContentRating.pg,
      'T' => MaxAdContentRating.t,
      'MA' => MaxAdContentRating.ma,
      _ => MaxAdContentRating.unspecified,
    };
  }
}

/// Age-restricted treatment replacing legacy TFCD/TFUA integer flags.
enum AgeRestrictedTreatment {
  unspecified,
  child,
  teen,
}

/// Publisher privacy personalization override.
enum PublisherPrivacyPersonalizationState {
  defaultState,
  enabled,
  disabled,
}

/// Global request configuration applied to all ad requests.
@immutable
final class RequestConfiguration {
  const RequestConfiguration({
    this.maxAdContentRating = MaxAdContentRating.unspecified,
    this.ageRestrictedTreatment = AgeRestrictedTreatment.unspecified,
    this.testDeviceIds = const <String>[],
    this.publisherPrivacyPersonalizationState =
        PublisherPrivacyPersonalizationState.defaultState,
  });

  final MaxAdContentRating maxAdContentRating;
  final AgeRestrictedTreatment ageRestrictedTreatment;
  final List<String> testDeviceIds;
  final PublisherPrivacyPersonalizationState
      publisherPrivacyPersonalizationState;

  RequestConfiguration copyWith({
    MaxAdContentRating? maxAdContentRating,
    AgeRestrictedTreatment? ageRestrictedTreatment,
    List<String>? testDeviceIds,
    PublisherPrivacyPersonalizationState? publisherPrivacyPersonalizationState,
  }) {
    return RequestConfiguration(
      maxAdContentRating: maxAdContentRating ?? this.maxAdContentRating,
      ageRestrictedTreatment:
          ageRestrictedTreatment ?? this.ageRestrictedTreatment,
      testDeviceIds: testDeviceIds ?? this.testDeviceIds,
      publisherPrivacyPersonalizationState:
          publisherPrivacyPersonalizationState ??
              this.publisherPrivacyPersonalizationState,
    );
  }
}
