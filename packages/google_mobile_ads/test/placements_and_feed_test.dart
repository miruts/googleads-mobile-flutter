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

import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';
import 'package:google_mobile_ads/src/ad_instance_manager.dart';

Future<void> _sendChannelEvent(String method, Map<String, Object?> args) async {
  final ByteData data = StandardMethodCodec(AdMessageCodec()).encodeMethodCall(
    MethodCall(method, args),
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

  final List<MethodCall> log = <MethodCall>[];
  final Map<String, int> availableCounts = <String, int>{};
  final Map<String, ResponseInfo?> peekResponses = <String, ResponseInfo?>{};
  bool pollReturnsAd = true;

  setUp(() {
    log.clear();
    availableCounts.clear();
    peekResponses.clear();
    pollReturnsAd = true;
    AdDiagnostics.instance.reset();
    FullScreenAdMutex.reset();
    instanceManager = AdInstanceManager('plugins.flutter.io/google_mobile_ads');

    TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
        .setMockMethodCallHandler(instanceManager.channel, (
          MethodCall call,
        ) async {
          log.add(call);
          final Map<dynamic, dynamic> args =
              (call.arguments as Map<dynamic, dynamic>?) ?? <dynamic, dynamic>{};
          final String preloadId = (args['preloadId'] as String?) ?? '';
          switch (call.method) {
            case 'MobileAds#startPreloading':
            case 'MobileAds#destroyPreloader':
            case 'MobileAds#destroyAllPreloaders':
            case 'showAdWithoutView':
            case 'disposeAd':
            case 'loadNativeAd':
            case 'loadInterstitialAd':
            case 'setServerSideVerificationOptions':
              return null;
            case 'MobileAds#getNumAdsAvailable':
              return availableCounts[preloadId] ?? 0;
            case 'MobileAds#getPreloadConfiguration':
              return <String, Object?>{
                'adUnitId': 'rew-unit',
                'bufferSize': 2,
              };
            case 'MobileAds#peekAdResponseInfo':
              return peekResponses[preloadId];
            case 'MobileAds#pollAd':
              if (!pollReturnsAd) {
                return null;
              }
              final String className = (args['className'] as String?) ?? '';
              return <String, Object?>{
                'adUnitId': 'ca-app-pub-test/polled',
                'responseInfo': const ResponseInfo(
                  responseId: 'polled-resp',
                  mediationAdapterClassName: 'GoogleAdMob',
                  adapterResponses: <AdapterResponseInfo>[],
                  responseExtras: <String, dynamic>{},
                ),
                if (className == 'RewardedAd' ||
                    className == 'RewardedInterstitialAd')
                  'rewardItem': RewardItem(25, 'coins'),
              };
            case 'getNativeAdIntrinsicHeight':
              return 116.0;
            default:
              return null;
          }
        });
  });

  group('Preloader Bug Fixes & RewardedInterstitialAdPreloader', () {
    test('destroyAll isolates formats and preserves AdRequest in config cache', () async {
      bool rewardedCallbackFired = false;
      const AdRequest customRequest = AdRequest(keywords: <String>['gaming']);

      await InterstitialAdPreloader.start(
        preloadId: 'shared_id',
        preloadConfiguration: const PreloadConfiguration(
          adUnitId: 'int-unit',
          request: customRequest,
          bufferSize: 2,
        ),
        callback: PreloadCallback(),
      );
      await RewardedAdPreloader.start(
        preloadId: 'shared_id',
        preloadConfiguration: const PreloadConfiguration(
          adUnitId: 'rew-unit',
          request: customRequest,
          bufferSize: 2,
        ),
        callback: PreloadCallback(
          onAdPreloaded: (_, __) => rewardedCallbackFired = true,
        ),
      );

      // Destroying all interstitial preloaders must NOT clear rewarded callbacks.
      await InterstitialAdPreloader.destroyAll();
      await _sendChannelEvent('onPreloadEvent', <String, Object?>{
        'preloadId': 'shared_id',
        'className': 'RewardedAd',
        'eventName': 'onAdPreloaded',
        'responseInfo': const ResponseInfo(
          responseId: 'r1',
          responseExtras: <String, dynamic>{},
        ),
      });
      expect(rewardedCallbackFired, isTrue);

      final PreloadConfiguration? cached =
          await RewardedAdPreloader.getConfiguration('shared_id');
      expect(cached?.request.keywords, contains('gaming'));
      expect(cached?.bufferSize, 2);
    });

    test('RewardedInterstitialAdPreloader supports start, peek, and poll with rewardItem', () async {
      peekResponses['ri-slot'] = const ResponseInfo(
        responseId: 'ri-resp',
        mediationAdapterClassName: 'GoogleAdMob',
        responseExtras: <String, dynamic>{},
      );
      await RewardedInterstitialAdPreloader.start(
        preloadId: 'ri-slot',
        preloadConfiguration: const PreloadConfiguration(
          adUnitId: 'ri-unit',
          bufferSize: 2,
        ),
        callback: PreloadCallback(),
      );

      final ResponseInfo? peeked =
          await RewardedInterstitialAdPreloader.peekAdResponseInfo('ri-slot');
      expect(peeked?.responseId, 'ri-resp');

      final RewardedInterstitialAd? polled =
          await RewardedInterstitialAdPreloader.pollAd('ri-slot');
      expect(polled, isNotNull);
      expect(polled!.rewardItem?.amount, 25);
      expect(polled.rewardItem?.type, 'coins');
      await polled.dispose();
    });
  });

  group('Typed AdPlacements & AppOpen Foreground Mutex', () {
    test('InterstitialPlacement reacts to buffer state and supports fallback modes', () async {
      final InterstitialPlacement placement = InterstitialPlacement(
        adUnitId: AdUnitId.testInterstitial,
        preloadId: 'level_complete',
        bufferSize: 2,
      );
      await placement.start();
      expect(placement.value.status, PlacementStatus.warmingUp);

      availableCounts['level_complete'] = 1;
      await _sendChannelEvent('onPreloadEvent', <String, Object?>{
        'preloadId': 'level_complete',
        'className': 'InterstitialAd',
        'eventName': 'onAdPreloaded',
        'responseInfo': const ResponseInfo(
          responseId: 'resp-1',
          mediationAdapterClassName: 'GoogleAdMob',
          responseExtras: <String, dynamic>{},
        ),
      });
      await Future<void>.delayed(Duration.zero);
      expect(placement.value.isReady, isTrue);
      expect(placement.value.availableCount, 1);

      // Empty buffer with skip returns AdNotAvailable immediately.
      pollReturnsAd = false;
      availableCounts['level_complete'] = 0;
      final AdShowOutcome skipped = await placement.show(
        fallback: EmptyBufferBehavior.skip,
      );
      expect(skipped, isA<AdNotAvailable>());

      // Empty buffer with loadOnDemand falls back to a fresh load.
      final Future<AdShowOutcome> onDemandFuture = placement.show(
        fallback: EmptyBufferBehavior.loadOnDemand,
      );
      await Future<void>.delayed(Duration.zero);
      final MethodCall loadCall = log.firstWhere(
        (MethodCall c) => c.method == 'loadInterstitialAd',
      );
      final int loadedAdId =
          (loadCall.arguments as Map<dynamic, dynamic>)['adId'] as int;
      await _sendChannelEvent('onAdEvent', <String, Object?>{
        'adId': loadedAdId,
        'eventName': 'onAdLoaded',
      });
      await Future<void>.delayed(Duration.zero);
      await _sendChannelEvent('onAdEvent', <String, Object?>{
        'adId': loadedAdId,
        'eventName': 'onAdDismissedFullScreenContent',
      });
      expect(await onDemandFuture, isA<AdShownAndDismissed>());

      await placement.dispose();
    });

    test('AppOpenPlacement respects minimumBackgroundDuration and FullScreenAdMutex', () async {
      DateTime now = DateTime(2026, 11, 30, 12, 0, 0);
      final StreamController<AppState> appStateController =
          StreamController<AppState>.broadcast();
      final List<AdShowOutcome> outcomes = <AdShowOutcome>[];

      final AppOpenPlacement placement = AppOpenPlacement(
        adUnitId: AdUnitId.testAppOpen,
        preloadId: 'app_open_fg',
        showOnAppForeground: true,
        minimumBackgroundDuration: const Duration(seconds: 30),
        appStateStream: appStateController.stream,
        clock: () => now,
        onForegroundShowOutcome: outcomes.add,
      );
      await placement.start();

      // 1. Backgrounded for only 10s -> must NOT show on foreground return.
      appStateController.add(AppState.background);
      await Future<void>.delayed(Duration.zero);
      now = now.add(const Duration(seconds: 10));
      appStateController.add(AppState.foreground);
      await Future<void>.delayed(Duration.zero);
      expect(outcomes, isEmpty);

      // 2. Backgrounded for 60s, but UMP consent form is open -> mutex blocks show.
      FullScreenAdMutex.setConsentFormOpen(true);
      appStateController.add(AppState.background);
      await Future<void>.delayed(Duration.zero);
      now = now.add(const Duration(seconds: 60));
      appStateController.add(AppState.foreground);
      await Future<void>.delayed(Duration.zero);
      expect(outcomes, isEmpty);
      FullScreenAdMutex.setConsentFormOpen(false);

      // 3. Backgrounded for 60s with mutex free -> triggers show.
      appStateController.add(AppState.background);
      await Future<void>.delayed(Duration.zero);
      now = now.add(const Duration(seconds: 60));
      appStateController.add(AppState.foreground);
      await Future<void>.delayed(Duration.zero);

      final MethodCall showCall = log.firstWhere(
        (MethodCall c) => c.method == 'showAdWithoutView',
      );
      final int adId =
          (showCall.arguments as Map<dynamic, dynamic>)['adId'] as int;
      await _sendChannelEvent('onAdEvent', <String, Object?>{
        'adId': adId,
        'eventName': 'onAdDismissedFullScreenContent',
      });
      await Future<void>.delayed(Duration.zero);

      expect(outcomes, hasLength(1));
      expect(outcomes.single, isA<AdShownAndDismissed>());

      await placement.dispose();
      await appStateController.close();
    });
  });

  group('AdFeedPool & AdFeedSlot Recycling', () {
    testWidgets('bounds native ads to maxActiveAds and recycles cleanly on scroll', (
      WidgetTester tester,
    ) async {
      final AdFeedPool pool = AdFeedPool(
        adUnitId: AdUnitId.testNative,
        type: AdFeedSlotType.nativeTemplate,
        template: TemplateType.compactRow,
        maxActiveAds: 2,
      );

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: ListView.builder(
              itemCount: 30,
              itemBuilder: (BuildContext context, int index) {
                if (index % 5 == 0) {
                  return AdFeedSlot(pool: pool, slotIndex: index);
                }
                return SizedBox(height: 160, child: Text('Item $index'));
              },
            ),
          ),
        ),
      );
      await tester.pump();

      // Complete all loaded native ads so they mount AdWidgets.
      final List<MethodCall> initialNativeLoads = log
          .where((MethodCall c) => c.method == 'loadNativeAd')
          .toList();
      for (final MethodCall call in initialNativeLoads) {
        final int adId =
            (call.arguments as Map<dynamic, dynamic>)['adId'] as int;
        await _sendChannelEvent('onAdEvent', <String, Object?>{
          'adId': adId,
          'eventName': 'onAdLoaded',
        });
      }
      await tester.pumpAndSettle();

      expect(pool.activeAdCount, lessThanOrEqualTo(2));

      // Scroll far down through multiple ad slots: must stay bounded and never throw.
      await tester.drag(find.byType(ListView), const Offset(0, -1800));
      await tester.pumpAndSettle();
      await tester.drag(find.byType(ListView), const Offset(0, -1800));
      await tester.pumpAndSettle();

      expect(pool.activeAdCount, lessThanOrEqualTo(2));
      expect(tester.takeException(), isNull);

      await tester.pumpWidget(const SizedBox.shrink());
      pool.dispose();
      expect(pool.activeAdCount, 0);
    });
  });
}
