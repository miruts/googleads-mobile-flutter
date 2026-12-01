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
    this.adaptersReady,
    this.initializationStatus,
    this.preflight,
    this.consentError,
  });

  final bool initialized;
  final ConsentSnapshot consent;
  final Future<InitializationStatus>? adaptersReady;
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
  bool _isReady = false;
  bool _useTestIdsInDebug = false;
  Future<void>? _activeStartFuture;
  Future<void>? _phase1Future;
  Completer<void> _readyCompleter = Completer<void>()..future.ignore();
  Completer<InitializationStatus> _adaptersCompleter =
      Completer<InitializationStatus>()..future.ignore();
  StreamSubscription<InitializationStatus>? _adapterInitSub;
  InitializationStatus? _lastAdaptersStatus;

  bool get isReady => _isReady;
  bool get isInitialized => _isReady;
  bool get areAdaptersReady => _lastAdaptersStatus != null;

  /// Completes as soon as Phase 1 (core SDK initialization) finishes.
  Future<void> get whenReady => _readyCompleter.future;

  /// Completes asynchronously when Phase 2 (mediation adapters) finishes.
  Future<InitializationStatus> get adaptersReady => _adaptersCompleter.future;

  InitializationStatus? get lastInitializationStatus => _lastAdaptersStatus;

  /// Suspends callers only while [start] is actively in flight before Phase 1
  /// finishes, supporting fire-and-forget `unawaited(GoogleAds.instance.start())`
  /// without native queuing locks.
  Future<void> ensureReadyIfStarting() async {
    if (_isReady) return;
    final Future<void>? inFlight = _activeStartFuture;
    if (inFlight == null) return;
    await Future.any<void>(<Future<void>>[
      _readyCompleter.future.catchError((Object _, StackTrace _) {}),
      inFlight.catchError((Object _, StackTrace _) {}),
    ]);
  }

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

  /// Orchestrates UMP consent, Phase 1 SDK initialization, debug preflight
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
  }) {
    final Future<GoogleAdsStartResult> run = _startInternal(
      consent: consent,
      requestConfiguration: requestConfiguration,
      preload: preload,
      observer: observer,
      disableMediationAdapterInitialization:
          disableMediationAdapterInitialization,
      useTestIdsInDebug: useTestIdsInDebug,
      runPreflightInDebug: runPreflightInDebug,
    );
    final Future<void> tracked = run.then((_) {});
    tracked.ignore();
    _activeStartFuture = tracked;
    tracked.whenComplete(() {
      if (identical(_activeStartFuture, tracked)) {
        _activeStartFuture = null;
      }
    });
    return run;
  }

  Future<GoogleAdsStartResult> _startInternal({
    required ConsentConfig consent,
    required RequestConfiguration? requestConfiguration,
    required List<AdPlacement> preload,
    required AdTelemetryObserver? observer,
    required bool disableMediationAdapterInitialization,
    required bool useTestIdsInDebug,
    required bool runPreflightInDebug,
  }) async {
    _useTestIdsInDebug = useTestIdsInDebug;
    if (observer != null) {
      diagnostics.addObserver(observer);
    }

    diagnostics.registerVmServiceExtensions(
      onResetConsent: this.consent.reset,
      onOpenAdInspector: openAdInspector,
    );

    _adapterInitSub ??=
        GoogleAdsPlatform.instance.adapterInitializationStream.listen(
      (InitializationStatus status) {
        _lastAdaptersStatus = status;
        if (!_adaptersCompleter.isCompleted) {
          _adaptersCompleter.complete(status);
        }
      },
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

    Future<void> startSdkOnce() {
      if (_phase1Future != null) return _phase1Future!;
      _sdkInitializeStarted = true;
      _phase1Future = GoogleAdsPlatform.instance
          .initialize(
        requestConfiguration: requestConfiguration,
        disableMediationAdapterInitialization:
            disableMediationAdapterInitialization,
      )
          .then((_) {
        _isReady = true;
        if (!_readyCompleter.isCompleted) {
          _readyCompleter.complete();
        }
      }).catchError((Object error, StackTrace stackTrace) {
        _phase1Future = null;
        _sdkInitializeStarted = false;
        if (!_readyCompleter.isCompleted) {
          _readyCompleter.completeError(error, stackTrace);
          _readyCompleter = Completer<void>()..future.ignore();
        }
        Error.throwWithStackTrace(error, stackTrace);
      });
      return _phase1Future!;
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
    if (!consent.enabled || consentSnapshot.canRequestAds) {
      await startSdkOnce();
      if (preload.isNotEmpty) {
        await Future.wait(preload.map((AdPlacement p) => p.start()));
      }
    }

    return GoogleAdsStartResult(
      initialized: _sdkInitializeStarted && _isReady,
      consent: consentSnapshot,
      adaptersReady: _isReady ? _adaptersCompleter.future : null,
      initializationStatus: _lastAdaptersStatus,
      preflight: preflight,
      consentError: consentError,
    );
  }

  Future<String> getVersionString() =>
      GoogleAdsPlatform.instance.getVersionString();

  Future<void> updateRequestConfiguration(
    RequestConfiguration configuration,
  ) async {
    await ensureReadyIfStarting();
    await GoogleAdsPlatform.instance.updateRequestConfiguration(configuration);
  }

  Future<RequestConfiguration> getRequestConfiguration() async {
    await ensureReadyIfStarting();
    return GoogleAdsPlatform.instance.getRequestConfiguration();
  }

  Future<void> setAppMuted(bool muted) async {
    await ensureReadyIfStarting();
    await GoogleAdsPlatform.instance.setAppMuted(muted);
  }

  Future<void> setAppVolume(double volume) async {
    await ensureReadyIfStarting();
    await GoogleAdsPlatform.instance.setAppVolume(volume);
  }

  Future<void> openAdInspector() async {
    await ensureReadyIfStarting();
    await GoogleAdsPlatform.instance.openAdInspector();
  }

  Future<void> openDebugMenu(
    AdUnitId adUnitId, {
    AdFormat format = AdFormat.banner,
  }) async {
    await ensureReadyIfStarting();
    await GoogleAdsPlatform.instance.openDebugMenu(
      resolveAdUnitId(adUnitId, format: format),
    );
  }

  Future<void> registerWebView(int webViewId) async {
    await ensureReadyIfStarting();
    await GoogleAdsPlatform.instance.registerWebView(webViewId);
  }

  @visibleForTesting
  void resetForTesting() {
    _sdkInitializeStarted = false;
    _isReady = false;
    _useTestIdsInDebug = false;
    _activeStartFuture = null;
    _phase1Future = null;
    _readyCompleter = Completer<void>()..future.ignore();
    _adaptersCompleter = Completer<InitializationStatus>()..future.ignore();
    unawaited(_adapterInitSub?.cancel());
    _adapterInitSub = null;
    _lastAdaptersStatus = null;
    FullScreenPresentationGuard.instance.reset();
    diagnostics.reset();
  }
}
