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

// ignore_for_file: deprecated_member_use_from_same_package

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart' as v10;
import 'package:google_mobile_ads_platform_interface/google_mobile_ads_platform_interface.dart';
import 'package:google_mobile_ads_platform_interface/testing.dart';
import 'package:google_mobile_ads_v9_compat/google_mobile_ads_v9_compat.dart';

void main() {
  late FakeGoogleAdsPlatform fake;

  setUp(() {
    v10.GoogleAds.instance.resetForTesting();
    fake = FakeGoogleAdsPlatform();
    GoogleAdsPlatform.instance = fake;
    v10.GoogleAds.instance.diagnostics.logDiagnosticCardsInDebug = false;
  });

  tearDown(() async {
    v10.GoogleAds.instance.resetForTesting();
    await fake.close();
  });

  test('MobileAds.instance.initialize bridges cleanly to v10 engine', () async {
    final InitializationStatus status = await MobileAds.instance.initialize();
    expect(status.adapterStatuses, isNotEmpty);
    expect(fake.initializeCount, 1);
  });

  test('InterstitialAd & RewardedAd v9 callback shims execute on v10 engine', () async {
    InterstitialAd? loadedInterstitial;
    await InterstitialAd.load(
      adUnitId: 'ca-app-pub-3940256099942544/1033173712',
      adLoadCallback: InterstitialAdLoadCallback(
        onAdLoaded: (InterstitialAd ad) => loadedInterstitial = ad,
        onAdFailedToLoad: (AdLoadException err) => fail('Unexpected: $err'),
      ),
    );
    expect(loadedInterstitial, isNotNull);
    await loadedInterstitial!.show();

    RewardItem? earned;
    RewardedAd? loadedRewarded;
    await RewardedAd.load(
      adUnitId: 'ca-app-pub-3940256099942544/5224354917',
      adLoadCallback: RewardedAdLoadCallback(
        onAdLoaded: (RewardedAd ad) => loadedRewarded = ad,
        onAdFailedToLoad: (AdLoadException err) => fail('Unexpected: $err'),
      ),
    );
    expect(loadedRewarded, isNotNull);
    await loadedRewarded!.show(
      onUserEarnedReward: (_, RewardItem reward) => earned = reward,
    );
    expect(earned, fake.defaultReward);
  });

  testWidgets('v9 BannerAd + AdWidget renders via v10 AnchoredBannerAd', (
    WidgetTester tester,
  ) async {
    bool loaded = false;
    final BannerAd banner = BannerAd(
      adUnitId: 'ca-app-pub-3940256099942544/9214589741',
      size: AdSize.banner,
      listener: BannerAdListener(onAdLoaded: (_) => loaded = true),
    );
    await banner.load();

    await tester.pumpWidget(
      MaterialApp(home: Scaffold(body: AdWidget(ad: banner))),
    );
    await tester.pumpAndSettle();

    expect(loaded, isTrue);
    expect(find.textContaining('FakeBanner'), findsOneWidget);
  });
}
