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
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';
import 'package:google_mobile_ads/src/ad_instance_manager.dart';
import 'package:google_mobile_ads/src/ump/user_messaging_codec.dart';

Future<void> _sendAdEvent(Map<String, Object?> args) async {
  final ByteData data = StandardMethodCodec(AdMessageCodec()).encodeMethodCall(
    MethodCall('onAdEvent', args),
  );
  await TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
      .handlePlatformMessage(
        'plugins.flutter.io/google_mobile_ads',
        data,
        (ByteData? _) {},
      );
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final List<MethodCall> adLog = <MethodCall>[];
  final List<MethodCall> umpLog = <MethodCall>[];

  setUp(() {
    adLog.clear();
    umpLog.clear();
    AdDiagnostics.instance.reset();
    FullScreenAdMutex.reset();
    instanceManager = AdInstanceManager('plugins.flutter.io/google_mobile_ads');

    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(instanceManager.channel, (
          MethodCall call,
        ) async {
          adLog.add(call);
          switch (call.method) {
            case 'MobileAds#initialize':
              return InitializationStatus(<String, AdapterStatus>{});
            case 'MobileAds#updateRequestConfiguration':
            case 'loadBannerAd':
            case 'loadNativeAd':
            case 'loadInterstitialAd':
            case 'loadRewardedAd':
            case 'loadRewardedInterstitialAd':
            case 'loadAppOpenAd':
            case 'showAdWithoutView':
            case 'disposeAd':
            case 'setImmersiveMode':
            case 'MobileAds#startPreloading':
            case 'MobileAds#destroyPreloader':
              return null;
            case 'MobileAds#getNumAdsAvailable':
              return 0;
            case 'MobileAds#checkConfiguration':
              return <String, Object?>{
                'platform': 'android',
                'sdkStack': 'playServices',
                'sdkVersion': '25.5.0',
                'hasApplicationId': true,
                'applicationId': 'ca-app-pub-3940256099942544~3347511713',
              };
            case 'AdSize#getLargeAnchoredAdaptiveBannerAdSize':
              return 65;
            case 'getAdSize':
              return const AdSize(width: 360, height: 220);
            case 'getNativeAdIntrinsicHeight':
              return 280.0;
            default:
              return null;
          }
        });
  });

  group('AdUnitId & AdLoadResult', () {
    test('AdUnitId resolves per platform and supports debug test-ID safety', () {
      const AdUnitId unit = AdUnitId.platform(
        android: 'ca-app-pub-live/android',
        ios: 'ca-app-pub-live/ios',
      );
      expect(unit.resolve(platform: TargetPlatform.android), 'ca-app-pub-live/android');
      expect(unit.resolve(platform: TargetPlatform.iOS), 'ca-app-pub-live/ios');

      expect(
        unit.resolve(
          platform: TargetPlatform.android,
          format: AdFormat.banner,
          useTestIdsInDebug: true,
        ),
        AdUnitId.testBanner.android,
      );
      expect(
        unit.resolve(
          platform: TargetPlatform.iOS,
          format: AdFormat.interstitial,
          useTestIdsInDebug: true,
        ),
        AdUnitId.testInterstitial.ios,
      );
    });

    test('AdLoadResult.getOrThrow returns ad or throws AdLoadException', () {
      final AdLoadException failure = AdLoadException(
        reason: AdLoadFailureReason.noFill,
        adUnitId: 'unit',
        format: AdFormat.interstitial,
        latency: const Duration(milliseconds: 50),
        message: 'No fill',
        remediationHint: 'Wait',
        documentationUri: Uri.parse('https://developers.google.com/admob'),
      );
      final AdLoadResult<InterstitialAd> failedResult =
          AdLoadFailed<InterstitialAd>(failure);
      expect(failedResult.isSuccess, isFalse);
      expect(failedResult.adOrNull, isNull);
      expect(failedResult.errorOrNull, failure);
      expect(() => failedResult.getOrThrow(), throwsA(same(failure)));
    });
  });

  group('Async loadResult & showAndWait + v9 bug fixes', () {
    test('InterstitialAd.loadResult and showAndWait auto-dispose on dismiss', () async {
      final Future<AdLoadResult<InterstitialAd>> loadFuture =
          InterstitialAd.loadResult(adUnitId: AdUnitId.testInterstitial);

      await Future<void>.delayed(Duration.zero);
      final MethodCall loadCall = adLog.firstWhere(
        (MethodCall c) => c.method == 'loadInterstitialAd',
      );
      final int adId = (loadCall.arguments as Map<dynamic, dynamic>)['adId'] as int;

      await _sendAdEvent(<String, Object?>{
        'adId': adId,
        'eventName': 'onAdLoaded',
      });

      final AdLoadResult<InterstitialAd> result = await loadFuture;
      final InterstitialAd ad = result.getOrThrow();

      AdPaidValue? paidValue;
      final Future<AdShowOutcome> showFuture = ad.showAndWait(
        onPaid: (AdPaidValue v) => paidValue = v,
      );
      await Future<void>.delayed(Duration.zero);

      await _sendAdEvent(<String, Object?>{
        'adId': adId,
        'eventName': 'onPaidEvent',
        'valueMicros': 2500,
        'precision': 3,
        'currencyCode': 'USD',
      });
      await _sendAdEvent(<String, Object?>{
        'adId': adId,
        'eventName': 'onAdDismissedFullScreenContent',
      });

      final AdShowOutcome outcome = await showFuture;
      expect(outcome, isA<AdShownAndDismissed>());
      expect(paidValue?.valueMicros, 2500);
      expect(adLog.any((MethodCall c) => c.method == 'disposeAd'), isTrue);
    });

    test('RewardedAd.loadResult populates pre-show rewardItem and returns RewardedEarned', () async {
      final Future<AdLoadResult<RewardedAd>> loadFuture =
          RewardedAd.loadResult(adUnitId: AdUnitId.testRewarded);

      await Future<void>.delayed(Duration.zero);
      final MethodCall loadCall = adLog.firstWhere(
        (MethodCall c) => c.method == 'loadRewardedAd',
      );
      final int adId = (loadCall.arguments as Map<dynamic, dynamic>)['adId'] as int;

      await _sendAdEvent(<String, Object?>{
        'adId': adId,
        'eventName': 'onAdLoaded',
        'rewardItem': RewardItem(50, 'gems'),
      });

      final RewardedAd ad = (await loadFuture).getOrThrow();
      expect(ad.rewardItem?.amount, 50);
      expect(ad.rewardItem?.type, 'gems');

      final Future<RewardedShowOutcome> showFuture = ad.showAndWait();
      await Future<void>.delayed(Duration.zero);

      await _sendAdEvent(<String, Object?>{
        'adId': adId,
        'eventName': 'onRewardedAdUserEarnedReward',
        'rewardItem': RewardItem(50, 'gems'),
      });
      await _sendAdEvent(<String, Object?>{
        'adId': adId,
        'eventName': 'onAdDismissedFullScreenContent',
      });

      final RewardedShowOutcome outcome = await showFuture;
      expect(outcome, isA<RewardedEarned>());
      expect((outcome as RewardedEarned).reward.amount, 50);
      expect(adLog.any((MethodCall c) => c.method == 'disposeAd'), isTrue);
    });

    test('AppOpenAd disposes automatically on onAdFailedToLoad', () async {
      final Future<AdLoadResult<AppOpenAd>> loadFuture =
          AppOpenAd.loadResult(adUnitId: AdUnitId.testAppOpen);

      await Future<void>.delayed(Duration.zero);
      final MethodCall loadCall = adLog.firstWhere(
        (MethodCall c) => c.method == 'loadAppOpenAd',
      );
      final int adId = (loadCall.arguments as Map<dynamic, dynamic>)['adId'] as int;

      await _sendAdEvent(<String, Object?>{
        'adId': adId,
        'eventName': 'onAdFailedToLoad',
        'loadAdError': LoadAdError(
          3,
          'com.google.android.gms.ads',
          'No fill',
          null,
        ),
      });

      final AdLoadResult<AppOpenAd> result = await loadFuture;
      expect(result, isA<AdLoadFailed<AppOpenAd>>());
      expect(
        adLog.any(
          (MethodCall c) =>
              c.method == 'disposeAd' &&
              (c.arguments as Map<dynamic, dynamic>)['adId'] == adId,
        ),
        isTrue,
      );
    });
  });

  group('MobileAds.bootstrap', () {
    test('deduplicates cold-start initialize() and warms up placements', () async {
      final MethodChannel umpChannel = MethodChannel(
        'plugins.flutter.io/google_mobile_ads/ump',
        StandardMethodCodec(UserMessagingCodec()),
      );
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(umpChannel, (MethodCall call) async {
            umpLog.add(call);
            switch (call.method) {
              case 'ConsentInformation#canRequestAds':
                return true;
              case 'ConsentInformation#requestConsentInfoUpdate':
              case 'ConsentForm#loadAndShowConsentFormIfRequired':
                return null;
              case 'ConsentInformation#getConsentStatus':
                return 3; // obtained
              case 'ConsentInformation#getPrivacyOptionsRequirementStatus':
                return 1; // required
              default:
                return null;
            }
          });

      final InterstitialPlacement placement = InterstitialPlacement(
        adUnitId: AdUnitId.testInterstitial,
      );
      final BootstrapResult result = await MobileAds.bootstrap(
        requestConfiguration: RequestConfiguration(
          testDeviceIds: const <String>['TEST-DEVICE-1'],
        ),
        preload: <AdPlacement<dynamic>>[placement],
      );

      expect(result.sdkInitialized, isTrue);
      expect(result.canRequestAds, isTrue);
      expect(result.isPrivacyOptionsRequired, isTrue);
      expect(result.preloadedPlacements, contains(placement));
      expect(result.preflightReport?.hasErrors, isFalse);

      // Cold-start race guard: initialize() must be called only ONCE.
      final int initCalls = adLog
          .where((MethodCall c) => c.method == 'MobileAds#initialize')
          .length;
      expect(initCalls, 1);

      await placement.dispose();
    });
  });

  group('Declarative Widgets & AdWidget.didUpdateWidget fix', () {
    testWidgets('AdWidget safely swaps ads via didUpdateWidget without crashing', (
      WidgetTester tester,
    ) async {
      final BannerAd ad1 = BannerAd(
        size: AdSize.banner,
        adUnitId: 'unit-1',
        listener: const BannerAdListener(),
        request: const AdRequest(),
      );
      final BannerAd ad2 = BannerAd(
        size: AdSize.banner,
        adUnitId: 'unit-2',
        listener: const BannerAdListener(),
        request: const AdRequest(),
      );
      await ad1.load();
      await ad2.load();

      final ValueNotifier<BannerAd> currentAd = ValueNotifier<BannerAd>(ad1);
      await tester.pumpWidget(
        MaterialApp(
          home: ValueListenableBuilder<BannerAd>(
            valueListenable: currentAd,
            builder: (_, BannerAd ad, __) => SizedBox(
              width: 320,
              height: 50,
              child: AdWidget(ad: ad),
            ),
          ),
        ),
      );
      final int ad1Id = instanceManager.adIdFor(ad1)!;
      final int ad2Id = instanceManager.adIdFor(ad2)!;
      expect(instanceManager.isWidgetAdIdMounted(ad1Id), isTrue);
      expect(instanceManager.isWidgetAdIdMounted(ad2Id), isFalse);

      currentAd.value = ad2;
      await tester.pump();
      expect(instanceManager.isWidgetAdIdMounted(ad1Id), isFalse);
      expect(instanceManager.isWidgetAdIdMounted(ad2Id), isTrue);

      await tester.pumpWidget(const SizedBox.shrink());
      expect(instanceManager.isWidgetAdIdMounted(ad2Id), isFalse);
      await ad1.dispose();
      await ad2.dispose();
    });

    testWidgets('AnchoredBannerAdWidget loads adaptive width, reloads on resize, and disposes', (
      WidgetTester tester,
    ) async {
      final ValueNotifier<double> widthNotifier = ValueNotifier<double>(360);
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: ValueListenableBuilder<double>(
              valueListenable: widthNotifier,
              builder: (_, double width, __) => SizedBox(
                width: width,
                child: const AnchoredBannerAdWidget(
                  adUnitId: AdUnitId.testBanner,
                  reloadDebounce: Duration.zero,
                  showDebugOverlay: true,
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pump();

      final List<MethodCall> initialLoads = adLog
          .where((MethodCall c) => c.method == 'loadBannerAd')
          .toList();
      expect(initialLoads, hasLength(1));
      final int firstAdId =
          (initialLoads.single.arguments as Map<dynamic, dynamic>)['adId'] as int;

      // Resize width before first ad finishes: stale load should be replaced.
      widthNotifier.value = 420;
      await tester.pump();
      await tester.pump();

      final List<MethodCall> afterResizeLoads = adLog
          .where((MethodCall c) => c.method == 'loadBannerAd')
          .toList();
      expect(afterResizeLoads, hasLength(2));

      // Late load event for stale first ad must dispose it immediately.
      await _sendAdEvent(<String, Object?>{
        'adId': firstAdId,
        'eventName': 'onAdLoaded',
      });
      await tester.pump();
      expect(
        adLog.any(
          (MethodCall c) =>
              c.method == 'disposeAd' &&
              (c.arguments as Map<dynamic, dynamic>)['adId'] == firstAdId,
        ),
        isTrue,
      );

      // Unmount disposes active banner ad.
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump();
      final int secondAdId =
          (afterResizeLoads.last.arguments as Map<dynamic, dynamic>)['adId']
              as int;
      expect(
        adLog.any(
          (MethodCall c) =>
              c.method == 'disposeAd' &&
              (c.arguments as Map<dynamic, dynamic>)['adId'] == secondAdId,
        ),
        isTrue,
      );
    });

    testWidgets('InlineBannerAdWidget updates height via getPlatformAdSize', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: SizedBox(
              width: 360,
              child: InlineBannerAdWidget(
                adUnitId: AdUnitId.testBanner,
                maxHeight: 250,
              ),
            ),
          ),
        ),
      );
      await tester.pump();

      final MethodCall loadCall = adLog.firstWhere(
        (MethodCall c) => c.method == 'loadBannerAd',
      );
      final int adId =
          (loadCall.arguments as Map<dynamic, dynamic>)['adId'] as int;
      await _sendAdEvent(<String, Object?>{
        'adId': adId,
        'eventName': 'onAdLoaded',
      });
      await tester.pumpAndSettle();

      expect(adLog.any((MethodCall c) => c.method == 'getAdSize'), isTrue);
      expect(find.byType(AdWidget), findsOneWidget);
    });

    testWidgets('NativeTemplateAdWidget derives Material 3 theme and measures intrinsic height', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: ThemeData.dark(useMaterial3: true),
          home: const Scaffold(
            body: SizedBox(
              width: 360,
              child: NativeTemplateAdWidget(
                adUnitId: AdUnitId.testNative,
                template: TemplateType.cardMediaTop,
              ),
            ),
          ),
        ),
      );
      await tester.pump();

      final MethodCall loadCall = adLog.firstWhere(
        (MethodCall c) => c.method == 'loadNativeAd',
      );
      final Map<dynamic, dynamic> args =
          loadCall.arguments as Map<dynamic, dynamic>;
      final int adId = args['adId'] as int;
      expect(args['cornerRadius'], 12.0);

      await _sendAdEvent(<String, Object?>{
        'adId': adId,
        'eventName': 'onAdLoaded',
      });
      await tester.pumpAndSettle();

      expect(
        adLog.any((MethodCall c) => c.method == 'getNativeAdIntrinsicHeight'),
        isTrue,
      );
      expect(find.byType(AdWidget), findsOneWidget);
    });
  });
}
