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

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_mobile_ads_devtools_extension/src/inspector_view.dart';

void main() {
  testWidgets('renders all 4 inspector tabs from snapshot JSON', (
    WidgetTester tester,
  ) async {
    final Map<String, dynamic> sampleSnapshot = <String, dynamic>{
      'activeAds': <Map<String, dynamic>>[
        <String, dynamic>{
          'adId': 1,
          'format': 'banner',
          'adUnitId': 'ca-app-pub-3940256099942544/6300978111',
          'mounted': false,
          'ageSeconds': 180,
          'suspectedLeak': true,
        },
      ],
      'preloadBuffers': <Map<String, dynamic>>[
        <String, dynamic>{
          'preloadId': 'level_complete',
          'adUnitId': 'ca-app-pub-3940256099942544/1033173712',
          'format': 'interstitial',
          'bufferSize': 2,
          'availableCount': 1,
          'winningAdapter': 'GoogleAdMob',
        },
      ],
      'events': <Map<String, dynamic>>[
        <String, dynamic>{
          'eventType': 'load_succeeded',
          'timestamp': '2026-11-30T12:00:00Z',
          'format': 'banner',
          'adUnitId': 'ca-app-pub-3940256099942544/6300978111',
          'latencyMs': 180,
          'winningAdapter': 'GoogleAdMob',
        },
      ],
      'consent': <String, dynamic>{
        'consentStatus': 'obtained',
        'canRequestAds': true,
        'privacyOptionsStatus': 'required',
      },
      'preflight': <String, dynamic>{
        'platform': 'android',
        'sdkStack': 'adsNextGenSdk',
        'sdkVersion': '1.5.0',
        'hasApplicationId': true,
        'findings': <Map<String, dynamic>>[],
      },
    };

    await tester.pumpWidget(
      MaterialApp(
        home: GoogleMobileAdsInspectorView(
          snapshot: sampleSnapshot,
          loading: false,
          autoRefresh: false,
          onToggleAutoRefresh: (_) {},
          onRefresh: () {},
          onCopySnapshot: () {},
          onResetConsent: () {},
          onOpenAdInspector: () {},
        ),
      ),
    );

    expect(find.textContaining('Active Ads (1 • 1 leaks)'), findsOneWidget);
    expect(find.text('SUSPECTED LEAK (call dispose)'), findsOneWidget);

    await tester.tap(find.text('Preloader Buffers (1)'));
    await tester.pumpAndSettle();
    expect(find.text('level_complete'), findsOneWidget);

    await tester.tap(find.text('Waterfall Timeline (1)'));
    await tester.pumpAndSettle();
    expect(find.textContaining('load_succeeded'), findsOneWidget);

    await tester.tap(find.text('Consent & Controls'));
    await tester.pumpAndSettle();
    expect(find.text('Open Ad Inspector on Device'), findsOneWidget);
  });
}
