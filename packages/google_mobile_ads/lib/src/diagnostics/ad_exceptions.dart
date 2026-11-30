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

import 'package:flutter/foundation.dart';

import '../ad_containers.dart';
import '../ump/form_error.dart';
import 'ad_format.dart';

/// Canonical cross-platform failure reasons for ad load operations.
enum AdLoadFailureReason {
  /// Ad server returned no matching inventory for the request.
  noFill,

  /// Mediation waterfall completed with no filling adapter.
  mediationNoFill,

  /// Request failed due to network connectivity issues.
  networkError,

  /// Request parameters, ad unit ID, or ad size were invalid.
  invalidRequest,

  /// Internal SDK error occurred while handling the request.
  internalError,

  /// Ad server returned an unexpected or malformed response.
  serverError,

  /// Android manifest `APPLICATION_ID` or iOS `GADApplicationIdentifier` is missing.
  appIdMissing,

  /// Mediation adapter class or configuration was not found or invalid.
  adapterNotFound,

  /// Ad request timed out before receiving a response.
  timeout,

  /// Ad request was cancelled before completion.
  cancelled,

  /// Unrecognized platform error code.
  unknown,
}

/// Canonical cross-platform failure reasons for full-screen ad presentation.
enum AdPresentationFailureReason {
  /// The ad was already shown and cannot be reused.
  adAlreadyUsed,

  /// The ad was not ready to be presented.
  adNotReady,

  /// The app was not in the foreground when `show()` was called.
  appNotInForeground,

  /// A mediation adapter failed to present the full-screen ad.
  mediationShowError,

  /// Presentation was invoked off the platform main/UI thread.
  notOnMainThread,

  /// Presentation failed because view controller or ad size state was invalid.
  invalidPresentationState,

  /// Internal SDK error occurred while presenting the ad.
  internalError,

  /// Unrecognized presentation error code.
  unknown,
}

/// Canonical cross-platform failure reasons for UMP consent operations.
enum AdConsentFailureReason {
  /// Network connectivity failed while updating consent information.
  networkError,

  /// UMP request or form presentation timed out.
  timeout,

  /// Invalid app ID or UMP publisher misconfiguration.
  misconfiguration,

  /// Invalid operation order (e.g., presenting before updating info or wrong controller).
  invalidOperation,

  /// Consent form was already presented and cannot be reused.
  formAlreadyUsed,

  /// No consent form is currently available to show.
  formUnavailable,

  /// Internal UMP or plugin error.
  internalError,

  /// Unrecognized UMP error code.
  unknown,
}

/// Base sealed exception hierarchy for Google Mobile Ads errors.
sealed class AdException implements Exception {
  /// Creates an [AdException].
  const AdException({
    required this.message,
    required this.remediationHint,
    required this.documentationUri,
    this.rawPlatformCode,
    this.rawPlatformDomain,
    this.isRetryableByPreloader = false,
  });

  /// Platform or SDK error description.
  final String message;

  /// Actionable remediation step for the developer.
  final String remediationHint;

  /// Direct troubleshooting documentation link.
  final Uri documentationUri;

  /// Raw native error integer preserved for support tickets.
  final int? rawPlatformCode;

  /// Raw native error domain preserved for support tickets.
  final String? rawPlatformDomain;

  /// Whether a native preloader can safely retry this class of error.
  final bool isRetryableByPreloader;

  /// Formats a human-readable diagnostic report card for console logs.
  String toDiagnosticReport();

  @override
  String toString() => '$runtimeType($message, code: $rawPlatformCode, domain: $rawPlatformDomain)';
}

/// Exception describing a failed ad load with normalized cross-platform reason.
final class AdLoadException extends AdException {
  /// Creates an [AdLoadException].
  const AdLoadException({
    required this.reason,
    required this.adUnitId,
    required this.format,
    required this.latency,
    required super.message,
    required super.remediationHint,
    required super.documentationUri,
    super.rawPlatformCode,
    super.rawPlatformDomain,
    super.isRetryableByPreloader,
    this.waterfall,
  });

  /// Canonical cross-platform load failure reason.
  final AdLoadFailureReason reason;

  /// Ad unit ID that failed to load.
  final String adUnitId;

  /// Format of the ad that failed to load.
  final AdFormat format;

  /// End-to-end load duration measured in Dart.
  final Duration latency;

