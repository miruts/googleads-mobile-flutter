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

import '../diagnostics/ad_diagnostics.dart';
import '../diagnostics/ad_exceptions.dart';
import '../diagnostics/ad_preflight.dart';
import '../mobile_ads.dart';
import '../placements/ad_placement.dart';
import '../placements/fullscreen_ad_mutex.dart';
import '../request_configuration.dart';
import '../ump/consent_form.dart';
import '../ump/consent_information.dart';
import '../ump/consent_request_parameters.dart';
import '../ump/form_error.dart';

/// Consent orchestration configuration for [MobileAdsBootstrap.bootstrap].
class ConsentOptions {
  /// Creates a [ConsentOptions].
  const ConsentOptions({
    this.requestConsentOnLaunch = true,
    this.tagForUnderAgeOfConsent,
    this.debugGeography,
    this.testDeviceHashedIds,
    this.consentSyncId,
  });

  /// Requests consent info updates and presents the UMP form automatically if required.
  final bool requestConsentOnLaunch;

  /// Optional UMP under-age-of-consent tag.
  final bool? tagForUnderAgeOfConsent;

  /// Optional UMP debug geography override.
  final DebugGeography? debugGeography;

  /// Optional UMP test device hashed IDs.
  final List<String>? testDeviceHashedIds;

  /// Optional consent sync ID.
  final String? consentSyncId;

  /// Builds UMP [ConsentRequestParameters] from these options.
  ConsentRequestParameters toParameters() {
    ConsentDebugSettings? debugSettings;
    if (debugGeography != null || (testDeviceHashedIds?.isNotEmpty ?? false)) {
      debugSettings = ConsentDebugSettings(
        debugGeography: debugGeography,
        testIdentifiers: testDeviceHashedIds,
      );
    }
    return ConsentRequestParameters(
      tagForUnderAgeOfConsent: tagForUnderAgeOfConsent,
      consentDebugSettings: debugSettings,
      consentSyncId: consentSyncId,
    );
  }
}

/// Structured result returned by `MobileAds.instance.bootstrap(...)`.
class BootstrapResult {
  /// Creates a [BootstrapResult].
  const BootstrapResult({
    required this.sdkInitialized,
    required this.canRequestAds,
    required this.consentStatus,
    required this.privacyOptionsRequirementStatus,
    required this.preloadedPlacements,
    this.initializationStatus,
    this.consentError,
    this.preflightReport,
  });

  /// Whether [MobileAds.initialize] completed successfully.
  final bool sdkInitialized;

  /// Current `ConsentInformation.canRequestAds()` status.
  final bool canRequestAds;

  /// Current UMP [ConsentStatus].
  final ConsentStatus consentStatus;

  /// Whether a privacy options entry point is required in app settings.
  final PrivacyOptionsRequirementStatus privacyOptionsRequirementStatus;

  /// Placements warmed up during bootstrap.
  final List<AdPlacement<dynamic>> preloadedPlacements;

  /// Native SDK [InitializationStatus], if initialized.
  final InitializationStatus? initializationStatus;

  /// Normalized UMP error if consent gathering encountered an issue.
  final AdConsentException? consentError;

  /// Startup preflight diagnostic report (populated in debug mode or when requested).
  final PreflightReport? preflightReport;

  /// Convenience getter indicating whether a Privacy Options button should be shown.
  bool get isPrivacyOptionsRequired =>
      privacyOptionsRequirementStatus ==
      PrivacyOptionsRequirementStatus.required;
}

