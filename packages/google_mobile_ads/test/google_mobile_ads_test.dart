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
import 'dart:convert';
import 'dart:developer' as developer;

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';
import 'package:google_mobile_ads_platform_interface/google_mobile_ads_platform_interface.dart';
import 'package:google_mobile_ads_platform_interface/testing.dart';

void main() {
  late FakeGoogleAdsPlatform fake;

  setUp(() {
    GoogleAds.instance.resetForTesting();
    fake = FakeGoogleAdsPlatform(enableSyncCapabilities: true);
    GoogleAdsPlatform.instance = fake;
    GoogleAds.instance.diagnostics.logDiagnosticCardsInDebug = false;
  });

  tearDown(() async {
    GoogleAds.instance.resetForTesting();
    await fake.close();
  });

  group('GoogleAds.start & UMP bootstrap', () {
    test('orchestrates UMP consent, preflight, SDK init, and preload warm-up', () async {
      fake.consent.canRequestAdsValue = false;
      fake.consent.consentStatusValue = ConsentStatus.required;

      final InterstitialPlacement levelEnd = InterstitialPlacement(
        adUnitId: AdUnitId.testInterstitial,
      );
      final List<AdLoadSucceededDiagnostic> loadEvents =
          <AdLoadSucceededDiagnostic>[];

      final GoogleAdsStartResult result = await GoogleAds.instance.start(
        consent: const ConsentConfig.auto(),
        requestConfiguration: const RequestConfiguration(
          maxAdContentRating: MaxAdContentRating.pg,
          ageRestrictedTreatment: AgeRestrictedTreatment.unspecified,
          testDeviceIds: <String>['TEST-1'],
        ),
        preload: <AdPlacement>[levelEnd],
        observer: AdTelemetryObserver(onLoadSucceeded: loadEvents.add),
      );

      expect(result.initialized, isTrue);
      expect(result.consent.canRequestAds, isTrue);
      expect(fake.consent.requestUpdateCount, 1);
      expect(fake.consent.loadAndShowFormCount, 1);
      expect(fake.initializeCount, 1);
      expect(result.preflight?.hasApplicationId, isTrue);
      expect(levelEnd.value.isReady, isTrue);
      expect(levelEnd.value.availableCount, 2);

      // Idempotent second call does not re-initialize SDK.
      await GoogleAds.instance.start(consent: const ConsentConfig.disabled());
      expect(fake.initializeCount, 1);

      await levelEnd.dispose();
    });

    test('resolveAdUnitId respects platform and useTestIdsInDebug', () async {
      const AdUnitId prod = AdUnitId.platform(
        android: 'ca-app-pub-111/android',
        ios: 'ca-app-pub-111/ios',
      );
      expect(
        prod.resolve(platformOverride: TargetPlatform.android),
        'ca-app-pub-111/android',
      );
      expect(
        prod.resolve(platformOverride: TargetPlatform.iOS),
        'ca-app-pub-111/ios',
      );

      await GoogleAds.instance.start(
        consent: const ConsentConfig.disabled(),
        useTestIdsInDebug: true,
      );
      expect(
        GoogleAds.instance.resolveAdUnitId(
          prod,
          format: AdFormat.banner,
          platformOverride: TargetPlatform.android,
        ),
        AdUnitId.testBanner.android,
      );
    });

    test('start completes Phase 1 before Phase 2 adapters finish', () async {
      fake.deferAdapterInitialization = true;

      final GoogleAdsStartResult result = await GoogleAds.instance.start(
        consent: const ConsentConfig.disabled(),
      );

      expect(result.initialized, isTrue);
      expect(GoogleAds.instance.isReady, isTrue);
      expect(GoogleAds.instance.areAdaptersReady, isFalse);
      expect(result.initializationStatus, isNull);
      expect(result.adaptersReady, isNotNull);

      fake.completeAdapterInitialization();
      final InitializationStatus status = await result.adaptersReady!;
      expect(status.adapterStatuses, isNotEmpty);
      expect(GoogleAds.instance.areAdaptersReady, isTrue);
    });

    testWidgets(
      'fire-and-forget start gates frame-1 banner and placement loads via whenReady',
      (WidgetTester tester) async {
        final Completer<void> initGate = Completer<void>();
        fake.pendingInitializeGate = initGate;

        unawaited(
          GoogleAds.instance.start(consent: const ConsentConfig.disabled()),
        );
        final InterstitialPlacement placement = InterstitialPlacement(
          adUnitId: AdUnitId.testInterstitial,
        );
        addTearDown(placement.dispose);
        unawaited(placement.start());

        await tester.pumpWidget(
          const MaterialApp(
            home: Scaffold(
              body: AnchoredBannerAd(adUnitId: AdUnitId.testBanner),
            ),
          ),
        );
        await tester.pump();
        await tester.pump();

        expect(GoogleAds.instance.isReady, isFalse);
        expect(fake.createdBanners, isEmpty);
        expect(placement.value.isReady, isFalse);

        initGate.complete();
        await tester.pumpAndSettle();

        expect(GoogleAds.instance.isReady, isTrue);
        expect(fake.createdBanners, hasLength(1));
        expect(placement.value.isReady, isTrue);
      },
    );
  });

  group('Preloader-first full-screen placements', () {
    test('InterstitialPlacement shows preloaded ad, auto-disposes, and records paid', () async {
      final List<AdPaidDiagnostic> paidEvents = <AdPaidDiagnostic>[];
      await GoogleAds.instance.start(
        consent: const ConsentConfig.disabled(),
        observer: AdTelemetryObserver(onPaid: paidEvents.add),
      );

      final InterstitialPlacement placement = InterstitialPlacement(
        adUnitId: AdUnitId.testInterstitial,
      );
      await placement.start();
      expect(placement.value.isReady, isTrue);

      final AdShowOutcome outcome = await placement.show();
      expect(outcome, isA<AdDismissed>());
      final AdDismissed dismissed = outcome as AdDismissed;
      expect(dismissed.impressionRecorded, isTrue);
      expect(dismissed.paidValue?.valueMicros, 2500);
      expect(paidEvents, hasLength(1));

      await placement.dispose();
    });

    test('RewardedPlacement returns RewardedEarned and RewardedDismissedWithoutReward', () async {
      await GoogleAds.instance.start(consent: const ConsentConfig.disabled());
      fake.defaultReward = const RewardItem(amount: 25, type: 'gems');

      final RewardedPlacement placement = RewardedPlacement(
        adUnitId: AdUnitId.testRewarded,
      );
      await placement.start();

      final RewardedShowOutcome earned = await placement.show();
      expect(earned, isA<RewardedEarned>());
      expect((earned as RewardedEarned).reward, const RewardItem(amount: 25, type: 'gems'));
      expect(placement.value.peekReward?.amount, 25);

      fake.autoEarnRewardOnShow = false;
      final RewardedPlacement placement2 = RewardedPlacement(
        adUnitId: AdUnitId.testRewarded,
      );
      await placement2.start();
      final RewardedShowOutcome dismissed = await placement2.show();
      expect(dismissed, isA<RewardedDismissedWithoutReward>());

      await placement.dispose();
      await placement2.dispose();
    });

    test('RewardedInterstitialPlacement supports 1:1 native preloading', () async {
      await GoogleAds.instance.start(consent: const ConsentConfig.disabled());
      final RewardedInterstitialPlacement placement =
          RewardedInterstitialPlacement(
        adUnitId: AdUnitId.testRewardedInterstitial,
      );
      await placement.start();
      expect(placement.value.isReady, isTrue);

      final RewardedShowOutcome outcome = await placement.show();
      expect(outcome, isA<RewardedEarned>());
      await placement.dispose();
    });

    test('AppOpenPlacement auto-shows on foreground and respects global mutex', () async {
      await GoogleAds.instance.start(consent: const ConsentConfig.disabled());

      DateTime now = DateTime(2026, 11, 30, 12, 0, 0);
      final List<AdShowOutcome> outcomes = <AdShowOutcome>[];
      final AppOpenPlacement appOpen = AppOpenPlacement(
        adUnitId: AdUnitId.testAppOpen,
        showOnAppForeground: true,
        minimumBackgroundDuration: const Duration(seconds: 30),
        onAutoShowOutcome: outcomes.add,
        clock: () => now,
      );
      await appOpen.start();

      // Background for 45 seconds then foreground -> should auto-show.
      fake.emitAppState(AppState.background);
      await Future<void>.delayed(Duration.zero);
      now = now.add(const Duration(seconds: 45));
      fake.emitAppState(AppState.foreground);
      await Future<void>.delayed(const Duration(milliseconds: 20));
      expect(outcomes, hasLength(1));
      expect(outcomes.single, isA<AdDismissed>());

      // Hold a full-screen ad open (autoDismissOnShow = false) so mutex blocks AppOpen.
      fake.autoDismissOnShow = false;
      final InterstitialAd interstitial =
          (await InterstitialAd.load(adUnitId: AdUnitId.testInterstitial))
              .getOrThrow();
      final FakeFullScreenAdHandle activeHandle =
          fake.createdFullScreenAds.last;
      final Future<AdShowOutcome> pendingShow = interstitial.show();
      await Future<void>.delayed(Duration.zero);

      fake.emitAppState(AppState.background);
      await Future<void>.delayed(Duration.zero);
      now = now.add(const Duration(seconds: 60));
      fake.emitAppState(AppState.foreground);
      await Future<void>.delayed(const Duration(milliseconds: 20));
      // Still 1 — mutex prevented overlapping App Open while Interstitial was open!
      expect(outcomes, hasLength(1));

      activeHandle.emitEvent(const AdDismissedEvent());
      await pendingShow;
      await appOpen.dispose();
    });
  });

  group('Secondary single-load full-screen APIs', () {
    test('RewardedAd.load returns sealed AdLoaded/AdLoadFailed with pre-show rewardItem', () async {
      final AdLoadResult<RewardedAd> ok = await RewardedAd.load(
        adUnitId: AdUnitId.testRewarded,
      );
      expect(ok, isA<AdLoaded<RewardedAd>>());
      final RewardedAd ad = ok.getOrThrow();
      expect(ad.rewardItem, fake.defaultReward);
      final RewardedShowOutcome outcome = await ad.show();
      expect(outcome, isA<RewardedEarned>());
      expect(ad.isDisposed, isTrue);

      fake.scriptedFormatFailures[AdFormat.rewarded] =
          AdLoadFailureReason.noFill;
      final AdLoadResult<RewardedAd> failed = await RewardedAd.load(
        adUnitId: AdUnitId.testRewarded,
      );
      expect(failed, isA<AdLoadFailed<RewardedAd>>());
      expect(failed.errorOrNull?.reason, AdLoadFailureReason.noFill);
    });
  });

  group('Declarative widgets & AdDebugOverlay', () {
    testWidgets('AnchoredBannerAd loads, renders, disposes, and feeds AdDebugOverlay', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        const MaterialApp(
          home: Scaffold(
            body: AdDebugOverlay(
              child: AnchoredBannerAd(adUnitId: AdUnitId.testBanner),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(fake.createdBanners, hasLength(1));
      expect(find.textContaining('FakeBanner'), findsOneWidget);
      expect(find.textContaining('Google AdMob'), findsOneWidget);

      // Tap debug badge to open waterfall modal sheet.
      await tester.tap(find.textContaining('Google AdMob'));
      await tester.pumpAndSettle();
      expect(find.textContaining('Mediation Waterfall'), findsOneWidget);

      // Unmount disposes native handle cleanly.
      await tester.pumpWidget(const SizedBox.shrink());
      await tester.pump();
      expect(fake.createdBanners.single.isDisposed, isTrue);
    });

    testWidgets('NativeTemplateAd renders all 6 templates with auto dark theme and intrinsic height', (
      WidgetTester tester,
    ) async {
      for (final NativeAdTemplate template in NativeAdTemplate.values) {
        await tester.pumpWidget(
          MaterialApp(
            theme: ThemeData.dark(useMaterial3: true),
            home: Scaffold(
              body: NativeTemplateAd(
                adUnitId: AdUnitId.testNative,
                template: template,
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        expect(find.text('FakeNative(${template.name})'), findsOneWidget);
      }
      expect(fake.createdNatives, hasLength(NativeAdTemplate.values.length));
    });

    testWidgets('AdFeedPool caps active PlatformViews and recycles slots safely', (
      WidgetTester tester,
    ) async {
      final AdFeedPool pool = AdFeedPool.native(
        adUnitId: AdUnitId.testNative,
        template: NativeAdTemplate.compactRow,
        maxActiveViews: 3,
      );

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: ListView.builder(
              itemCount: 40,
              itemBuilder: (BuildContext context, int index) {
                if (index % 5 == 2) {
                  return AdFeedSlot(pool: pool, slotIndex: index);
                }
                return SizedBox(height: 120, child: Text('Item $index'));
              },
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(pool.loadedCount, lessThanOrEqualTo(3));
      expect(pool.loadedCount, greaterThan(0));

      await tester.drag(find.byType(ListView), const Offset(0, -1800));
      await tester.pumpAndSettle();
      expect(pool.loadedCount, lessThanOrEqualTo(3));

      await pool.dispose();
    });
  });

  group('VM Service Extensions (DevTools)', () {
    test('handles getSnapshot, clearEvents, resetConsent, and openAdInspector', () async {
      await GoogleAds.instance.start(consent: const ConsentConfig.disabled());
      final InterstitialAd ad =
          (await InterstitialAd.load(adUnitId: AdUnitId.testInterstitial))
              .getOrThrow();

      final developer.ServiceExtensionResponse snapRes =
          await GoogleAds.instance.diagnostics.handleServiceExtension(
        'ext.google_mobile_ads.getSnapshot',
        const <String, String>{},
        onResetConsent: GoogleAds.instance.consent.reset,
        onOpenAdInspector: GoogleAds.instance.openAdInspector,
      );
      final Map<String, Object?> snap =
          jsonDecode(snapRes.result!) as Map<String, Object?>;
      expect((snap['activeAds']! as List<Object?>), hasLength(1));
      expect((snap['recentEvents']! as List<Object?>), isNotEmpty);

      await GoogleAds.instance.diagnostics.handleServiceExtension(
        'ext.google_mobile_ads.resetConsent',
        const <String, String>{},
        onResetConsent: GoogleAds.instance.consent.reset,
        onOpenAdInspector: GoogleAds.instance.openAdInspector,
      );
      expect(fake.consent.resetCount, 1);

      await GoogleAds.instance.diagnostics.handleServiceExtension(
        'ext.google_mobile_ads.openAdInspector',
        const <String, String>{},
        onResetConsent: GoogleAds.instance.consent.reset,
        onOpenAdInspector: GoogleAds.instance.openAdInspector,
      );
      expect(fake.adInspectorOpenCount, 1);

      await GoogleAds.instance.diagnostics.handleServiceExtension(
        'ext.google_mobile_ads.clearEvents',
        const <String, String>{},
        onResetConsent: GoogleAds.instance.consent.reset,
        onOpenAdInspector: GoogleAds.instance.openAdInspector,
      );
      expect(GoogleAds.instance.diagnostics.recentEvents, isEmpty);

      await ad.dispose();
    });
  });
}
