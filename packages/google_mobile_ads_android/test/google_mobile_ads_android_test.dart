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
import 'package:google_mobile_ads_android/google_mobile_ads_android.dart';
import 'package:google_mobile_ads_android/src/google_ads_api.g.dart';
import 'package:google_mobile_ads_android/src/wire_codecs.dart';
import 'package:google_mobile_ads_platform_interface/google_mobile_ads_platform_interface.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('Android wire codecs & Pigeon registration', () {
    test('registers GoogleMobileAdsAndroid as platform instance', () {
      GoogleMobileAdsAndroid.registerWith();
      expect(GoogleAdsPlatform.instance, isA<GoogleMobileAdsAndroid>());
    });

    test('serializes unified AdRequest with GAM options and placementId', () {
      const AdRequest request = AdRequest(
        keywords: <String>['games', 'puzzle'],
        contentUrl: 'https://example.com',
        nonPersonalizedAds: true,
        adMobExtras: <String, String>{'collapsible': 'bottom'},
        adManager: AdManagerOptions(
          customTargeting: <String, String>{'tier': 'gold'},
          customTargetingLists: <String, List<String>>{
            'genres': <String>['rpg', 'indie'],
          },
          publisherProvidedId: 'ppid-123',
          categoryExclusions: <String>['gambling'],
        ),
        placementId: 9001,
      );

      final Map<String, Object?> wire = adRequestToMap(request);
      expect(wire['keywords'], <String>['games', 'puzzle']);
      expect(wire['nonPersonalizedAds'], isTrue);
      expect(wire['placementId'], 9001);
      final Map<String, Object?> gam = wire['adManager']! as Map<String, Object?>;
      expect(gam['publisherProvidedId'], 'ppid-123');
      expect(gam['customTargeting'], <String, String>{'tier': 'gold'});
    });

    test('maps Android Decagon error payload to canonical AdLoadException', () {
      final AdLoadException ex = loadExceptionFromMap(
        errorMap: <Object?, Object?>{
          'code': 3,
          'domain': 'com.google.android.libraries.ads.mobile.sdk',
          'message': 'No fill from Decagon',
          'responseInfo': <Object?, Object?>{
            'responseId': 'decagon-resp-1',
            'adapterResponses': <Object?>[
              <Object?, Object?>{
                'adapterClassName': 'AdMobAdapter',
                'adSourceName': 'AdMob',
                'latencyMillis': 95,
                'error': <Object?, Object?>{
                  'code': 3,
                  'domain': 'com.google.android.libraries.ads.mobile.sdk',
                  'message': 'No fill',
                },
              },
            ],
          },
        },
        adUnitId: 'ca-app-pub-3940256099942544/1033173712',
        format: AdFormat.interstitial,
        latency: const Duration(milliseconds: 95),
      );

      expect(ex.reason, AdLoadFailureReason.noFill);
      expect(ex.waterfall?.attempts, hasLength(1));
      expect(ex.isRetryableByPreloader, isTrue);
    });

    test('round-trips RequestConfiguration enums without legacy TFCD/TFUA ints', () {
      const RequestConfiguration config = RequestConfiguration(
        maxAdContentRating: MaxAdContentRating.pg,
        ageRestrictedTreatment: AgeRestrictedTreatment.teen,
        testDeviceIds: <String>['TEST-DEVICE-1'],
        publisherPrivacyPersonalizationState:
            PublisherPrivacyPersonalizationState.disabled,
      );
      final WireRequestConfiguration wire = toWireRequestConfig(config);
      final RequestConfiguration decoded = fromWireRequestConfig(wire);
      expect(decoded.maxAdContentRating, MaxAdContentRating.pg);
      expect(decoded.ageRestrictedTreatment, AgeRestrictedTreatment.teen);
      expect(decoded.testDeviceIds, <String>['TEST-DEVICE-1']);
      expect(
        decoded.publisherPrivacyPersonalizationState,
        PublisherPrivacyPersonalizationState.disabled,
      );
    });

    test('forwards appStateChanged callbacks onto appStateStream', () async {
      final GoogleMobileAdsAndroid android = GoogleMobileAdsAndroid();
      final Future<AppState> next = android.appStateStream.first;
      android.onAppStateChanged(WireAppState.background);
      expect(await next, AppState.background);
    });

    test('forwards onAdaptersInitialized onto adapterInitializationStream', () async {
      final GoogleMobileAdsAndroid android = GoogleMobileAdsAndroid();
      final Future<InitializationStatus> next =
          android.adapterInitializationStream.first;
      android.onAdaptersInitialized(
        WireInitializationStatus(
          adapterStatuses: <String, WireAdapterInitStatus>{
            'AdMob': WireAdapterInitStatus(
              state: WireAdapterInitState.ready,
              description: 'Ready',
              latencyMillis: 14,
            ),
          },
        ),
      );
      final InitializationStatus decoded = await next;
      expect(decoded.adapterStatuses['AdMob']?.state, AdapterInitializationState.ready);
      expect(decoded.adapterStatuses['AdMob']?.latencyMillis, 14);
    });
  });
}
