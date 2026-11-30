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

import 'package:google_mobile_ads_platform_interface/google_mobile_ads_platform_interface.dart';
import 'package:meta/meta.dart';

/// Consent orchestration strategy passed to `GoogleAds.instance.start()`.
@immutable
final class ConsentConfig {
  const ConsentConfig.auto({
    this.requestOptions = const ConsentRequestOptions(),
    this.failOpenOnConsentError = true,
  }) : enabled = true;

  const ConsentConfig.disabled()
      : enabled = false,
        requestOptions = const ConsentRequestOptions(),
        failOpenOnConsentError = true;

  final bool enabled;
  final ConsentRequestOptions requestOptions;
  final bool failOpenOnConsentError;
}
