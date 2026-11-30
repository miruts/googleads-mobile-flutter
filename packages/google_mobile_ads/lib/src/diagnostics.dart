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

import 'package:flutter/foundation.dart';
import 'package:google_mobile_ads_platform_interface/google_mobile_ads_platform_interface.dart';

/// Structured diagnostic event emitted to observers and the DevTools extension.
@immutable
sealed class AdDiagnosticEvent {
  AdDiagnosticEvent({DateTime? timestamp})
      : timestamp = timestamp ?? DateTime.now();

  final DateTime timestamp;

  Map<String, Object?> toJson();
}

final class AdLoadSucceededDiagnostic extends AdDiagnosticEvent {
  AdLoadSucceededDiagnostic({
    required this.instanceId,
    required this.adUnitId,
    required this.format,
    required this.latency,
    this.responseInfo,
    super.timestamp,
  });

  final String instanceId;
  final String adUnitId;
  final AdFormat format;
  final Duration latency;
  final ResponseInfo? responseInfo;

  @override
  Map<String, Object?> toJson() => <String, Object?>{
        'kind': 'loadSucceeded',
        'timestamp': timestamp.toIso8601String(),
        'instanceId': instanceId,
        'adUnitId': adUnitId,
        'format': format.name,
        'latencyMs': latency.inMilliseconds,
        'winningAdapter':
            responseInfo?.loadedAdapterResponseInfo?.displayName ??
                responseInfo?.mediationAdapterClassName,
        'waterfall': responseInfo?.toWaterfallReport().toDiagnosticSummary(),
      };
}

final class AdLoadFailedDiagnostic extends AdDiagnosticEvent {
  AdLoadFailedDiagnostic({
    required this.error,
    super.timestamp,
  });

  final AdLoadException error;

  @override
  Map<String, Object?> toJson() => <String, Object?>{
        'kind': 'loadFailed',
        'timestamp': timestamp.toIso8601String(),
        'adUnitId': error.adUnitId,
        'format': error.format.name,
        'reason': error.reason.name,
        'latencyMs': error.latency.inMilliseconds,
        'message': error.message,
        'remediationHint': error.remediationHint,
        'rawPlatformCode': error.rawPlatformCode,
        'rawPlatformDomain': error.rawPlatformDomain,
        'waterfall': error.waterfall?.toDiagnosticSummary(),
      };
}

final class AdPaidDiagnostic extends AdDiagnosticEvent {
  AdPaidDiagnostic({
    required this.adUnitId,
    required this.format,
    required this.value,
    this.responseInfo,
    super.timestamp,
  });

  final String adUnitId;
  final AdFormat format;
  final AdValue value;
  final ResponseInfo? responseInfo;

  int get valueMicros => value.valueMicros;
  String get currencyCode => value.currencyCode;

  @override
  Map<String, Object?> toJson() => <String, Object?>{
        'kind': 'paid',
        'timestamp': timestamp.toIso8601String(),
        'adUnitId': adUnitId,
        'format': format.name,
        'valueMicros': value.valueMicros,
        'currencyCode': value.currencyCode,
        'precision': value.precision.name,
        'adSource': responseInfo?.loadedAdapterResponseInfo?.displayName,
      };
}

final class AdPresentationFailedDiagnostic extends AdDiagnosticEvent {
  AdPresentationFailedDiagnostic({
    required this.error,
    super.timestamp,
  });

  final AdPresentationException error;

  @override
  Map<String, Object?> toJson() => <String, Object?>{
        'kind': 'presentationFailed',
        'timestamp': timestamp.toIso8601String(),
        'adUnitId': error.adUnitId,
        'format': error.format.name,
        'reason': error.reason.name,
        'message': error.message,
        'remediationHint': error.remediationHint,
      };
}

final class AdPreflightDiagnostic extends AdDiagnosticEvent {
  AdPreflightDiagnostic({
    required this.result,
    super.timestamp,
  });

  final PreflightCheckResult result;

  @override
  Map<String, Object?> toJson() => <String, Object?>{
        'kind': 'preflight',
        'timestamp': timestamp.toIso8601String(),
        'hasApplicationId': result.hasApplicationId,
        'applicationId': result.applicationId,
        'skAdNetworkCount': result.skAdNetworkCount,
        'issues': result.issues
            .map(
              (PreflightIssue i) => <String, Object?>{
                'code': i.code,
                'severity': i.severity.name,
                'message': i.message,
                'remediation': i.remediation,
              },
            )
            .toList(growable: false),
      };
}