  /// Parsed mediation waterfall report if `ResponseInfo` was provided.
  final MediationWaterfallReport? waterfall;

  @override
  String toDiagnosticReport() {
    final StringBuffer buffer = StringBuffer()
      ..writeln('[GMA Flutter] ${format.name} failed to load (${latency.inMilliseconds}ms)')
      ..writeln('  Reason:      $reason (code=$rawPlatformCode, domain=$rawPlatformDomain)')
      ..writeln('  Ad Unit:     $adUnitId')
      ..writeln('  Message:     $message');
    if (waterfall != null && waterfall!.attempts.isNotEmpty) {
      buffer.writeln('  Waterfall:   ${waterfall!.summaryLine()}');
    }
    buffer
      ..writeln('  Next Action: $remediationHint')
      ..write('  Docs:        $documentationUri');
    return buffer.toString();
  }
}

/// Exception describing a failed full-screen ad presentation.
final class AdPresentationException extends AdException {
  /// Creates an [AdPresentationException].
  const AdPresentationException({
    required this.reason,
    required this.adUnitId,
    required this.format,
    required super.message,
    required super.remediationHint,
    required super.documentationUri,
    super.rawPlatformCode,
    super.rawPlatformDomain,
  }) : super(isRetryableByPreloader: false);

  /// Canonical cross-platform presentation failure reason.
  final AdPresentationFailureReason reason;

  /// Ad unit ID that failed to show.
  final String adUnitId;

  /// Format of the ad that failed to show.
  final AdFormat format;

  @override
  String toDiagnosticReport() {
    return '[GMA Flutter] ${format.name} failed to present\n'
        '  Reason:      $reason (code=$rawPlatformCode, domain=$rawPlatformDomain)\n'
        '  Ad Unit:     $adUnitId\n'
        '  Message:     $message\n'
        '  Next Action: $remediationHint\n'
        '  Docs:        $documentationUri';
  }
}

/// Exception describing a UMP consent failure.
final class AdConsentException extends AdException {
  /// Creates an [AdConsentException].
  const AdConsentException({
    required this.reason,
    required super.message,
    required super.remediationHint,
    required super.documentationUri,
    super.rawPlatformCode,
    super.rawPlatformDomain,
  }) : super(isRetryableByPreloader: false);

  /// Canonical cross-platform consent failure reason.
  final AdConsentFailureReason reason;

  @override
  String toDiagnosticReport() {
    return '[GMA Flutter] UMP consent error\n'
        '  Reason:      $reason (code=$rawPlatformCode, domain=$rawPlatformDomain)\n'
        '  Message:     $message\n'
        '  Next Action: $remediationHint\n'
        '  Docs:        $documentationUri';
  }
}

/// Exception describing programmer or manifest/plist configuration misuse.
final class AdConfigurationException extends AdException {
  /// Creates an [AdConfigurationException].
  const AdConfigurationException({
    required super.message,
    required super.remediationHint,
    required super.documentationUri,
    super.rawPlatformCode,
    super.rawPlatformDomain,
  }) : super(isRetryableByPreloader: false);

  @override
  String toDiagnosticReport() {
    return '[GMA Flutter] Configuration error\n'
        '  Message:     $message\n'
        '  Next Action: $remediationHint\n'
        '  Docs:        $documentationUri';
  }
}

/// One mediation adapter attempt within a [MediationWaterfallReport].
class MediationAdapterAttempt {
  /// Creates a [MediationAdapterAttempt].
  const MediationAdapterAttempt({
    required this.adapterClassName,
    required this.adSourceName,
    required this.adSourceInstanceName,
    required this.latency,
    required this.didWin,
    this.error,
    this.normalizedReason,
  });

  /// Adapter class name reported by the native SDK.
  final String adapterClassName;

  /// Human-readable ad source name (falls back to class name when empty).
  final String adSourceName;

  /// Ad source instance name configured in mediation.
  final String adSourceInstanceName;

  /// Time spent attempting this adapter.
  final Duration latency;

  /// True when this adapter filled the ad request.
  final bool didWin;

  /// Raw adapter error, if this adapter failed.
  final AdError? error;

  /// Normalized failure reason if this adapter failed.
  final AdLoadFailureReason? normalizedReason;

  /// Display label preferring [adSourceName] over [adapterClassName].
  String get displayName =>
      adSourceName.isNotEmpty ? adSourceName : adapterClassName;

