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

import 'package:plugin_platform_interface/plugin_platform_interface.dart';

import 'consent_platform.dart';
import 'handles.dart';
import 'types/ad_format.dart';
import 'types/ad_request.dart';
import 'types/ad_size.dart';
import 'types/ad_value.dart';
import 'types/diagnostics.dart';
import 'types/native_template.dart';
import 'types/outcomes.dart';
import 'types/request_configuration.dart';
import 'types/response_info.dart';

/// Optional synchronous fast-path capabilities unlocked by Flutter 3.50+
/// direct native interop (Option 6: `JNIgen` / `FFIgen` / Pigeon Native).
abstract class SyncCapabilities {
  AdSize resolveLargeAnchoredAdaptiveBannerSizeSync({
    required int width,
    AdOrientation orientation = AdOrientation.current,
  });

  bool canRequestAdsSync();

  bool isPreloadedAdAvailableSync({
    required PreloadableAdFormat format,
    required String preloadId,
  });
}

/// Federated platform interface for `google_mobile_ads` v10+.
abstract class GoogleAdsPlatform extends PlatformInterface {
  GoogleAdsPlatform() : super(token: _token);

  static final Object _token = Object();
  static GoogleAdsPlatform _instance = _UnimplementedGoogleAdsPlatform();

  static GoogleAdsPlatform get instance => _instance;

  static set instance(GoogleAdsPlatform instance) {
    PlatformInterface.verify(instance, _token);
    _instance = instance;
  }

  /// Optional synchronous interop fast-path when backed by Direct Native Interop.
  SyncCapabilities? get syncCapabilities => null;

  /// UMP consent platform implementation.
  ConsentPlatform get consent;

  /// Foreground / background lifecycle events.
  Stream<AppState> get appStateStream;

  /// Emits when mediation adapter initialization (Phase 2) finishes.
  Stream<InitializationStatus> get adapterInitializationStream;

  /// Stream of events from native `*AdPreloader` buffers.
  Stream<PreloadEvent> get preloadEvents;

  /// Initializes the core native SDK (Phase 1) and returns once ad APIs are
  /// safe to call. Mediation adapter readiness arrives on
  /// [adapterInitializationStream].
  Future<void> initialize({
    RequestConfiguration? requestConfiguration,
    bool disableMediationAdapterInitialization = false,
  });

  Future<PreflightCheckResult> runPreflightCheck();

  Future<String> getVersionString();

  Future<void> updateRequestConfiguration(RequestConfiguration configuration);

  Future<RequestConfiguration> getRequestConfiguration();

  Future<void> setAppMuted(bool muted);

  Future<void> setAppVolume(double volume);

  Future<void> disableMediationInitialization();

  Future<void> openAdInspector();

  Future<void> openDebugMenu(String adUnitId);

  Future<void> registerWebView(int webViewId);

  Future<AdSize> resolveLargeAnchoredAdaptiveBannerSize({
    required int width,
    AdOrientation orientation = AdOrientation.current,
  });

  Future<AdSize> resolveInlineAdaptiveBannerSize({
    required int width,
    AdOrientation orientation = AdOrientation.current,
    int? maxHeight,
  });

  Future<AdLoadResult<BannerAdHandle>> loadBanner({
    required String adUnitId,
    required List<AdSize> sizes,
    AdRequest request = const AdRequest(),
  });

  Future<AdLoadResult<NativeAdHandle>> loadNative({
    required String adUnitId,
    AdRequest request = const AdRequest(),
    NativeAdOptions options = const NativeAdOptions(),
    NativeAdTemplate? template,
    NativeAdStyleData? style,
    String? factoryId,
    Map<String, Object?>? customOptions,
    double? initialWidth,
  });

  Future<AdLoadResult<FullScreenAdHandle>> loadInterstitial({
    required String adUnitId,
    AdRequest request = const AdRequest(),
  });

  Future<AdLoadResult<FullScreenAdHandle>> loadRewarded({
    required String adUnitId,
    AdRequest request = const AdRequest(),
  });

  Future<AdLoadResult<FullScreenAdHandle>> loadRewardedInterstitial({
    required String adUnitId,
    AdRequest request = const AdRequest(),
  });

  Future<AdLoadResult<FullScreenAdHandle>> loadAppOpen({
    required String adUnitId,
    AdRequest request = const AdRequest(),
  });

  Future<bool> startPreloading({
    required PreloadableAdFormat format,
    required String preloadId,
    required String adUnitId,
    AdRequest request = const AdRequest(),
    int bufferSize = 2,
  });

  Future<FullScreenAdHandle?> pollPreloadedAd({
    required PreloadableAdFormat format,
    required String preloadId,
  });

  Future<ResponseInfo?> peekPreloadedResponseInfo({
    required PreloadableAdFormat format,
    required String preloadId,
  });

  Future<bool> isPreloadedAdAvailable({
    required PreloadableAdFormat format,
    required String preloadId,
  });

  Future<int> getNumPreloadedAdsAvailable({
    required PreloadableAdFormat format,
    required String preloadId,
  });

  Future<void> destroyPreloader({
    required PreloadableAdFormat format,
    required String preloadId,
  });

  Future<void> destroyAllPreloaders({
    required PreloadableAdFormat format,
  });
}

final class _UnimplementedGoogleAdsPlatform extends GoogleAdsPlatform {
  @override
  ConsentPlatform get consent =>
      throw UnimplementedError('consent has not been implemented.');

  @override
  Stream<AppState> get appStateStream =>
      throw UnimplementedError('appStateStream has not been implemented.');

  @override
  Stream<InitializationStatus> get adapterInitializationStream =>
      throw UnimplementedError(
        'adapterInitializationStream has not been implemented.',
      );

