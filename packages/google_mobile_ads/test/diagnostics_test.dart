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
import 'package:google_mobile_ads/src/diagnostics/vm_service_extensions.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('Error Normalization (Colliding Android vs iOS codes)', () {
    test('normalizes colliding load error codes across Android and iOS', () {
      // Code 0: Android internalError vs iOS invalidRequest.
      expect(
        AdErrorNormalizer.normalizeLoadError(
          code: 0,
          domain: 'com.google.android.gms.ads',
        ),
        AdLoadFailureReason.internalError,
      );
      expect(
        AdErrorNormalizer.normalizeLoadError(
          code: 0,
          domain: 'com.google.admob',
        ),
        AdLoadFailureReason.invalidRequest,
      );

      // Code 1: Android invalidRequest vs iOS noFill.
      expect(
        AdErrorNormalizer.normalizeLoadError(
          code: 1,
          domain: 'com.google.android.gms.ads',
        ),
        AdLoadFailureReason.invalidRequest,
      );
      expect(
        AdErrorNormalizer.normalizeLoadError(
          code: 1,
          domain: 'com.google.admob',
        ),
        AdLoadFailureReason.noFill,
      );

      // Code 2: networkError on both.
      expect(
        AdErrorNormalizer.normalizeLoadError(
          code: 2,
          domain: 'com.google.android.gms.ads',
        ),
        AdLoadFailureReason.networkError,
      );
      expect(
        AdErrorNormalizer.normalizeLoadError(
          code: 2,
          domain: 'com.google.admob',
        ),
        AdLoadFailureReason.networkError,
      );

      // Code 3: Android noFill vs iOS serverError.
      expect(
        AdErrorNormalizer.normalizeLoadError(
          code: 3,
          domain: 'com.google.android.gms.ads',
        ),
        AdLoadFailureReason.noFill,
      );
      expect(
        AdErrorNormalizer.normalizeLoadError(
          code: 3,
          domain: 'com.google.admob',
        ),
        AdLoadFailureReason.serverError,
      );

      // Code 8: Android appIdMissing vs iOS adapterNotFound (GADErrorMediationAdapterError).
      expect(
        AdErrorNormalizer.normalizeLoadError(
          code: 8,
          domain: 'com.google.android.gms.ads',
        ),
        AdLoadFailureReason.appIdMissing,
      );
      expect(
        AdErrorNormalizer.normalizeLoadError(
          code: 8,
          domain: 'com.google.admob',
        ),
        AdLoadFailureReason.adapterNotFound,
      );

      // Code 9: mediationNoFill on both.
      expect(
        AdErrorNormalizer.normalizeLoadError(
          code: 9,
          domain: 'com.google.android.gms.ads',
        ),
        AdLoadFailureReason.mediationNoFill,
      );
      expect(
        AdErrorNormalizer.normalizeLoadError(
          code: 9,
          domain: 'com.google.admob',
        ),
        AdLoadFailureReason.mediationNoFill,
      );

      // Code 11: Android invalidRequest vs iOS internalError.
      expect(
        AdErrorNormalizer.normalizeLoadError(
          code: 11,
          domain: 'com.google.android.gms.ads',
        ),
        AdLoadFailureReason.invalidRequest,
      );
      expect(
        AdErrorNormalizer.normalizeLoadError(
          code: 11,
          domain: 'com.google.admob',
        ),
        AdLoadFailureReason.internalError,
      );

      // Decagon Next-Gen SDK error domain codes (timeout=4, cancelled=5, notFound=7).
      expect(
        AdErrorNormalizer.normalizeLoadError(
          code: 4,
          domain: 'com.google.android.libraries.ads.mobile.sdk',
        ),
        AdLoadFailureReason.timeout,
      );
      expect(
        AdErrorNormalizer.normalizeLoadError(
          code: 5,
          domain: 'com.google.android.libraries.ads.mobile.sdk',
        ),
        AdLoadFailureReason.cancelled,
      );
    });

    test('normalizes full-screen presentation errors across Android and iOS', () {
      expect(
        AdErrorNormalizer.normalizePresentationError(
          code: 1,
          domain: 'com.google.android.gms.ads',
        ),
        AdPresentationFailureReason.adAlreadyUsed,
      );
      expect(
        AdErrorNormalizer.normalizePresentationError(
          code: 3,
          domain: 'com.google.android.gms.ads',
        ),
        AdPresentationFailureReason.appNotInForeground,
      );
      expect(
        AdErrorNormalizer.normalizePresentationError(
          code: 15,
          domain: 'com.google.admob',
        ),
        AdPresentationFailureReason.adNotReady,
      );
      expect(
        AdErrorNormalizer.normalizePresentationError(
          code: 18,
          domain: 'com.google.admob',
        ),
        AdPresentationFailureReason.adAlreadyUsed,
      );
      expect(
        AdErrorNormalizer.normalizePresentationError(
          code: 19,
          domain: 'com.google.admob',
        ),
        AdPresentationFailureReason.notOnMainThread,
      );
    });

    test('normalizes UMP FormError across Android and iOS', () {
      final FormError formError = FormError(
        errorCode: 2,
        message: 'Network failed',
      );
      final AdConsentException androidEx = formError.toAdException(
        platform: TargetPlatform.android,
      );
      expect(androidEx.reason, AdConsentFailureReason.networkError);
      expect(androidEx.rawPlatformCode, 2);

      final AdConsentException iosAlreadyUsed = FormError(
        errorCode: 6,
        message: 'Form already used',
      ).toAdException(platform: TargetPlatform.iOS);
      expect(iosAlreadyUsed.reason, AdConsentFailureReason.formAlreadyUsed);
      expect(iosAlreadyUsed.toDiagnosticReport(), contains('formAlreadyUsed'));

      final AdConsentException iosUnavailable = FormError(
        errorCode: 7,
        message: 'Form unavailable',
      ).toAdException(platform: TargetPlatform.iOS);
      expect(iosUnavailable.reason, AdConsentFailureReason.formUnavailable);
    });

    test('LoadAdError and ResponseInfo produce structured waterfall reports', () {
      final ResponseInfo responseInfo = ResponseInfo(
        responseId: 'resp-123',
        mediationAdapterClassName:
            'com.google.ads.mediation.applovin.AppLovinMediationAdapter',
        responseExtras: const <String, dynamic>{},
        adapterResponses: <AdapterResponseInfo>[
          AdapterResponseInfo(
            adapterClassName:
                'com.google.ads.mediation.meta.MetaMediationAdapter',
            latencyMillis: 1450,
            description: 'Meta',
            adUnitMapping: const <String, String>{},
            adError: LoadAdError(
              3,
              'com.google.android.gms.ads',
              'No fill from Meta',
              null,
            ),
            adSourceName: 'Meta Audience Network',
            adSourceId: 'meta-1',
            adSourceInstanceName: 'Meta Bidding',
            adSourceInstanceId: 'meta-inst-1',
          ),
          AdapterResponseInfo(
            adapterClassName:
                'com.google.ads.mediation.applovin.AppLovinMediationAdapter',
            latencyMillis: 310,
            description: 'AppLovin',
            adUnitMapping: const <String, String>{},
            adError: null,
            adSourceName: 'AppLovin',
            adSourceId: 'al-1',
            adSourceInstanceName: 'AppLovin Bidding',
            adSourceInstanceId: 'al-inst-1',
          ),
        ],
      );

      final MediationWaterfallReport waterfall = responseInfo.toWaterfallReport(
        platform: TargetPlatform.android,
      );
      expect(waterfall.winningAdapter?.displayName, 'AppLovin');
      expect(waterfall.failedAdapters, hasLength(1));
      expect(waterfall.failedAdapters.single.displayName, 'Meta Audience Network');
      expect(waterfall.slowestAdapter?.displayName, 'Meta Audience Network');
      expect(
        waterfall.totalMediationLatency,
        const Duration(milliseconds: 1760),
      );
      expect(waterfall.toDiagnosticReport(), contains('AppLovin'));
      expect(waterfall.toDiagnosticReport(), contains('Meta Audience Network'));

      final LoadAdError loadError = LoadAdError(
        9,
        'com.google.android.gms.ads',
        'Mediation no fill',
        responseInfo,
      );
      final AdLoadException ex = loadError.toAdException(
        adUnitId: 'ca-app-pub-test/1',
        format: AdFormat.interstitial,
        latency: const Duration(milliseconds: 1800),
      );
      expect(ex.reason, AdLoadFailureReason.mediationNoFill);
      expect(ex.toDiagnosticReport(), contains('mediationNoFill'));
      expect(ex.toDiagnosticReport(), contains('ca-app-pub-test/1'));
    });
  });

  group('AdDiagnostics, Preflight & VM Service Snapshot', () {
    setUp(() {
      AdDiagnostics.instance.reset();
      instanceManager = AdInstanceManager(
        'plugins.flutter.io/google_mobile_ads',
      );
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(instanceManager.channel, (
            MethodCall call,
          ) async {
            return null;
          });
    });

    test('records events to stream, ring buffer, observer, and snapshot', () async {
      final List<AdDiagnosticEvent> streamEvents = <AdDiagnosticEvent>[];
      final sub = MobileAds.instance.diagnostics.events.listen(
        streamEvents.add,
      );

      AdPaidEvent? observedPaid;
      String? observedLoadSuccessUnit;
      final AdTelemetryObserver observer = AdTelemetryObserver(
        onLoadSucceeded: (AdLoadSucceededEvent e) {
          observedLoadSuccessUnit = e.adUnitId;
        },
        onPaid: (AdPaidEvent e) {
          observedPaid = e;
        },
      );
      MobileAds.instance.diagnostics.addObserver(observer);

      MobileAds.instance.diagnostics.record(
        AdLoadSucceededEvent(
          adId: 42,
          adUnitId: 'unit-a',
          format: AdFormat.banner,
          latency: const Duration(milliseconds: 220),
        ),
      );
      MobileAds.instance.diagnostics.record(
        AdPaidEvent(
          adId: 42,
          adUnitId: 'unit-a',
          format: AdFormat.banner,
          valueMicros: 1500,
          precision: PrecisionType.precise,
          currencyCode: 'USD',
        ),
      );
      await Future<void>.delayed(Duration.zero);

      expect(streamEvents, hasLength(2));
      expect(observedLoadSuccessUnit, 'unit-a');
      expect(observedPaid?.valueMicros, 1500);
      expect(observedPaid?.currencyCode, 'USD');

      final Map<String, Object?> snapshot =
          AdVmServiceExtensions.buildCurrentSnapshot();
      expect(snapshot['events'], hasLength(2));

      MobileAds.instance.diagnostics.removeObserver(observer);
      await sub.cancel();
    });

    test('MobileAdsPreflight flags missing App ID, live debug ID, and consent', () async {
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(instanceManager.channel, (
            MethodCall call,
          ) async {
            if (call.method == 'MobileAds#checkConfiguration') {
              return <String, Object?>{
                'platform': 'ios',
                'sdkStack': 'nonagon',
                'sdkVersion': '13.11.0',
                'hasApplicationId': false,
                'hasSkAdNetworkItems': false,
              };
            }
            return null;
          });

      final PreflightReport report = await MobileAdsPreflight.run(
        adUnitIds: const <String>['ca-app-pub-1111111111111111/9999999999'],
        canRequestAds: false,
        logToConsole: false,
      );

      expect(report.hasErrors, isTrue);
      expect(report.hasWarnings, isTrue);
      final Set<String> codes =
          report.findings.map((PreflightFinding f) => f.code).toSet();
      expect(
        codes,
        containsAll(<String>[
          'MISSING_APPLICATION_ID',
          'MISSING_SKADNETWORK_ITEMS',
          'LIVE_AD_UNIT_IN_DEBUG',
          'CONSENT_CANNOT_REQUEST_ADS',
        ]),
      );
      expect(report.toConsoleSummary(), contains('MISSING_APPLICATION_ID'));
    });

    testWidgets('AdDebugOverlay shows badge and opens inspector bottom sheet', (
      WidgetTester tester,
    ) async {
      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Center(
              child: AdDebugOverlay(
                format: AdFormat.banner,
                adUnitId: 'ca-app-pub-3940256099942544/6300978111',
                latency: const Duration(milliseconds: 145),
                sizeLabel: '360x60',
                responseInfo: const ResponseInfo(
                  mediationAdapterClassName: 'GoogleAdMob',
                  adapterResponses: <AdapterResponseInfo>[],
                  responseExtras: <String, dynamic>{},
                ),
                child: const SizedBox(width: 360, height: 60),
              ),
            ),
          ),
        ),
      );

      expect(find.textContaining('145ms'), findsOneWidget);
      expect(find.textContaining('360x60'), findsOneWidget);

      await tester.tap(find.textContaining('145ms'));
      await tester.pumpAndSettle();

      expect(find.text('Ad Diagnostics • banner'), findsOneWidget);
      expect(
        find.text('Ad Unit: ca-app-pub-3940256099942544/6300978111'),
        findsOneWidget,
      );
    });
  });
}