  /// Converts this attempt into a JSON-encodable map for DevTools.
  Map<String, Object?> toJson() => <String, Object?>{
    'adapterClassName': adapterClassName,
    'adSourceName': adSourceName,
    'adSourceInstanceName': adSourceInstanceName,
    'displayName': displayName,
    'latencyMs': latency.inMilliseconds,
    'didWin': didWin,
    'errorCode': error?.code,
    'errorDomain': error?.domain,
    'errorMessage': error?.message,
    'normalizedReason': normalizedReason?.name,
  };
}

/// Structured summary of mediation waterfall execution parsed from [ResponseInfo].
class MediationWaterfallReport {
  /// Creates a [MediationWaterfallReport].
  const MediationWaterfallReport({
    this.responseId,
    this.winningAdapter,
    required this.attempts,
    required this.failedAdapters,
    this.slowestAdapter,
    required this.totalMediationLatency,
  });

  /// Builds a [MediationWaterfallReport] from a [ResponseInfo].
  factory MediationWaterfallReport.fromResponseInfo(
    ResponseInfo? responseInfo, {
    TargetPlatform? platform,
  }) {
    if (responseInfo == null) {
      return const MediationWaterfallReport(
        attempts: <MediationAdapterAttempt>[],
        failedAdapters: <MediationAdapterAttempt>[],
        totalMediationLatency: Duration.zero,
      );
    }

    final AdapterResponseInfo? loaded = responseInfo.loadedAdapterResponseInfo;
    final List<AdapterResponseInfo> rawList =
        responseInfo.adapterResponses ?? const <AdapterResponseInfo>[];
    final List<MediationAdapterAttempt> attempts = <MediationAdapterAttempt>[];
    final List<MediationAdapterAttempt> failed = <MediationAdapterAttempt>[];
    MediationAdapterAttempt? winner;
    MediationAdapterAttempt? slowest;
    int totalMs = 0;

    for (final AdapterResponseInfo info in rawList) {
      final bool isWinner = loaded != null
          ? info.adapterClassName == loaded.adapterClassName &&
                info.adSourceInstanceId == loaded.adSourceInstanceId &&
                info.adError == null
          : info.adError == null &&
                (responseInfo.mediationAdapterClassName == null ||
                    info.adapterClassName ==
                        responseInfo.mediationAdapterClassName);
      final Duration latency = Duration(milliseconds: info.latencyMillis);
      totalMs += info.latencyMillis;
      final AdLoadFailureReason? reason = info.adError == null
          ? null
          : AdErrorNormalizer.normalizeLoadError(
              code: info.adError!.code,
              domain: info.adError!.domain,
              platform: platform,
            );
      final MediationAdapterAttempt attempt = MediationAdapterAttempt(
        adapterClassName: info.adapterClassName,
        adSourceName: info.adSourceName,
        adSourceInstanceName: info.adSourceInstanceName,
        latency: latency,
        didWin: isWinner,
        error: info.adError,
        normalizedReason: reason,
      );
      attempts.add(attempt);
      if (isWinner) {
        winner = attempt;
      } else if (info.adError != null) {
        failed.add(attempt);
      }
      if (slowest == null || attempt.latency > slowest.latency) {
        slowest = attempt;
      }
    }

    if (winner == null && loaded != null) {
      winner = MediationAdapterAttempt(
        adapterClassName: loaded.adapterClassName,
        adSourceName: loaded.adSourceName,
        adSourceInstanceName: loaded.adSourceInstanceName,
        latency: Duration(milliseconds: loaded.latencyMillis),
        didWin: true,
      );
    }

    return MediationWaterfallReport(
      responseId: responseInfo.responseId,
      winningAdapter: winner,
      attempts: List<MediationAdapterAttempt>.unmodifiable(attempts),
      failedAdapters: List<MediationAdapterAttempt>.unmodifiable(failed),
      slowestAdapter: slowest,
      totalMediationLatency: Duration(milliseconds: totalMs),
    );
  }

  /// Ad response identifier, if available.
  final String? responseId;

  /// Adapter that filled the request, or null if no adapter filled.
  final MediationAdapterAttempt? winningAdapter;

  /// Ordered mediation adapter attempts in the waterfall.
  final List<MediationAdapterAttempt> attempts;

  /// Adapters that returned an error during the waterfall.
  final List<MediationAdapterAttempt> failedAdapters;

