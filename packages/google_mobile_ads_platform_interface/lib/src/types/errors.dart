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

import 'package:meta/meta.dart';

import 'ad_format.dart';
import 'response_info.dart';

/// Canonical cross-platform load failure reasons normalized from Decagon
/// Android (`LoadAdError.ErrorCode`) and Nonagon iOS (`GADErrorCode`).
enum AdLoadFailureReason {
  noFill,
  mediationNoFill,
  networkError,
  invalidRequest,
  internalError,
  serverError,
  appIdMissing,
  adapterNotFound,
  timeout,
  cancelled,
  invalidAdResponse,
  adResponseAlreadyUsed,
  unknown,
}

/// Canonical cross-platform full-screen presentation failure reasons.
enum AdPresentationFailureReason {
  internalError,
  adAlreadyUsed,
  appNotInForeground,
  adNotReady,
  noPresentingController,
  mediationShowError,
  unknown,
}

/// Canonical cross-platform UMP consent failure reasons.
enum AdConsentFailureReason {
  internalError,
  invalidOperation,
  networkError,
  misconfiguration,
  formAlreadyUsed,
  formUnavailable,
  unknown,
}

/// Platform identifier used when normalizing raw native error codes.
enum NativeAdPlatform {
  android,
  ios,
  unknown,
}

/// Exhaustive sealed error hierarchy for all Google Mobile Ads failures.
@immutable
sealed class AdException implements Exception {
  const AdException({
    required this.message,
    required this.remediationHint,
    required this.documentationUri,
    this.rawPlatformCode,
    this.rawPlatformDomain,
    this.isRetryableByPreloader = false,
  });

  final String message;
  final String remediationHint;
  final Uri documentationUri;
  final int? rawPlatformCode;
  final String? rawPlatformDomain;
  final bool isRetryableByPreloader;

  String toDiagnosticReport();

  @override
  String toString() => toDiagnosticReport();
}

/// Failure loading an ad from AdMob, GAM, or mediation.
final class AdLoadException extends AdException {
  const AdLoadException({
    required this.reason,
    required this.adUnitId,
    required this.format,
    required super.message,
    required super.remediationHint,
    required super.documentationUri,
    this.latency = Duration.zero,
    this.responseInfo,
    this.waterfall,
    super.rawPlatformCode,
    super.rawPlatformDomain,
    super.isRetryableByPreloader,
  });

  final AdLoadFailureReason reason;
  final String adUnitId;
  final AdFormat format;
  final Duration latency;
  final ResponseInfo? responseInfo;
  final MediationWaterfallReport? waterfall;

  @override
  String toDiagnosticReport() {
    final StringBuffer buffer = StringBuffer()
      ..writeln(
        '[GMA Flutter] ${format.name} ad failed to load (${latency.inMilliseconds}ms)',
      )
      ..writeln(
        '  Reason:      AdLoadFailureReason.${reason.name}'
        '${rawPlatformCode != null ? ' (platform: ${rawPlatformDomain ?? 'unknown'} code=$rawPlatformCode)' : ''}',
      )
      ..writeln('  Ad Unit:     $adUnitId');
    if (waterfall != null && waterfall!.attempts.isNotEmpty) {
      buffer.writeln('  Waterfall:   ${waterfall!.toDiagnosticSummary()}');
    }
    buffer
      ..writeln('  Next Action: $remediationHint')
      ..write('  Docs:        $documentationUri');
    return buffer.toString();
  }
}

/// Failure presenting an already-loaded full-screen ad.
final class AdPresentationException extends AdException {
  const AdPresentationException({
    required this.reason,
    required this.adUnitId,
    required this.format,
    required super.message,
    required super.remediationHint,
    required super.documentationUri,
    super.rawPlatformCode,
    super.rawPlatformDomain,
  });

  final AdPresentationFailureReason reason;
  final String adUnitId;
  final AdFormat format;

  @override
  String toDiagnosticReport() {
    return '[GMA Flutter] ${format.name} ad failed to present\n'
        '  Reason:      AdPresentationFailureReason.${reason.name}'
        '${rawPlatformCode != null ? ' (platform: ${rawPlatformDomain ?? 'unknown'} code=$rawPlatformCode)' : ''}\n'
        '  Ad Unit:     $adUnitId\n'
        '  Next Action: $remediationHint\n'
        '  Docs:        $documentationUri';
  }
}