/// Pluggable Layer 3 production telemetry callbacks (Crashlytics, Analytics, BI).
class AdTelemetryObserver {
  const AdTelemetryObserver({
    this.onLoadSucceeded,
    this.onLoadFailed,
    this.onPaid,
    this.onWaterfallCompleted,
    this.onError,
  });

  final void Function(AdLoadSucceededDiagnostic event)? onLoadSucceeded;
  final void Function(AdLoadException error)? onLoadFailed;
  final void Function(AdPaidDiagnostic event)? onPaid;
  final void Function(MediationWaterfallReport report)? onWaterfallCompleted;
  final void Function(AdException error)? onError;
}

/// Snapshot of a live ad instance tracked for the DevTools Active Ads panel.
@immutable
final class TrackedAdSnapshot {
  const TrackedAdSnapshot({
    required this.instanceId,
    required this.adUnitId,
    required this.format,
    required this.createdAt,
    required this.isMounted,
    this.winningAdapter,
    this.latencyMs = 0,
  });

  final String instanceId;
  final String adUnitId;
  final AdFormat format;
  final DateTime createdAt;
  final bool isMounted;
  final String? winningAdapter;
  final int latencyMs;

  TrackedAdSnapshot copyWith({bool? isMounted}) => TrackedAdSnapshot(
        instanceId: instanceId,
        adUnitId: adUnitId,
        format: format,
        createdAt: createdAt,
        isMounted: isMounted ?? this.isMounted,
        winningAdapter: winningAdapter,
        latencyMs: latencyMs,
      );

  Map<String, Object?> toJson() => <String, Object?>{
        'instanceId': instanceId,
        'adUnitId': adUnitId,
        'format': format.name,
        'ageSeconds': DateTime.now().difference(createdAt).inSeconds,
        'isMounted': isMounted,
        'winningAdapter': winningAdapter,
        'latencyMs': latencyMs,
      };
}

/// Snapshot of a native `*AdPreloader` buffer for DevTools.
@immutable
final class PreloadBufferSnapshot {
  const PreloadBufferSnapshot({
    required this.preloadId,
    required this.adUnitId,
    required this.format,
    required this.availableCount,
    required this.bufferSize,
    this.status = 'idle',
    this.nextResponseId,
    this.lastErrorReason,
  });

  final String preloadId;
  final String adUnitId;
  final PreloadableAdFormat format;
  final int availableCount;
  final int bufferSize;
  final String status;
  final String? nextResponseId;
  final String? lastErrorReason;

  Map<String, Object?> toJson() => <String, Object?>{
        'preloadId': preloadId,
        'adUnitId': adUnitId,
        'format': format.name,
        'availableCount': availableCount,
        'bufferSize': bufferSize,
        'status': status,
        'nextResponseId': nextResponseId,
        'lastErrorReason': lastErrorReason,
      };
}

/// Central 3-layer diagnostics registry, event stream, and DevTools VM extension bridge.
class AdDiagnosticsController extends ChangeNotifier {
  static const int _maxRecentEvents = 100;
  static bool _vmExtensionsRegistered = false;

  final StreamController<AdDiagnosticEvent> _eventsController =
      StreamController<AdDiagnosticEvent>.broadcast();
  final List<AdDiagnosticEvent> _recentEvents = <AdDiagnosticEvent>[];
  final List<AdTelemetryObserver> _observers = <AdTelemetryObserver>[];
  final Map<String, TrackedAdSnapshot> _activeAds =
      <String, TrackedAdSnapshot>{};
  final Map<String, PreloadBufferSnapshot> _preloadBuffers =
      <String, PreloadBufferSnapshot>{};

  PreflightCheckResult? _lastPreflight;
  ConsentSnapshot? _lastConsentSnapshot;
  bool logDiagnosticCardsInDebug = true;

  Stream<AdDiagnosticEvent> get events => _eventsController.stream;

  List<AdDiagnosticEvent> get recentEvents =>
      List<AdDiagnosticEvent>.unmodifiable(_recentEvents);

  List<TrackedAdSnapshot> get activeAds =>
      List<TrackedAdSnapshot>.unmodifiable(_activeAds.values);

  List<PreloadBufferSnapshot> get preloadBuffers =>
      List<PreloadBufferSnapshot>.unmodifiable(_preloadBuffers.values);

  PreflightCheckResult? get lastPreflight => _lastPreflight;

