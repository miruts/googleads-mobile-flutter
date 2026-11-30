// Copyright 2024 Google LLC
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

import 'package:google_mobile_ads/google_mobile_ads.dart';

/// Extra information sent to the AppLovin adapter through a unified [AdRequest].
final class AppLovinMediationExtras extends MediationExtras {
  AppLovinMediationExtras({required this.isMuted})
      : super(
          androidClassName:
              'io.flutter.plugins.googlemobileads.mediation.gma_mediation_applovin.AppLovinFlutterMediationExtras',
          iosClassName: 'AppLovinFlutterMediationExtras',
          extras: <String, Object>{'isMuted': isMuted},
        );

  final bool isMuted;
}