  /// Adapter with the highest latency in the waterfall.
  final MediationAdapterAttempt? slowestAdapter;

  /// Sum of adapter latencies reported in the waterfall.
  final Duration totalMediationLatency;

  /// Compact one-line summary of the waterfall execution.
  String summaryLine() {
    if (attempts.isEmpty) {
      return winningAdapter != null
          ? '1 adapter -> ${winningAdapter!.displayName} (${winningAdapter!.latency.inMilliseconds}ms: filled)'
          : 'No mediation adapter responses recorded';
    }
    final String joined = attempts
        .map((MediationAdapterAttempt a) {
          final String outcome = a.didWin
              ? 'filled'
              : (a.normalizedReason?.name ?? 'failed');
          return '${a.displayName} (${a.latency.inMilliseconds}ms: $outcome)';
        })
        .join(', ');
    return '${attempts.length} adapters tried -> $joined';
  }

  /// Formatted multi-line console card for debugging mediation waterfalls.
  String toDiagnosticReport() {
    final StringBuffer buffer = StringBuffer()
      ..writeln('[GMA Flutter] Mediation Waterfall (${totalMediationLatency.inMilliseconds}ms)');
    if (responseId != null && responseId!.isNotEmpty) {
      buffer.writeln('  Response ID: $responseId');
    }
    buffer.writeln(
      '  Winner:      ${winningAdapter?.displayName ?? 'None (unfilled)'}',
    );
    if (slowestAdapter != null) {
      buffer.writeln(
        '  Slowest:     ${slowestAdapter!.displayName} (${slowestAdapter!.latency.inMilliseconds}ms)',
      );
    }
    for (final MediationAdapterAttempt attempt in attempts) {
      final String status = attempt.didWin
          ? 'FILLED'
          : (attempt.normalizedReason?.name ?? 'FAILED');
      buffer.writeln(
        '  - ${attempt.displayName}: ${attempt.latency.inMilliseconds}ms [$status]',
      );
    }
    return buffer.toString().trimRight();
  }

  /// Converts this report into a JSON-encodable map for DevTools.
  Map<String, Object?> toJson() => <String, Object?>{
    'responseId': responseId,
    'winningAdapter': winningAdapter?.toJson(),
    'slowestAdapter': slowestAdapter?.toJson(),
    'totalMediationLatencyMs': totalMediationLatency.inMilliseconds,
    'attempts': attempts.map((MediationAdapterAttempt a) => a.toJson()).toList(),
    'failedCount': failedAdapters.length,
  };
}

/// Cross-platform normalizer resolving Android vs. iOS colliding error codes.
abstract final class AdErrorNormalizer {
  static final Uri _commonErrorsUri = Uri.parse(
    'https://support.google.com/admob/answer/9905175',
  );
  static final Uri _umpDocsUri = Uri.parse(
    'https://developers.google.com/admob/flutter/privacy',
  );

  static bool _isIosDomain(String? domain, TargetPlatform? platform) {
    final String normalized = (domain ?? '').toLowerCase();
    if (normalized.contains('admob') ||
        normalized.contains('gad') ||
        normalized.contains('ump') && normalized.contains('apple')) {
      return true;
    }
    if (normalized.contains('gms') ||
        normalized.contains('libraries.ads.mobile.sdk')) {
      return false;
    }
    return (platform ?? defaultTargetPlatform) == TargetPlatform.iOS;
  }