  ConsentSnapshot? get lastConsentSnapshot => _lastConsentSnapshot;

  void addObserver(AdTelemetryObserver observer) {
    if (!_observers.contains(observer)) {
      _observers.add(observer);
    }
  }

  void removeObserver(AdTelemetryObserver observer) {
    _observers.remove(observer);
  }

  void recordPreflight(PreflightCheckResult result) {
    _lastPreflight = result;
    _pushEvent(AdPreflightDiagnostic(result: result));
    if (kDebugMode && logDiagnosticCardsInDebug) {
      for (final PreflightIssue issue in result.issues) {
        debugPrint(
          '[GMA Flutter Preflight][${issue.severity.name.toUpperCase()}] '
          '${issue.message} -> ${issue.remediation}',
        );
      }
    }
  }

  void updateConsentSnapshot(ConsentSnapshot snapshot) {
    _lastConsentSnapshot = snapshot;
    notifyListeners();
  }

  void registerActiveAd(TrackedAdSnapshot snapshot) {
    _activeAds[snapshot.instanceId] = snapshot;
    notifyListeners();
  }

  void markAdMounted(String instanceId, {required bool isMounted}) {
    final TrackedAdSnapshot? existing = _activeAds[instanceId];
    if (existing != null) {
      _activeAds[instanceId] = existing.copyWith(isMounted: isMounted);
      notifyListeners();
    }
  }

  void unregisterActiveAd(String instanceId) {
    if (_activeAds.remove(instanceId) != null) {
      notifyListeners();
    }
  }

  void updatePreloadBuffer(PreloadBufferSnapshot snapshot) {
    _preloadBuffers['${snapshot.format.name}::${snapshot.preloadId}'] =
        snapshot;
    notifyListeners();
  }

  void removePreloadBuffer(PreloadableAdFormat format, String preloadId) {
    if (_preloadBuffers.remove('${format.name}::$preloadId') != null) {
      notifyListeners();
    }
  }

  void recordLoadSuccess({
    required String instanceId,
    required String adUnitId,
    required AdFormat format,
    required Duration latency,
    ResponseInfo? responseInfo,
  }) {
    final AdLoadSucceededDiagnostic event = AdLoadSucceededDiagnostic(
      instanceId: instanceId,
      adUnitId: adUnitId,
      format: format,
      latency: latency,
      responseInfo: responseInfo,
    );
    _pushEvent(event);
    final MediationWaterfallReport? report = responseInfo?.toWaterfallReport();
    for (final AdTelemetryObserver observer in List<AdTelemetryObserver>.of(_observers)) {
      observer.onLoadSucceeded?.call(event);
      if (report != null) {
        observer.onWaterfallCompleted?.call(report);
      }
    }
  }

  void recordLoadFailure(AdLoadException error) {
    _pushEvent(AdLoadFailedDiagnostic(error: error));
    if (kDebugMode && logDiagnosticCardsInDebug) {
      debugPrint(error.toDiagnosticReport());
    }
    for (final AdTelemetryObserver observer in List<AdTelemetryObserver>.of(_observers)) {
      observer.onLoadFailed?.call(error);
      observer.onError?.call(error);
      if (error.waterfall != null) {
        observer.onWaterfallCompleted?.call(error.waterfall!);
      }
    }
  }

  void recordPaid({
    required String adUnitId,
    required AdFormat format,
    required AdValue value,
    ResponseInfo? responseInfo,
  }) {
    final AdPaidDiagnostic event = AdPaidDiagnostic(
      adUnitId: adUnitId,
      format: format,
      value: value,
      responseInfo: responseInfo,
    );
    _pushEvent(event);
    for (final AdTelemetryObserver observer in List<AdTelemetryObserver>.of(_observers)) {
      observer.onPaid?.call(event);
    }
  }

  void recordPresentationFailure(AdPresentationException error) {
    _pushEvent(AdPresentationFailedDiagnostic(error: error));
    if (kDebugMode && logDiagnosticCardsInDebug) {
      debugPrint(error.toDiagnosticReport());
    }
    for (final AdTelemetryObserver observer in List<AdTelemetryObserver>.of(_observers)) {
      observer.onError?.call(error);
    }
  }

  void recordError(AdException error) {
    for (final AdTelemetryObserver observer in List<AdTelemetryObserver>.of(_observers)) {
      observer.onError?.call(error);
    }
  }

  void clearEvents() {
    _recentEvents.clear();
    notifyListeners();
  }

