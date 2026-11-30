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

import '../ad_instance_manager.dart';
import '../request_configuration.dart';
import 'ad_diagnostics.dart';

/// Severity level for a startup preflight diagnostic check.
enum PreflightSeverity {
  /// Informational message.
  info,

  /// Non-fatal configuration issue likely to cause fill drops or policy risk.
  warning,

  /// Critical misconfiguration that prevents ads from loading.
  error,
}

/// One diagnostic finding produced by [MobileAdsPreflight].
class PreflightFinding {
  /// Creates a [PreflightFinding].
  const PreflightFinding({
    required this.code,
    required this.severity,
    required this.message,
    required this.remediationHint,
  });

  /// Stable machine-readable check code.
  final String code;

  /// Finding severity.
  final PreflightSeverity severity;

  /// Human-readable description.
  final String message;

  /// Recommended developer fix.
  final String remediationHint;

  /// Serializes this finding to JSON.
  Map<String, Object?> toJson() => <String, Object?>{
    'code': code,
    'severity': severity.name,
    'message': message,
    'remediationHint': remediationHint,
  };
}

/// Aggregated result from [MobileAdsPreflight.run].
class PreflightReport {
  /// Creates a [PreflightReport].
  const PreflightReport({
    required this.platform,
    required this.sdkStack,
    required this.sdkVersion,
    required this.hasApplicationId,
    this.applicationId,
    required this.findings,
  });

  /// Platform reported by native check (`android`, `ios`, or `unknown`).
  final String platform;

  /// Active native SDK stack (`playServices`, `adsNextGenSdk`, `nonagon`, or `unknown`).
  final String sdkStack;

  /// Native GMA SDK version string.
  final String sdkVersion;

  /// Whether the platform App ID is configured in manifest/Info.plist.
  final bool hasApplicationId;

  /// Configured platform App ID, if present.
  final String? applicationId;

  /// All findings detected during preflight.
  final List<PreflightFinding> findings;

  /// True if any finding has [PreflightSeverity.error].
  bool get hasErrors =>
      findings.any((PreflightFinding f) => f.severity == PreflightSeverity.error);

  /// True if any finding has [PreflightSeverity.warning].
  bool get hasWarnings => findings.any(
    (PreflightFinding f) => f.severity == PreflightSeverity.warning,
  );

  /// Serializes this report to JSON.
  Map<String, Object?> toJson() => <String, Object?>{
    'platform': platform,
    'sdkStack': sdkStack,
    'sdkVersion': sdkVersion,
    'hasApplicationId': hasApplicationId,
    'applicationId': applicationId,
    'hasErrors': hasErrors,
    'hasWarnings': hasWarnings,
    'findings': findings.map((PreflightFinding f) => f.toJson()).toList(),
  };

  /// Formats a concise multi-line console summary.
  String toConsoleSummary() {
    final StringBuffer buffer = StringBuffer()
      ..writeln('[GMA Preflight] platform=$platform stack=$sdkStack sdk=$sdkVersion');
    if (findings.isEmpty) {
      buffer.write('  All startup checks passed.');
    } else {
      for (final PreflightFinding finding in findings) {
        buffer.writeln(
          '  [${finding.severity.name.toUpperCase()}] ${finding.code}: ${finding.message}',
        );
        buffer.writeln('    Fix: ${finding.remediationHint}');
      }
    }
    return buffer.toString().trimRight();
  }
}

/// Startup preflight configuration validator (runs in debug mode or when invoked).
abstract final class MobileAdsPreflight {
  static const String _googleTestPublisherPrefix = 'ca-app-pub-3940256099942544';

  /// Runs native and Dart-side configuration checks.
  static Future<PreflightReport> run({
    RequestConfiguration? requestConfiguration,
    List<String> adUnitIds = const <String>[],
    bool? canRequestAds,
    bool logToConsole = true,
  }) async {
    final List<PreflightFinding> findings = <PreflightFinding>[];
    Map<dynamic, dynamic>? nativeConfig;
    try {
      nativeConfig = await instanceManager.checkConfiguration();
    } catch (_) {
      nativeConfig = null;
    }

    final String platform =
        (nativeConfig?['platform'] as String?) ??
        (defaultTargetPlatform == TargetPlatform.iOS ? 'ios' : 'android');
    final String sdkStack = (nativeConfig?['sdkStack'] as String?) ?? 'unknown';
    final String sdkVersion =
        (nativeConfig?['sdkVersion'] as String?) ?? 'unknown';
    final bool hasAppId = (nativeConfig?['hasApplicationId'] as bool?) ?? true;
    final String? appId = nativeConfig?['applicationId'] as String?;

    if (nativeConfig != null && !hasAppId) {
      findings.add(
        PreflightFinding(
          code: 'MISSING_APPLICATION_ID',
          severity: PreflightSeverity.error,
          message: platform == 'ios'
              ? 'GADApplicationIdentifier is missing from Info.plist.'
              : 'com.google.android.gms.ads.APPLICATION_ID is missing from AndroidManifest.xml.',
          remediationHint: platform == 'ios'
              ? 'Add <key>GADApplicationIdentifier</key> with your AdMob App ID to ios/Runner/Info.plist.'
              : 'Add <meta-data android:name="com.google.android.gms.ads.APPLICATION_ID" .../> inside <application> in AndroidManifest.xml.',
        ),
      );
    }

    if (platform == 'ios' &&
        nativeConfig != null &&
        nativeConfig['hasSkAdNetworkItems'] == false) {
      findings.add(
        const PreflightFinding(
          code: 'MISSING_SKADNETWORK_ITEMS',
          severity: PreflightSeverity.warning,
          message: 'SKAdNetworkItems is not configured in Info.plist.',
          remediationHint:
              'Add Google SKAdNetworkIdentifier entries to Info.plist for iOS attribution and monetization.',
        ),
      );
    }

    final bool hasTestDevices =
        (requestConfiguration?.testDeviceIds?.isNotEmpty ?? false);
    if (kDebugMode && !hasTestDevices) {
      for (final String adUnitId in adUnitIds) {
        if (adUnitId.isNotEmpty &&
            !adUnitId.startsWith(_googleTestPublisherPrefix)) {
          findings.add(
            PreflightFinding(
              code: 'LIVE_AD_UNIT_IN_DEBUG',
              severity: PreflightSeverity.warning,
              message:
                  'Live ad unit "$adUnitId" detected in debug mode without testDeviceIds.',
              remediationHint:
                  'Use AdUnitId.test* units or register testDeviceIds in RequestConfiguration to avoid invalid traffic.',
            ),
          );
        }
      }
    }

    if (canRequestAds == false) {
      findings.add(
        const PreflightFinding(
          code: 'CONSENT_CANNOT_REQUEST_ADS',
          severity: PreflightSeverity.info,
          message: 'ConsentInformation.canRequestAds() is currently false.',
          remediationHint:
              'Ad requests will remain gated until UMP consent completes or is reset for testing.',
        ),
      );
    }

    final PreflightReport report = PreflightReport(
      platform: platform,
      sdkStack: sdkStack,
      sdkVersion: sdkVersion,
      hasApplicationId: hasAppId,
      applicationId: appId,
      findings: List<PreflightFinding>.unmodifiable(findings),
    );
    AdDiagnostics.instance.recordPreflightReport(report.toJson());
    if (kDebugMode && logToConsole && findings.isNotEmpty) {
      debugPrint(report.toConsoleSummary());
    }
    return report;
  }
}