  /// Maps a platform load error code + domain into a canonical [AdLoadFailureReason].
  static AdLoadFailureReason normalizeLoadError({
    required int code,
    String? domain,
    TargetPlatform? platform,
  }) {
    if (_isIosDomain(domain, platform)) {
      switch (code) {
        case 0: // GADErrorInvalidRequest
        case 4: // GADErrorOSVersionTooLow
        case 10: // GADErrorMediationInvalidAdSize
        case 12: // GADErrorInvalidArgument
          return AdLoadFailureReason.invalidRequest;
        case 1: // GADErrorNoFill
          return AdLoadFailureReason.noFill;
        case 2: // GADErrorNetworkError
          return AdLoadFailureReason.networkError;
        case 3: // GADErrorServerError
        case 13: // GADErrorReceivedInvalidResponse
          return AdLoadFailureReason.serverError;
        case 5: // GADErrorTimeout
          return AdLoadFailureReason.timeout;
        case 7: // GADErrorMediationDataError
        case 8: // GADErrorMediationAdapterError
          return AdLoadFailureReason.adapterNotFound;
        case 9: // GADErrorMediationNoFill
          return AdLoadFailureReason.mediationNoFill;
        case 11: // GADErrorInternalError
          return AdLoadFailureReason.internalError;
        case 18: // GADErrorApplicationIdentifierMissing
          return AdLoadFailureReason.appIdMissing;
        default:
          return AdLoadFailureReason.unknown;
      }
    }

    // Android Play Services (com.google.android.gms.ads) & Decagon
    // (com.google.android.libraries.ads.mobile.sdk).
    switch (code) {
      case 0: // INTERNAL_ERROR
        return AdLoadFailureReason.internalError;
      case 1: // INVALID_REQUEST
      case 10: // REQUEST_ID_MISMATCH
      case 11: // INVALID_AD_STRING / INVALID_AD_RESPONSE
      case 12: // AD_RESPONSE_ALREADY_USED
        return AdLoadFailureReason.invalidRequest;
      case 2: // NETWORK_ERROR
        return AdLoadFailureReason.networkError;
      case 3: // NO_FILL
        return AdLoadFailureReason.noFill;
      case 4: // Decagon TIMEOUT
        return AdLoadFailureReason.timeout;
      case 5: // Decagon CANCELLED
        return AdLoadFailureReason.cancelled;
      case 7: // Decagon NOT_FOUND
        return AdLoadFailureReason.adapterNotFound;
      case 8: // APP_ID_MISSING
        return AdLoadFailureReason.appIdMissing;
      case 9: // Play Services MEDIATION_NO_FILL
        return AdLoadFailureReason.mediationNoFill;
      default:
        return AdLoadFailureReason.unknown;
    }
  }

  /// Maps a platform full-screen presentation error into [AdPresentationFailureReason].
  static AdPresentationFailureReason normalizePresentationError({
    required int code,
    String? domain,
    TargetPlatform? platform,
  }) {
    if (_isIosDomain(domain, platform)) {
      switch (code) {
        case 15: // GADPresentationErrorCodeAdNotReady
          return AdPresentationFailureReason.adNotReady;
        case 16: // GADPresentationErrorCodeAdTooLarge
          return AdPresentationFailureReason.invalidPresentationState;
        case 17: // GADPresentationErrorCodeInternal
          return AdPresentationFailureReason.internalError;
        case 18: // GADPresentationErrorCodeAdAlreadyUsed
          return AdPresentationFailureReason.adAlreadyUsed;
        case 19: // GADPresentationErrorNotMainThread
          return AdPresentationFailureReason.notOnMainThread;
        case 20: // GADPresentationErrorMediation
          return AdPresentationFailureReason.mediationShowError;
        case 21: // GADPresentationErrorCodeAppNotInForeground
          return AdPresentationFailureReason.appNotInForeground;
        default:
          return AdPresentationFailureReason.unknown;
      }
    }

    switch (code) {
      case 0: // INTERNAL_ERROR
        return AdPresentationFailureReason.internalError;
      case 1: // AD_REUSED
        return AdPresentationFailureReason.adAlreadyUsed;
      case 2: // NOT_READY
      case 5: // H5_SHOW_AD_NOT_LOADED
        return AdPresentationFailureReason.adNotReady;
      case 3: // APP_NOT_FOREGROUND
        return AdPresentationFailureReason.appNotInForeground;
      case 4: // MEDIATION_SHOW_ERROR
        return AdPresentationFailureReason.mediationShowError;
      default:
        return AdPresentationFailureReason.unknown;
    }
  }

