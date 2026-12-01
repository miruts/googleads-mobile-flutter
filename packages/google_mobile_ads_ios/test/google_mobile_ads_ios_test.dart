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

import 'package:flutter_test/flutter_test.dart';
import 'package:google_mobile_ads_ios/google_mobile_ads_ios.dart';
import 'package:google_mobile_ads_ios/src/google_ads_api.g.dart';
import 'package:google_mobile_ads_ios/src/wire_codecs.dart';
import 'package:google_mobile_ads_platform_interface/google_mobile_ads_platform_interface.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('iOS Nonagon Swift wire codecs & Pigeon registration', () {
    test('registers GoogleMobileAdsIos as platform instance', () {
      GoogleMobileAdsIos.registerWith();
      expect(GoogleAdsPlatform.instance, isA<GoogleMobileAdsIos>());
    });

    test('normalizes iOS GADErrorCode=1 to noFill and GADErrorCode=3 to serverError', () {
      final AdLoadException noFill = loadExceptionFromIosMap(
        errorMap: <Object?, Object?>{
          'code': 1,
          'domain': 'com.google.admob',
          'message': 'Request Error: No ad to show.',
        },
        adUnitId: 'ca-app-pub-3940256099942544/4411468910',
        format: AdFormat.interstitial,
        latency: const Duration(milliseconds: 110),
      );
      expect(noFill.reason, AdLoadFailureReason.noFill);

      final AdLoadException serverErr = loadExceptionFromIosMap(
        errorMap: <Object?, Object?>{
          'code': 3,
          'domain': 'com.google.admob',
          'message': 'Server Error.',
        },
        adUnitId: 'ca-app-pub-3940256099942544/4411468910',
        format: AdFormat.banner,
        latency: const Duration(milliseconds: 80),
      );
      expect(serverErr.reason, AdLoadFailureReason.serverError);
    });

    test('forwards iOS foreground/background notifications to appStateStream', () async {
      final GoogleMobileAdsIos ios = GoogleMobileAdsIos();
      final Future<AppState> next = ios.appStateStream.first;
      ios.onAppStateChanged(WireAppState.foreground);
      expect(await next, AppState.foreground);
    });

    test('forwards onAdaptersInitialized onto adapterInitializationStream', () async {
      final GoogleMobileAdsIos ios = GoogleMobileAdsIos();
      final Future<InitializationStatus> next =
          ios.adapterInitializationStream.first;
      ios.onAdaptersInitialized(
        WireInitializationStatus(
          adapterStatuses: <String, WireAdapterInitStatus>{
            'GADMobileAds': WireAdapterInitStatus(
              state: WireAdapterInitState.ready,
              statusDescription: 'Ready',
              latencyMillis: 9,
            ),
          },
        ),
      );
      final InitializationStatus decoded = await next;
      expect(
        decoded.adapterStatuses['GADMobileAds']?.state,
        AdapterInitializationState.ready,
      );
    });
  });
}