/// Failure updating or presenting a UMP consent form.
final class AdConsentException extends AdException {
  const AdConsentException({
    required this.reason,
    required super.message,
    required super.remediationHint,
    required super.documentationUri,
    super.rawPlatformCode,
    super.rawPlatformDomain,
  });

  final AdConsentFailureReason reason;

  @override
  String toDiagnosticReport() {
    return '[GMA Flutter] UMP consent error\n'
        '  Reason:      AdConsentFailureReason.${reason.name}'
        '${rawPlatformCode != null ? ' (code=$rawPlatformCode)' : ''}\n'
        '  Message:     $message\n'
        '  Next Action: $remediationHint\n'
        '  Docs:        $documentationUri';
  }
}

/// Thrown strictly for programmer misuse or missing app configuration
/// (e.g. missing Android APPLICATION_ID or iOS GADApplicationIdentifier).
final class AdConfigurationException extends AdException {
  const AdConfigurationException({
    required super.message,
    required super.remediationHint,
    required super.documentationUri,
    super.rawPlatformCode,
    super.rawPlatformDomain,
  });

  @override
  String toDiagnosticReport() {
    return '[GMA Flutter] Configuration error: $message\n'
        '  Next Action: $remediationHint\n'
        '  Docs:        $documentationUri';
  }
}

/// Normalizes colliding Android Decagon and iOS Nonagon error codes into
/// canonical Dart 3 failure reasons with actionable remediation hints.
abstract final class PlatformErrorNormalizer {
  static final Uri _loadTroubleshootingUri =
      Uri.parse('https://support.google.com/admob/answer/9905175');
  static final Uri _umpTroubleshootingUri =
      Uri.parse('https://developers.google.com/admob/flutter/privacy');
  static final Uri _setupGuideUri =
      Uri.parse('https://developers.google.com/admob/flutter/quick-start');

  /// Maps raw Android Decagon `LoadAdError.ErrorCode.value` or iOS Nonagon
  /// `GADErrorCode` integer values into canonical [AdLoadFailureReason].
  static AdLoadFailureReason normalizeLoadErrorCode({
    required NativeAdPlatform platform,
    required int code,
  }) {
    return switch (platform) {
      NativeAdPlatform.android => switch (code) {
          0 => AdLoadFailureReason.internalError,
          1 => AdLoadFailureReason.invalidRequest,
          2 => AdLoadFailureReason.networkError,
          3 => AdLoadFailureReason.noFill,
          4 => AdLoadFailureReason.timeout,
          5 => AdLoadFailureReason.cancelled,
          6 => AdLoadFailureReason.adapterNotFound,
          8 => AdLoadFailureReason.appIdMissing,
          9 => AdLoadFailureReason.mediationNoFill,
          10 => AdLoadFailureReason.invalidAdResponse,
          11 => AdLoadFailureReason.adResponseAlreadyUsed,
          _ => AdLoadFailureReason.unknown,
        },
      NativeAdPlatform.ios => switch (code) {
          0 => AdLoadFailureReason.invalidRequest,
          1 => AdLoadFailureReason.noFill,
          2 => AdLoadFailureReason.networkError,
          3 => AdLoadFailureReason.serverError,
          5 => AdLoadFailureReason.timeout,
          7 => AdLoadFailureReason.adapterNotFound,
          8 => AdLoadFailureReason.appIdMissing,
          9 => AdLoadFailureReason.mediationNoFill,
          11 => AdLoadFailureReason.internalError,
          12 => AdLoadFailureReason.invalidAdResponse,
          _ => AdLoadFailureReason.unknown,
        },
      NativeAdPlatform.unknown => AdLoadFailureReason.unknown,
    };
  }