  /// Maps a UMP [FormError] code into [AdConsentFailureReason].
  static AdConsentFailureReason normalizeConsentError({
    required int errorCode,
    TargetPlatform? platform,
  }) {
    if (errorCode == 0) {
      return AdConsentFailureReason.internalError;
    }
    final bool isIos = (platform ?? defaultTargetPlatform) == TargetPlatform.iOS;
    if (isIos) {
      switch (errorCode) {
        case 1: // UMPRequestErrorCodeInternal
        case 5: // UMPFormErrorCodeInternal
          return AdConsentFailureReason.internalError;
        case 2: // UMPRequestErrorCodeInvalidAppID
        case 4: // UMPRequestErrorCodeMisconfiguration
          return AdConsentFailureReason.misconfiguration;
        case 3: // UMPRequestErrorCodeNetwork
          return AdConsentFailureReason.networkError;
        case 6: // UMPFormErrorCodeAlreadyUsed
          return AdConsentFailureReason.formAlreadyUsed;
        case 7: // UMPFormErrorCodeUnavailable
          return AdConsentFailureReason.formUnavailable;
        case 8: // UMPFormErrorCodeTimeout
          return AdConsentFailureReason.timeout;
        case 9: // UMPFormErrorCodeInvalidViewController
          return AdConsentFailureReason.invalidOperation;
        default:
          return AdConsentFailureReason.unknown;
      }
    }
    switch (errorCode) {
      case 1: // INTERNAL_ERROR
        return AdConsentFailureReason.internalError;
      case 2: // INTERNET_ERROR
        return AdConsentFailureReason.networkError;
      case 3: // INVALID_OPERATION
        return AdConsentFailureReason.invalidOperation;
      case 4: // TIME_OUT
        return AdConsentFailureReason.timeout;
      default:
        return AdConsentFailureReason.unknown;
    }
  }

  /// Returns an actionable developer hint for a load failure reason.
  static String remediationHintForLoad(AdLoadFailureReason reason) {
    switch (reason) {
      case AdLoadFailureReason.noFill:
        return 'No ad inventory matched this request. In debug builds, register testDeviceIds or use AdUnitId.test* units.';
      case AdLoadFailureReason.mediationNoFill:
        return 'All mediation adapters returned no fill. Inspect MediationWaterfallReport or open Ad Inspector to check adapter mappings.';
      case AdLoadFailureReason.networkError:
        return 'Device lacks reliable connectivity. Avoid manual retry loops; let native AdPlacement preloaders handle backoff.';
      case AdLoadFailureReason.invalidRequest:
        return 'Verify adUnitId format, ad size (> 0 width), and RequestConfiguration parameters.';
      case AdLoadFailureReason.appIdMissing:
        return 'Add com.google.android.gms.ads.APPLICATION_ID to AndroidManifest.xml and GADApplicationIdentifier to Info.plist.';
      case AdLoadFailureReason.adapterNotFound:
        return 'Verify the third-party mediation adapter dependency is linked and configured in the AdMob UI.';
      case AdLoadFailureReason.timeout:
        return 'Ad request timed out. Prefer preloading full-screen ads with AdPlacement ahead of transition breaks.';
      case AdLoadFailureReason.serverError:
        return 'Transient ad server error. Check Ad Inspector and allow native preloader backoff to recover.';
      case AdLoadFailureReason.cancelled:
        return 'Ad request was cancelled before completion (e.g., widget unmounted or replaced).';
      case AdLoadFailureReason.internalError:
      case AdLoadFailureReason.unknown:
        return 'Check native logs and ResponseInfo details; ensure MobileAds.instance.bootstrap() completed before requesting ads.';
    }
  }

  /// Returns an actionable developer hint for a presentation failure reason.
  static String remediationHintForPresentation(AdPresentationFailureReason reason) {
    switch (reason) {
      case AdPresentationFailureReason.adAlreadyUsed:
        return 'Full-screen ads are single-use. Dispose and load a fresh ad or use AdPlacement.';
      case AdPresentationFailureReason.adNotReady:
        return 'Wait for the ad to finish loading (or check placement.value.isReady) before calling show().';
      case AdPresentationFailureReason.appNotInForeground:
        return 'Present full-screen ads only while the app is active in the foreground.';
      case AdPresentationFailureReason.mediationShowError:
        return 'Check mediation adapter SDK compatibility and Ad Inspector diagnostics.';
      case AdPresentationFailureReason.notOnMainThread:
        return 'Invoke show() only from the main UI isolate/thread.';
      case AdPresentationFailureReason.invalidPresentationState:
        return 'Ensure another modal or full-screen ad is not currently presented.';
      case AdPresentationFailureReason.internalError:
      case AdPresentationFailureReason.unknown:
        return 'Dispose this ad instance and request a new one on the next opportunity.';
    }
  }