  void _pushEvent(AdDiagnosticEvent event) {
    _recentEvents.add(event);
    if (_recentEvents.length > _maxRecentEvents) {
      _recentEvents.removeAt(0);
    }
    if (!_eventsController.isClosed) {
      _eventsController.add(event);
    }
    notifyListeners();
  }

  /// JSON snapshot consumed by the Flutter DevTools extension.
  Map<String, Object?> toJsonSnapshot() => <String, Object?>{
        'sdkVersion': '10.0.0-dev.1',
        'activeAds': _activeAds.values
            .map((TrackedAdSnapshot s) => s.toJson())
            .toList(growable: false),
        'preloadBuffers': _preloadBuffers.values
            .map((PreloadBufferSnapshot s) => s.toJson())
            .toList(growable: false),
        'recentEvents': _recentEvents
            .map((AdDiagnosticEvent e) => e.toJson())
            .toList(growable: false),
        'consent': _lastConsentSnapshot == null
            ? null
            : <String, Object?>{
                'canRequestAds': _lastConsentSnapshot!.canRequestAds,
                'status': _lastConsentSnapshot!.status.name,
                'privacyOptionsStatus':
                    _lastConsentSnapshot!.privacyOptionsStatus.name,
              },
        'preflight': _lastPreflight == null
            ? null
            : AdPreflightDiagnostic(result: _lastPreflight!).toJson(),
      };

  /// Registers `ext.google_mobile_ads.*` VM service extensions in `kDebugMode` only.
  void registerVmServiceExtensions({
    required Future<void> Function() onResetConsent,
    required Future<void> Function() onOpenAdInspector,
  }) {
    if (!kDebugMode || _vmExtensionsRegistered) {
      return;
    }
    _vmExtensionsRegistered = true;

    developer.registerExtension(
      'ext.google_mobile_ads.getSnapshot',
      (String method, Map<String, String> params) async =>
          handleServiceExtension(
        method,
        params,
        onResetConsent: onResetConsent,
        onOpenAdInspector: onOpenAdInspector,
      ),
    );
    developer.registerExtension(
      'ext.google_mobile_ads.resetConsent',
      (String method, Map<String, String> params) async =>
          handleServiceExtension(
        method,
        params,
        onResetConsent: onResetConsent,
        onOpenAdInspector: onOpenAdInspector,
      ),
    );
    developer.registerExtension(
      'ext.google_mobile_ads.openAdInspector',
      (String method, Map<String, String> params) async =>
          handleServiceExtension(
        method,
        params,
        onResetConsent: onResetConsent,
        onOpenAdInspector: onOpenAdInspector,
      ),
    );
    developer.registerExtension(
      'ext.google_mobile_ads.clearEvents',
      (String method, Map<String, String> params) async =>
          handleServiceExtension(
        method,
        params,
        onResetConsent: onResetConsent,
        onOpenAdInspector: onOpenAdInspector,
      ),
    );
  }

  /// Dispatches a `ext.google_mobile_ads.*` VM service request.
  Future<developer.ServiceExtensionResponse> handleServiceExtension(
    String method,
    Map<String, String> params, {
    required Future<void> Function() onResetConsent,
    required Future<void> Function() onOpenAdInspector,
  }) async {
    switch (method) {
      case 'ext.google_mobile_ads.getSnapshot':
        return developer.ServiceExtensionResponse.result(
          jsonEncode(toJsonSnapshot()),
        );
      case 'ext.google_mobile_ads.resetConsent':
        await onResetConsent();
        return developer.ServiceExtensionResponse.result(
          jsonEncode(<String, Object?>{'ok': true}),
        );
      case 'ext.google_mobile_ads.openAdInspector':
        await onOpenAdInspector();
        return developer.ServiceExtensionResponse.result(
          jsonEncode(<String, Object?>{'ok': true}),
        );
      case 'ext.google_mobile_ads.clearEvents':
        clearEvents();
        return developer.ServiceExtensionResponse.result(
          jsonEncode(<String, Object?>{'ok': true}),
        );
      default:
        return developer.ServiceExtensionResponse.error(
          developer.ServiceExtensionResponse.invalidParams,
          'Unknown extension method: $method',
        );
    }
  }

  void reset() {
    _recentEvents.clear();
    _observers.clear();
    _activeAds.clear();
    _preloadBuffers.clear();
    _lastPreflight = null;
    _lastConsentSnapshot = null;
    notifyListeners();
  }
}
