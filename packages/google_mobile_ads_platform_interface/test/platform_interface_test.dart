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
import 'package:google_mobile_ads_platform_interface/google_mobile_ads_platform_interface.dart';
import 'package:google_mobile_ads_platform_interface/testing.dart';

void main() {
  group('PlatformErrorNormalizer', () {
    test('resolves colliding Android vs iOS load error codes', () {
      expect(
        PlatformErrorNormalizer.normalizeLoadErrorCode(
          platform: NativeAdPlatform.android,
          code: 3,
        ),
        AdLoadFailureReason.noFill,
      );
      expect(
        PlatformErrorNormalizer.normalizeLoadErrorCode(
          platform: NativeAdPlatform.ios,
          code: 3,
        ),
        AdLoadFailureReason.serverError,
      );
      expect(
        PlatformErrorNormalizer.normalizeLoadErrorCode(
          platform: NativeAdPlatform.android,
          code: 1,
        ),
        AdLoadFailureReason.invalidRequest,
      );
      expect(
        PlatformErrorNormalizer.normalizeLoadErrorCode(
          platform: NativeAdPlatform.ios,
          code: 1,
        ),
        AdLoadFailureReason.noFill,
      );
      expect(
        PlatformErrorNormalizer.normalizeLoadErrorCode(
          platform: NativeAdPlatform.android,
          code: 8,
        ),
        AdLoadFailureReason.appIdMissing,
      );
    });

    test('normalizes presentation and consent error codes across platforms', () {
      expect(
        PlatformErrorNormalizer.normalizePresentationErrorCode(
          platform: NativeAdPlatform.android,
          code: 1,
        ),
        AdPresentationFailureReason.adAlreadyUsed,
      );
      expect(
        PlatformErrorNormalizer.normalizePresentationErrorCode(
          platform: NativeAdPlatform.ios,
          code: 17,
        ),
        AdPresentationFailureReason.appNotInForeground,
      );
      expect(
        PlatformErrorNormalizer.normalizeConsentErrorCode(
          platform: NativeAdPlatform.android,
          code: 3,
        ),
        AdConsentFailureReason.networkError,
      );
      expect(
        PlatformErrorNormalizer.normalizeConsentErrorCode(
          platform: NativeAdPlatform.ios,
          code: 6,
        ),
        AdConsentFailureReason.formAlreadyUsed,
      );
    });

    test('builds actionable diagnostic report with waterfall summary', () {
      final ResponseInfo responseInfo = ResponseInfo(
        responseId: 'resp-1',
        adapterResponses: const <AdapterResponseInfo>[
          AdapterResponseInfo(
            adapterClassName: 'AppLovinAdapter',
            adSourceName: 'AppLovin',
            latencyMillis: 142,
            error: AdapterError(
              code: 3,
              domain: 'applovin',
              message: 'noFill',
            ),
          ),
          AdapterResponseInfo(
            adapterClassName: 'AdMobAdapter',
            adSourceName: 'AdMob',
            latencyMillis: 172,
            error: AdapterError(
              code: 3,
              domain: 'admob',
              message: 'noFill',
            ),
          ),
        ],
      );

      final AdLoadException ex = PlatformErrorNormalizer.buildLoadException(
        reason: AdLoadFailureReason.noFill,
        adUnitId: 'ca-app-pub-123/456',
        format: AdFormat.interstitial,
        message: 'No fill',
        latency: const Duration(milliseconds: 314),
        responseInfo: responseInfo,
        rawPlatformCode: 3,
        rawPlatformDomain: 'com.google.android.libraries.ads.mobile.sdk',
      );

      expect(ex.isRetryableByPreloader, isTrue);
      expect(ex.waterfall?.slowestAdapter?.adSourceName, 'AdMob');
      expect(ex.waterfall?.totalMediationLatency, const Duration(milliseconds: 314));
      final String report = ex.toDiagnosticReport();
      expect(report, contains('AdLoadFailureReason.noFill'));
      expect(report, contains('AppLovin (142ms: error=3)'));
      expect(report, contains('Next Action:'));
    });
  });

  group('AdLoadResult', () {
    test('getOrThrow returns ad on AdLoaded and throws on AdLoadFailed', () {
      const AdLoadResult<String> ok = AdLoaded<String>('ad-token');
      expect(ok.isLoaded, isTrue);
      expect(ok.getOrThrow(), 'ad-token');

      final AdLoadException error = PlatformErrorNormalizer.buildLoadException(
        reason: AdLoadFailureReason.networkError,
        adUnitId: 'test',
        format: AdFormat.banner,
        message: 'offline',
      );
      final AdLoadResult<String> fail = AdLoadFailed<String>(error);
      expect(fail.isFailed, isTrue);
      expect(() => fail.getOrThrow(), throwsA(isA<AdLoadException>()));
    });
  });

  group('FakeGoogleAdsPlatform', () {
    late FakeGoogleAdsPlatform fake;

    setUp(() {
      fake = FakeGoogleAdsPlatform(enableSyncCapabilities: true);
      GoogleAdsPlatform.instance = fake;
    });

    tearDown(() async {
      await fake.close();
    });

    test('supports preloaders across all 4 formats with peek and destroy', () async {
      for (final PreloadableAdFormat format in PreloadableAdFormat.values) {
        final bool started = await fake.startPreloading(
          format: format,
          preloadId: 'p-${format.name}',
          adUnitId: 'unit-${format.name}',
          bufferSize: 2,
        );
        expect(started, isTrue);
        expect(
          await fake.getNumPreloadedAdsAvailable(
            format: format,
            preloadId: 'p-${format.name}',
          ),
          2,
        );
        expect(
          await fake.peekPreloadedResponseInfo(
            format: format,
            preloadId: 'p-${format.name}',
          ),
          isNotNull,
        );
        final FullScreenAdHandle? polled = await fake.pollPreloadedAd(
          format: format,
          preloadId: 'p-${format.name}',
        );
        expect(polled, isNotNull);
        if (format == PreloadableAdFormat.rewarded ||
            format == PreloadableAdFormat.rewardedInterstitial) {
          expect(polled!.rewardItem, fake.defaultReward);
        }
        await polled!.dispose();
      }

      // Destroying all interstitial preloaders must NOT wipe rewarded preloaders.
      await fake.destroyAllPreloaders(format: PreloadableAdFormat.interstitial);
      expect(
        await fake.isPreloadedAdAvailable(
          format: PreloadableAdFormat.interstitial,
          preloadId: 'p-interstitial',
        ),
        isFalse,
      );
      expect(
        await fake.isPreloadedAdAvailable(
          format: PreloadableAdFormat.rewarded,
          preloadId: 'p-rewarded',
        ),
        isTrue,
      );
    });

    test('supports Option 6 syncCapabilities fast-path', () async {
      final SyncCapabilities? sync = fake.syncCapabilities;
      expect(sync, isNotNull);
      expect(sync!.canRequestAdsSync(), isTrue);
      final AdSize size =
          sync.resolveLargeAnchoredAdaptiveBannerSizeSync(width: 390);
      expect(size.width, 390);
      expect(size.height, greaterThanOrEqualTo(50));
    });
  });
}