  /// Returns an actionable developer hint for a UMP consent failure reason.
  static String remediationHintForConsent(AdConsentFailureReason reason) {
    switch (reason) {
      case AdConsentFailureReason.networkError:
        return 'Consent update requires network access. Proceed using cached ConsentInformation.canRequestAds() status.';
      case AdConsentFailureReason.timeout:
        return 'UMP form timed out. Retry consent update on the next foreground launch.';
      case AdConsentFailureReason.misconfiguration:
        return 'Verify Privacy & Messaging configuration in AdMob UI and check your App ID.';
      case AdConsentFailureReason.invalidOperation:
        return 'Ensure requestConsentInfoUpdate completes before presenting a consent form from an active screen.';
      case AdConsentFailureReason.formAlreadyUsed:
        return 'Load a new ConsentForm via loadAndShowConsentFormIfRequired() instead of reusing a shown form.';
      case AdConsentFailureReason.formUnavailable:
        return 'No consent form is configured or required for this user.';
      case AdConsentFailureReason.internalError:
      case AdConsentFailureReason.unknown:
        return 'Inspect UMP debug settings and verify device test hashed IDs.';
    }
  }

  /// Whether a native preloader can safely retry after [reason].
  static bool isRetryableLoadReason(AdLoadFailureReason reason) {
    switch (reason) {
      case AdLoadFailureReason.noFill:
      case AdLoadFailureReason.mediationNoFill:
      case AdLoadFailureReason.networkError:
      case AdLoadFailureReason.serverError:
      case AdLoadFailureReason.timeout:
        return true;
      case AdLoadFailureReason.invalidRequest:
      case AdLoadFailureReason.appIdMissing:
      case AdLoadFailureReason.adapterNotFound:
      case AdLoadFailureReason.cancelled:
      case AdLoadFailureReason.internalError:
      case AdLoadFailureReason.unknown:
        return false;
    }
  }

  /// Returns the documentation anchor URI for [reason].
  static Uri documentationUriForLoad(AdLoadFailureReason reason) {
    final String fragment = switch (reason) {
      AdLoadFailureReason.noFill || AdLoadFailureReason.mediationNoFill => 'no-fill',
      AdLoadFailureReason.networkError => 'network-error',
      AdLoadFailureReason.invalidRequest => 'invalid-request',
      AdLoadFailureReason.appIdMissing => 'app-id',
      _ => 'common-errors',
    };
    return _commonErrorsUri.replace(fragment: fragment);
  }

  /// Converts a legacy [LoadAdError] into a structured [AdLoadException].
  static AdLoadException fromLoadAdError(
    LoadAdError error, {
    String adUnitId = '',
    AdFormat format = AdFormat.banner,
    Duration latency = Duration.zero,
    TargetPlatform? platform,
  }) {
    final AdLoadFailureReason reason = normalizeLoadError(
      code: error.code,
      domain: error.domain,
      platform: platform,
    );
    return AdLoadException(
      reason: reason,
      adUnitId: adUnitId,
      format: format,
      latency: latency,
      message: error.message,
      remediationHint: remediationHintForLoad(reason),
      documentationUri: documentationUriForLoad(reason),
      rawPlatformCode: error.code,
      rawPlatformDomain: error.domain,
      isRetryableByPreloader: isRetryableLoadReason(reason),
      waterfall: error.responseInfo == null
          ? null
          : MediationWaterfallReport.fromResponseInfo(
              error.responseInfo,
              platform: platform,
            ),
    );
  }

  /// Converts a legacy [AdError] into an [AdPresentationException].
  static AdPresentationException fromPresentationAdError(
    AdError error, {
    String adUnitId = '',
    AdFormat format = AdFormat.interstitial,
    TargetPlatform? platform,
  }) {
    final AdPresentationFailureReason reason = normalizePresentationError(
      code: error.code,
      domain: error.domain,
      platform: platform,
    );
    return AdPresentationException(
      reason: reason,
      adUnitId: adUnitId,
      format: format,
      message: error.message,
      remediationHint: remediationHintForPresentation(reason),
      documentationUri: _commonErrorsUri,
      rawPlatformCode: error.code,
      rawPlatformDomain: error.domain,
    );
  }

  /// Converts a legacy UMP [FormError] into an [AdConsentException].
  static AdConsentException fromFormError(
    FormError error, {
    TargetPlatform? platform,
  }) {
    final AdConsentFailureReason reason = normalizeConsentError(
      errorCode: error.errorCode,
      platform: platform,
    );
    return AdConsentException(
      reason: reason,
      message: error.message,
      remediationHint: remediationHintForConsent(reason),
      documentationUri: _umpDocsUri,
      rawPlatformCode: error.errorCode,
      rawPlatformDomain:
          (platform ?? defaultTargetPlatform) == TargetPlatform.iOS
          ? 'UMPErrorDomain'
          : 'com.google.android.ump',
    );
  }
}