/// One-call startup orchestration extension on [MobileAds].
extension MobileAdsBootstrap on MobileAds {
  /// Orchestrates global [RequestConfiguration], UMP consent, cold-start SDK
  /// initialization (avoiding duplicate init races), optional [AdPlacement]
  /// preloader warm-up, telemetry registration, and debug preflight checks.
  Future<BootstrapResult> bootstrap({
    ConsentOptions consent = const ConsentOptions(),
    RequestConfiguration? requestConfiguration,
    List<AdPlacement<dynamic>> preload = const <AdPlacement<dynamic>>[],
    AdTelemetryObserver? observer,
    bool runPreflightInDebug = true,
  }) async {
    if (observer != null) {
      diagnostics.addObserver(observer);
    }

    if (requestConfiguration != null) {
      await updateRequestConfiguration(requestConfiguration);
    }

    Future<InitializationStatus>? initFuture;
    InitializationStatus? initializationStatus;

    Future<InitializationStatus> ensureInitializedOnce() {
      initFuture ??= initialize();
      return initFuture!;
    }

    AdConsentException? consentError;
    bool canRequestAds = true;
    ConsentStatus consentStatus = ConsentStatus.unknown;
    PrivacyOptionsRequirementStatus privacyStatus =
        PrivacyOptionsRequirementStatus.unknown;

    if (consent.requestConsentOnLaunch) {
      // Cold-start optimization: if prior session already allows ad requests,
      // begin SDK initialization in parallel with the UMP refresh.
      try {
        canRequestAds = await ConsentInformation.instance.canRequestAds();
      } catch (_) {
        canRequestAds = false;
      }
      if (canRequestAds) {
        unawaited(ensureInitializedOnce());
      }

      final Completer<FormError?> updateCompleter = Completer<FormError?>();
      ConsentInformation.instance.requestConsentInfoUpdate(
        consent.toParameters(),
        () {
          if (!updateCompleter.isCompleted) {
            updateCompleter.complete(null);
          }
        },
        (FormError error) {
          if (!updateCompleter.isCompleted) {
            updateCompleter.complete(error);
          }
        },
      );
      final FormError? updateError = await updateCompleter.future;

      if (updateError != null) {
        consentError = updateError.toAdException();
      } else {
        FullScreenAdMutex.setConsentFormOpen(true);
        try {
          final Completer<FormError?> formCompleter = Completer<FormError?>();
          await ConsentForm.loadAndShowConsentFormIfRequired((
            FormError? formError,
          ) {
            if (!formCompleter.isCompleted) {
              formCompleter.complete(formError);
            }
          });
          final FormError? formError = await formCompleter.future;
          if (formError != null) {
            consentError = formError.toAdException();
          }
        } finally {
          FullScreenAdMutex.setConsentFormOpen(false);
        }
      }

      try {
        canRequestAds = await ConsentInformation.instance.canRequestAds();
        consentStatus = await ConsentInformation.instance.getConsentStatus();
        privacyStatus = await ConsentInformation.instance
            .getPrivacyOptionsRequirementStatus();
      } catch (_) {
        // Keep last observed values if UMP queries fail in mock tests.
      }

      diagnostics.record(
        AdConsentUpdatedEvent(
          consentStatus: consentStatus,
          canRequestAds: canRequestAds,
          privacyOptionsStatus: privacyStatus,
          error: consentError,
        ),
      );
    }

    bool sdkInitialized = false;
    if (canRequestAds) {
      initializationStatus = await ensureInitializedOnce();
      sdkInitialized = true;
    }

    final List<AdPlacement<dynamic>> warmedPlacements =
        <AdPlacement<dynamic>>[];
    if (sdkInitialized && preload.isNotEmpty) {
      await Future.wait<void>(
        preload.map((AdPlacement<dynamic> p) async {
          await p.start();
          warmedPlacements.add(p);
        }),
      );
    }

    PreflightReport? preflightReport;
    if (kDebugMode && runPreflightInDebug) {
      preflightReport = await MobileAdsPreflight.run(
        requestConfiguration: requestConfiguration,
        adUnitIds: preload
            .map((AdPlacement<dynamic> p) => p.resolvedAdUnitId)
            .toList(),
        canRequestAds: canRequestAds,
      );
    }

    return BootstrapResult(
      sdkInitialized: sdkInitialized,
      canRequestAds: canRequestAds,
      consentStatus: consentStatus,
      privacyOptionsRequirementStatus: privacyStatus,
      preloadedPlacements: List<AdPlacement<dynamic>>.unmodifiable(
        warmedPlacements,
      ),
      initializationStatus: initializationStatus,
      consentError: consentError,
      preflightReport: preflightReport,
    );
  }
}