  @override
  Stream<PreloadEvent> get preloadEvents =>
      throw UnimplementedError('preloadEvents has not been implemented.');

  @override
  Future<void> initialize({
    RequestConfiguration? requestConfiguration,
    bool disableMediationAdapterInitialization = false,
  }) =>
      throw UnimplementedError('initialize() has not been implemented.');

  @override
  Future<PreflightCheckResult> runPreflightCheck() =>
      throw UnimplementedError('runPreflightCheck() has not been implemented.');

  @override
  Future<String> getVersionString() =>
      throw UnimplementedError('getVersionString() has not been implemented.');

  @override
  Future<void> updateRequestConfiguration(RequestConfiguration configuration) =>
      throw UnimplementedError(
        'updateRequestConfiguration() has not been implemented.',
      );

  @override
  Future<RequestConfiguration> getRequestConfiguration() =>
      throw UnimplementedError(
        'getRequestConfiguration() has not been implemented.',
      );

  @override
  Future<void> setAppMuted(bool muted) =>
      throw UnimplementedError('setAppMuted() has not been implemented.');

  @override
  Future<void> setAppVolume(double volume) =>
      throw UnimplementedError('setAppVolume() has not been implemented.');

  @override
  Future<void> disableMediationInitialization() => throw UnimplementedError(
        'disableMediationInitialization() has not been implemented.',
      );

  @override
  Future<void> openAdInspector() =>
      throw UnimplementedError('openAdInspector() has not been implemented.');

  @override
  Future<void> openDebugMenu(String adUnitId) =>
      throw UnimplementedError('openDebugMenu() has not been implemented.');

  @override
  Future<void> registerWebView(int webViewId) =>
      throw UnimplementedError('registerWebView() has not been implemented.');

  @override
  Future<AdSize> resolveLargeAnchoredAdaptiveBannerSize({
    required int width,
    AdOrientation orientation = AdOrientation.current,
  }) =>
      throw UnimplementedError(
        'resolveLargeAnchoredAdaptiveBannerSize() has not been implemented.',
      );

  @override
  Future<AdSize> resolveInlineAdaptiveBannerSize({
    required int width,
    AdOrientation orientation = AdOrientation.current,
    int? maxHeight,
  }) =>
      throw UnimplementedError(
        'resolveInlineAdaptiveBannerSize() has not been implemented.',
      );

  @override
  Future<AdLoadResult<BannerAdHandle>> loadBanner({
    required String adUnitId,
    required List<AdSize> sizes,
    AdRequest request = const AdRequest(),
  }) =>
      throw UnimplementedError('loadBanner() has not been implemented.');

  @override
  Future<AdLoadResult<NativeAdHandle>> loadNative({
    required String adUnitId,
    AdRequest request = const AdRequest(),
    NativeAdOptions options = const NativeAdOptions(),
    NativeAdTemplate? template,
    NativeAdStyleData? style,
    String? factoryId,
    Map<String, Object?>? customOptions,
    double? initialWidth,
  }) =>
      throw UnimplementedError('loadNative() has not been implemented.');

  @override
  Future<AdLoadResult<FullScreenAdHandle>> loadInterstitial({
    required String adUnitId,
    AdRequest request = const AdRequest(),
  }) =>
      throw UnimplementedError('loadInterstitial() has not been implemented.');

  @override
  Future<AdLoadResult<FullScreenAdHandle>> loadRewarded({
    required String adUnitId,
    AdRequest request = const AdRequest(),
  }) =>
      throw UnimplementedError('loadRewarded() has not been implemented.');

  @override
  Future<AdLoadResult<FullScreenAdHandle>> loadRewardedInterstitial({
    required String adUnitId,
    AdRequest request = const AdRequest(),
  }) =>
      throw UnimplementedError(
        'loadRewardedInterstitial() has not been implemented.',
      );

  @override
  Future<AdLoadResult<FullScreenAdHandle>> loadAppOpen({
    required String adUnitId,
    AdRequest request = const AdRequest(),
  }) =>
      throw UnimplementedError('loadAppOpen() has not been implemented.');

  @override
  Future<bool> startPreloading({
    required PreloadableAdFormat format,
    required String preloadId,
    required String adUnitId,
    AdRequest request = const AdRequest(),
    int bufferSize = 2,
  }) =>
      throw UnimplementedError('startPreloading() has not been implemented.');

  @override
  Future<FullScreenAdHandle?> pollPreloadedAd({
    required PreloadableAdFormat format,
    required String preloadId,
  }) =>
      throw UnimplementedError('pollPreloadedAd() has not been implemented.');

  @override
  Future<ResponseInfo?> peekPreloadedResponseInfo({
    required PreloadableAdFormat format,
    required String preloadId,
  }) =>
      throw UnimplementedError(
        'peekPreloadedResponseInfo() has not been implemented.',
      );

  @override
  Future<bool> isPreloadedAdAvailable({
    required PreloadableAdFormat format,
    required String preloadId,
  }) =>
      throw UnimplementedError(
        'isPreloadedAdAvailable() has not been implemented.',
      );

  @override
  Future<int> getNumPreloadedAdsAvailable({
    required PreloadableAdFormat format,
    required String preloadId,
  }) =>
      throw UnimplementedError(
        'getNumPreloadedAdsAvailable() has not been implemented.',
      );

  @override
  Future<void> destroyPreloader({
    required PreloadableAdFormat format,
    required String preloadId,
  }) =>
      throw UnimplementedError('destroyPreloader() has not been implemented.');

  @override
  Future<void> destroyAllPreloaders({
    required PreloadableAdFormat format,
  }) =>
      throw UnimplementedError(
        'destroyAllPreloaders() has not been implemented.',
      );
}
