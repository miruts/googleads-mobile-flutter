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

import 'package:flutter/foundation.dart';
import 'package:google_mobile_ads_platform_interface/google_mobile_ads_platform_interface.dart';

import 'ad_unit_id.dart';
import 'consent_config.dart';
import 'diagnostics.dart';
import 'full_screen_presentation_guard.dart';
import 'placements.dart';

/// Result returned by `GoogleAds.instance.start(...)`.
@immutable
final class GoogleAdsStartResult {
  const GoogleAdsStartResult({
    required this.initialized,
    required this.consent,
    this.initializationStatus,
    this.preflight,
    this.consentError,
  });

  final bool initialized;
  final ConsentSnapshot consent;
  final InitializationStatus? initializationStatus;
  final PreflightCheckResult? preflight;
  final AdConsentException? consentError;
}

/// Pure Future-based facade over UMP consent operations.
class ConsentManager {
  ConsentManager(this._diagnostics);

  final AdDiagnosticsController _diagnostics;

  ConsentPlatform get _platform => GoogleAdsPlatform.instance.consent;

  Future<ConsentSnapshot> getSnapshot() async {
    final bool canReq = await _platform.canRequestAds();
    final ConsentStatus status = await _platform.getConsentStatus();
    final PrivacyOptionsRequirementStatus privacy =
        await _platform.getPrivacyOptionsRequirementStatus();
    final ConsentSnapshot snapshot = ConsentSnapshot(
      canRequestAds: canReq,
      status: status,
      privacyOptionsStatus: privacy,
    );
    _diagnostics.updateConsentSnapshot(snapshot);
    return snapshot;
  }

  Future<bool> canRequestAds() => _platform.canRequestAds();

  Future<ConsentStatus> getConsentStatus() => _platform.getConsentStatus();

  Future<PrivacyOptionsRequirementStatus> getPrivacyOptionsRequirementStatus() =>
      _platform.getPrivacyOptionsRequirementStatus();

  Future<void> showPrivacyOptionsForm() async {
    await FullScreenPresentationGuard.instance.runExclusive(() async {
      await _platform.showPrivacyOptionsForm();
    });
    await getSnapshot();
  }

  Future<void> reset() async {
    await _platform.reset();
    await getSnapshot();
  }
}

/// Single clean-slate v10 entry point for Google Mobile Ads.
class GoogleAds {
  GoogleAds._() {
    consent = ConsentManager(diagnostics);
  }

  static final GoogleAds instance = GoogleAds._();

  final AdDiagnosticsController diagnostics = AdDiagnosticsController();
  late final ConsentManager consent;

  bool _sdkInitializeStarted = false;
  bool _useTestIdsInDebug = false;
  Future<InitializationStatus>? _initFuture;
  InitializationStatus? _lastInitStatus;

  bool get isInitialized => _lastInitStatus != null;

  /// Synchronous Option 6 fast-path when Direct Native Interop is active.
  bool? get canRequestAdsSync =>
      GoogleAdsPlatform.instance.syncCapabilities?.canRequestAdsSync();

  String resolveAdUnitId(
    AdUnitId adUnitId, {
    required AdFormat format,
    TargetPlatform? platformOverride,
  }) {
    return adUnitId.resolve(
      useTestIdsInDebug: _useTestIdsInDebug,
      format: format,
      platformOverride: platformOverride,
    );
  }