  /// Maps Android Decagon `FullScreenContentError.ErrorCode.value` or iOS
  /// `GADPresentationErrorCode` into canonical [AdPresentationFailureReason].
  static AdPresentationFailureReason normalizePresentationErrorCode({
    required NativeAdPlatform platform,
    required int code,
  }) {
    return switch (platform) {
      NativeAdPlatform.android => switch (code) {
          0 => AdPresentationFailureReason.internalError,
          1 => AdPresentationFailureReason.adAlreadyUsed,
          2 => AdPresentationFailureReason.appNotInForeground,
          3 => AdPresentationFailureReason.mediationShowError,
          4 => AdPresentationFailureReason.adNotReady,
          _ => AdPresentationFailureReason.unknown,
        },
      NativeAdPlatform.ios => switch (code) {
          15 => AdPresentationFailureReason.adNotReady,
          16 => AdPresentationFailureReason.adAlreadyUsed,
          17 => AdPresentationFailureReason.appNotInForeground,
          18 => AdPresentationFailureReason.adAlreadyUsed,
          19 => AdPresentationFailureReason.noPresentingController,
          20 => AdPresentationFailureReason.mediationShowError,
          _ => AdPresentationFailureReason.internalError,
        },
      NativeAdPlatform.unknown => AdPresentationFailureReason.unknown,
    };
  }

  /// Maps Android/iOS UMP `FormError` codes into canonical
  /// [AdConsentFailureReason].
  static AdConsentFailureReason normalizeConsentErrorCode({
    required NativeAdPlatform platform,
    required int code,
  }) {
    return switch (platform) {
      NativeAdPlatform.android => switch (code) {
          1 => AdConsentFailureReason.internalError,
          2 => AdConsentFailureReason.misconfiguration,
          3 => AdConsentFailureReason.networkError,
          4 => AdConsentFailureReason.invalidOperation,
          5 => AdConsentFailureReason.formUnavailable,
          _ => AdConsentFailureReason.unknown,
        },
      NativeAdPlatform.ios => switch (code) {
          1 => AdConsentFailureReason.internalError,
          2 => AdConsentFailureReason.misconfiguration,
          3 => AdConsentFailureReason.networkError,
          4 => AdConsentFailureReason.misconfiguration,
          5 => AdConsentFailureReason.formUnavailable,
          6 => AdConsentFailureReason.formAlreadyUsed,
          7 => AdConsentFailureReason.invalidOperation,
          _ => AdConsentFailureReason.unknown,
        },
      NativeAdPlatform.unknown => AdConsentFailureReason.unknown,
    };
  }

  static AdLoadException buildLoadException({
    required AdLoadFailureReason reason,
    required String adUnitId,
    required AdFormat format,
    required String message,
    Duration latency = Duration.zero,
    ResponseInfo? responseInfo,
    int? rawPlatformCode,
    String? rawPlatformDomain,
  }) {
    final MediationWaterfallReport? waterfall =
        responseInfo?.toWaterfallReport();
    return AdLoadException(
      reason: reason,
      adUnitId: adUnitId,
      format: format,
      message: message,
      latency: latency,
      responseInfo: responseInfo,
      waterfall: waterfall,
      rawPlatformCode: rawPlatformCode,
      rawPlatformDomain: rawPlatformDomain,
      isRetryableByPreloader: reason == AdLoadFailureReason.noFill ||
          reason == AdLoadFailureReason.mediationNoFill ||
          reason == AdLoadFailureReason.networkError ||
          reason == AdLoadFailureReason.serverError ||
          reason == AdLoadFailureReason.timeout,
      remediationHint: remediationForLoadReason(reason),
      documentationUri: documentationForLoadReason(reason),
    );
  }

  static AdPresentationException buildPresentationException({
    required AdPresentationFailureReason reason,
    required String adUnitId,
    required AdFormat format,
    required String message,
    int? rawPlatformCode,
    String? rawPlatformDomain,
  }) {
    return AdPresentationException(
      reason: reason,
      adUnitId: adUnitId,
      format: format,
      message: message,
      rawPlatformCode: rawPlatformCode,
      rawPlatformDomain: rawPlatformDomain,
      remediationHint: switch (reason) {
        AdPresentationFailureReason.adAlreadyUsed =>
          'Full-screen ads are single-use. Use an AdPlacement preloader or load a fresh ad.',
        AdPresentationFailureReason.appNotInForeground =>
          'Wait until AppState.foreground before presenting full-screen ads.',
        AdPresentationFailureReason.noPresentingController =>
          'Ensure a Flutter Activity (Android) or root UIViewController (iOS) is attached before calling show().',
        AdPresentationFailureReason.adNotReady =>
          'Check placement.value.isReady before showing, or pass FallbackBehavior.waitUpTo.',
        AdPresentationFailureReason.mediationShowError =>
          'Inspect mediation adapter logs and Ad Inspector to verify the winning network configuration.',
        AdPresentationFailureReason.internalError ||
        AdPresentationFailureReason.unknown =>
          'Check device logs and verify SDK initialization succeeded before calling show().',
      },
      documentationUri: _loadTroubleshootingUri,
    );
  }