/// Non-breaking diagnostic extensions on [LoadAdError].
extension LoadAdErrorDiagnostics on LoadAdError {
  /// Normalized cross-platform load failure reason.
  AdLoadFailureReason get canonicalReason =>
      AdErrorNormalizer.normalizeLoadError(code: code, domain: domain);

  /// Converts this error to a structured [AdLoadException].
  AdLoadException toAdException({
    String adUnitId = '',
    AdFormat format = AdFormat.banner,
    Duration latency = Duration.zero,
    TargetPlatform? platform,
  }) => AdErrorNormalizer.fromLoadAdError(
    this,
    adUnitId: adUnitId,
    format: format,
    latency: latency,
    platform: platform,
  );

  /// Formats a human-readable diagnostic report card.
  String toDiagnosticReport({
    String adUnitId = '',
    AdFormat format = AdFormat.banner,
    Duration latency = Duration.zero,
  }) => toAdException(
    adUnitId: adUnitId,
    format: format,
    latency: latency,
  ).toDiagnosticReport();
}

/// Non-breaking diagnostic extensions on [AdError].
extension AdErrorDiagnostics on AdError {
  /// Normalized cross-platform load failure reason.
  AdLoadFailureReason get canonicalLoadReason =>
      AdErrorNormalizer.normalizeLoadError(code: code, domain: domain);

  /// Normalized cross-platform presentation failure reason.
  AdPresentationFailureReason get canonicalPresentationReason =>
      AdErrorNormalizer.normalizePresentationError(code: code, domain: domain);

  /// Converts this error to an [AdPresentationException].
  AdPresentationException toPresentationException({
    String adUnitId = '',
    AdFormat format = AdFormat.interstitial,
    TargetPlatform? platform,
  }) => AdErrorNormalizer.fromPresentationAdError(
    this,
    adUnitId: adUnitId,
    format: format,
    platform: platform,
  );

  /// Converts this error to an [AdLoadException].
  AdLoadException toAdException({
    String adUnitId = '',
    AdFormat format = AdFormat.banner,
    Duration latency = Duration.zero,
    TargetPlatform? platform,
  }) {
    if (this is LoadAdError) {
      return (this as LoadAdError).toAdException(
        adUnitId: adUnitId,
        format: format,
        latency: latency,
        platform: platform,
      );
    }
    final AdLoadFailureReason reason = AdErrorNormalizer.normalizeLoadError(
      code: code,
      domain: domain,
      platform: platform,
    );
    return AdLoadException(
      reason: reason,
      adUnitId: adUnitId,
      format: format,
      latency: latency,
      message: message,
      remediationHint: AdErrorNormalizer.remediationHintForLoad(reason),
      documentationUri: AdErrorNormalizer.documentationUriForLoad(reason),
      rawPlatformCode: code,
      rawPlatformDomain: domain,
      isRetryableByPreloader: AdErrorNormalizer.isRetryableLoadReason(reason),
    );
  }

  /// Formats a human-readable diagnostic report card.
  String toDiagnosticReport({
    String adUnitId = '',
    AdFormat format = AdFormat.interstitial,
  }) => toPresentationException(
    adUnitId: adUnitId,
    format: format,
  ).toDiagnosticReport();
}

/// Non-breaking diagnostic extensions on UMP [FormError].
extension FormErrorDiagnostics on FormError {
  /// Normalized cross-platform consent failure reason.
  AdConsentFailureReason get canonicalReason =>
      AdErrorNormalizer.normalizeConsentError(errorCode: errorCode);

  /// Converts this error to an [AdConsentException].
  AdConsentException toAdException({TargetPlatform? platform}) =>
      AdErrorNormalizer.fromFormError(this, platform: platform);

  /// Formats a human-readable diagnostic report card.
  String toDiagnosticReport({TargetPlatform? platform}) =>
      toAdException(platform: platform).toDiagnosticReport();
}

/// Non-breaking waterfall inspection extension on [ResponseInfo].
extension ResponseInfoDiagnostics on ResponseInfo {
  /// Builds a structured [MediationWaterfallReport] from this response.
  MediationWaterfallReport toWaterfallReport({TargetPlatform? platform}) =>
      MediationWaterfallReport.fromResponseInfo(this, platform: platform);
}