  /// Orchestrates UMP consent, cold-start SDK initialization, debug preflight
  /// checks, telemetry observers, DevTools VM service extensions, and
  /// full-screen preloader warm-up in one idempotent call.
  Future<GoogleAdsStartResult> start({
    ConsentConfig consent = const ConsentConfig.auto(),
    RequestConfiguration? requestConfiguration,
    List<AdPlacement> preload = const <AdPlacement>[],
    AdTelemetryObserver? observer,
    bool disableMediationAdapterInitialization = false,
    bool useTestIdsInDebug = false,
    bool runPreflightInDebug = true,
  }) async {
    _useTestIdsInDebug = useTestIdsInDebug;
    if (observer != null) {
      diagnostics.addObserver(observer);
    }

    diagnostics.registerVmServiceExtensions(
      onResetConsent: this.consent.reset,
      onOpenAdInspector: openAdInspector,
    );

    PreflightCheckResult? preflight;
    if (kDebugMode && runPreflightInDebug) {
      preflight = await GoogleAdsPlatform.instance.runPreflightCheck();
      diagnostics.recordPreflight(preflight);
    }

    if (requestConfiguration != null) {
      await GoogleAdsPlatform.instance.updateRequestConfiguration(
        requestConfiguration,
      );
    }

    Future<InitializationStatus> startSdkOnce() {
      if (_initFuture != null) return _initFuture!;
      _sdkInitializeStarted = true;
      _initFuture = GoogleAdsPlatform.instance
          .initialize(
        requestConfiguration: requestConfiguration,
        disableMediationAdapterInitialization:
            disableMediationAdapterInitialization,
      )
          .then((InitializationStatus status) {
        _lastInitStatus = status;
        return status;
      });
      return _initFuture!;
    }

    AdConsentException? consentError;
    if (consent.enabled) {
      // Official Google UMP cold-start pattern: start SDK immediately if
      // cached consent already allows ad requests while refreshing UMP in parallel.
      final bool cachedCanRequest = await this.consent.canRequestAds();
      if (cachedCanRequest) {
        unawaited(startSdkOnce());
      }

      try {
        await GoogleAdsPlatform.instance.consent.requestConsentInfoUpdate(
          consent.requestOptions,
        );
        await FullScreenPresentationGuard.instance.runExclusive(() async {
          await GoogleAdsPlatform.instance.consent
              .loadAndShowConsentFormIfRequired();
        });
      } on AdConsentException catch (e) {
        consentError = e;
        diagnostics.recordError(e);
        if (!consent.failOpenOnConsentError) {
          rethrow;
        }
      }
    }

    final ConsentSnapshot consentSnapshot = await this.consent.getSnapshot();
    InitializationStatus? status = _lastInitStatus;
    if (!consent.enabled || consentSnapshot.canRequestAds) {
      status = await startSdkOnce();
      if (preload.isNotEmpty) {
        await Future.wait(preload.map((AdPlacement p) => p.start()));
      }
    }

    return GoogleAdsStartResult(
      initialized: _sdkInitializeStarted && status != null,
      consent: consentSnapshot,
      initializationStatus: status,
      preflight: preflight,
      consentError: consentError,
    );
  }

  Future<String> getVersionString() =>
      GoogleAdsPlatform.instance.getVersionString();

  Future<void> updateRequestConfiguration(RequestConfiguration configuration) =>
      GoogleAdsPlatform.instance.updateRequestConfiguration(configuration);

  Future<RequestConfiguration> getRequestConfiguration() =>
      GoogleAdsPlatform.instance.getRequestConfiguration();

  Future<void> setAppMuted(bool muted) =>
      GoogleAdsPlatform.instance.setAppMuted(muted);

  Future<void> setAppVolume(double volume) =>
      GoogleAdsPlatform.instance.setAppVolume(volume);

  Future<void> openAdInspector() =>
      GoogleAdsPlatform.instance.openAdInspector();

  Future<void> openDebugMenu(AdUnitId adUnitId, {AdFormat format = AdFormat.banner}) =>
      GoogleAdsPlatform.instance.openDebugMenu(
        resolveAdUnitId(adUnitId, format: format),
      );

  Future<void> registerWebView(int webViewId) =>
      GoogleAdsPlatform.instance.registerWebView(webViewId);

  @visibleForTesting
  void resetForTesting() {
    _sdkInitializeStarted = false;
    _useTestIdsInDebug = false;
    _initFuture = null;
    _lastInitStatus = null;
    FullScreenPresentationGuard.instance.reset();
    diagnostics.reset();
  }
}