  static AdConsentException buildConsentException({
    required AdConsentFailureReason reason,
    required String message,
    int? rawPlatformCode,
    String? rawPlatformDomain,
  }) {
    return AdConsentException(
      reason: reason,
      message: message,
      rawPlatformCode: rawPlatformCode,
      rawPlatformDomain: rawPlatformDomain,
      remediationHint: switch (reason) {
        AdConsentFailureReason.misconfiguration =>
          'Verify your AdMob App ID and GDPR/US privacy messages in the AdMob Funding Choices console.',
        AdConsentFailureReason.networkError =>
          'Retry consent info update on next foreground when network connectivity returns.',
        AdConsentFailureReason.formUnavailable =>
          'Ensure a privacy message is published for this app and region in AdMob.',
        AdConsentFailureReason.formAlreadyUsed =>
          'Load a fresh consent form via loadAndShowConsentFormIfRequired().',
        AdConsentFailureReason.invalidOperation ||
        AdConsentFailureReason.internalError ||
        AdConsentFailureReason.unknown =>
          'Ensure an Activity/UIViewController is attached before requesting or showing UMP forms.',
      },
      documentationUri: _umpTroubleshootingUri,
    );
  }

  static String remediationForLoadReason(AdLoadFailureReason reason) {
    return switch (reason) {
      AdLoadFailureReason.noFill =>
        'No ad inventory matched this request. In development, register testDeviceIds or use AdUnitId.test* constants.',
      AdLoadFailureReason.mediationNoFill =>
        'All mediation waterfall networks failed to fill. Inspect MediationWaterfallReport or open Ad Inspector.',
      AdLoadFailureReason.networkError =>
        'Check device internet connectivity and cleartext/ATS transport rules.',
      AdLoadFailureReason.invalidRequest =>
        'Verify the ad unit ID format, adaptive AdSize dimensions, and platform targeting parameters.',
      AdLoadFailureReason.appIdMissing =>
        'Add com.google.android.gms.ads.APPLICATION_ID (AndroidManifest.xml) or GADApplicationIdentifier (Info.plist).',
      AdLoadFailureReason.adapterNotFound =>
        'Verify the required gma_mediation_* plugin dependency is included and synced.',
      AdLoadFailureReason.timeout =>
        'Request timed out. Use Preloader-backed AdPlacements so ads warm up ahead of transition points.',
      AdLoadFailureReason.serverError =>
        'Temporary ad server error. Let native AdPreloader handle policy-compliant backoff.',
      AdLoadFailureReason.invalidAdResponse ||
      AdLoadFailureReason.adResponseAlreadyUsed =>
        'Ensure each ad response token is consumed once and matches the requesting ad unit.',
      AdLoadFailureReason.cancelled =>
        'The ad load was cancelled before completion (e.g. widget disposed or orientation changed).',
      AdLoadFailureReason.internalError ||
      AdLoadFailureReason.unknown =>
        'Inspect rawPlatformCode and MediationWaterfallReport, or run Ad Inspector to diagnose.',
    };
  }

  static Uri documentationForLoadReason(AdLoadFailureReason reason) {
    return switch (reason) {
      AdLoadFailureReason.appIdMissing => _setupGuideUri,
      AdLoadFailureReason.noFill =>
        _loadTroubleshootingUri.replace(fragment: 'no-fill'),
      AdLoadFailureReason.mediationNoFill =>
        _loadTroubleshootingUri.replace(fragment: 'mediation'),
      _ => _loadTroubleshootingUri,
    };
  }
}
