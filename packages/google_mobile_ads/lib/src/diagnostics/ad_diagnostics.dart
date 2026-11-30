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
import 'dart:collection';

import 'package:flutter/foundation.dart';

import '../ad_containers.dart';
import '../ad_listeners.dart';
import '../ump/consent_information.dart';
import 'ad_exceptions.dart';
import 'ad_format.dart';

/// Base sealed event emitted on [AdDiagnostics.events].
sealed class AdDiagnosticEvent {
  /// Creates an [AdDiagnosticEvent].
  AdDiagnosticEvent({DateTime? timestamp})
    : timestamp = timestamp ?? DateTime.now();

  /// Wall-clock timestamp when the event occurred.
  final DateTime timestamp;

  /// Event type discriminator for DevTools and structured logging.
  String get eventType;

  /// Serializes this event into a JSON-encodable map.
  Map<String, Object?> toJson();
}

/// Emitted when an ad request begins.
final class AdLoadStartedEvent extends AdDiagnosticEvent {
  /// Creates an [AdLoadStartedEvent].
  AdLoadStartedEvent({
    required this.adId,
    required this.adUnitId,
    required this.format,
    super.timestamp,
  });

  /// Plugin ad instance ID.
  final int adId;

  /// Ad unit ID requested.
  final String adUnitId;

  /// Ad format requested.
  final AdFormat format;

  @override
  String get eventType => 'load_started';

  @override
  Map<String, Object?> toJson() => <String, Object?>{
    'eventType': eventType,
    'timestamp': timestamp.toIso8601String(),
    'adId': adId,
    'adUnitId': adUnitId,
    'format': format.name,
  };
}

/// Emitted when an ad finishes loading successfully.
final class AdLoadSucceededEvent extends AdDiagnosticEvent {
  /// Creates an [AdLoadSucceededEvent].
  AdLoadSucceededEvent({
    required this.adId,
    required this.adUnitId,
    required this.format,
    required this.latency,
    this.responseInfo,
    this.waterfall,
    super.timestamp,
  });

  /// Plugin ad instance ID.
  final int adId;

  /// Ad unit ID loaded.
  final String adUnitId;

  /// Ad format loaded.
  final AdFormat format;

  /// Measured load latency.
  final Duration latency;

  /// Native [ResponseInfo], if available.
  final ResponseInfo? responseInfo;

  /// Parsed mediation waterfall report, if available.
  final MediationWaterfallReport? waterfall;

  @override
  String get eventType => 'load_succeeded';

  @override
  Map<String, Object?> toJson() => <String, Object?>{
    'eventType': eventType,
    'timestamp': timestamp.toIso8601String(),
    'adId': adId,
    'adUnitId': adUnitId,
    'format': format.name,
    'latencyMs': latency.inMilliseconds,
    'winningAdapter': waterfall?.winningAdapter?.displayName,
    'waterfall': waterfall?.toJson(),
  };
}

/// Emitted when an ad request fails.
final class AdLoadFailedEvent extends AdDiagnosticEvent {
  /// Creates an [AdLoadFailedEvent].
  AdLoadFailedEvent({
    required this.adId,
    required this.error,
    super.timestamp,
  });

  /// Plugin ad instance ID.
  final int adId;

  /// Normalized [AdLoadException].
  final AdLoadException error;

  @override
  String get eventType => 'load_failed';

  @override
  Map<String, Object?> toJson() => <String, Object?>{
    'eventType': eventType,
    'timestamp': timestamp.toIso8601String(),
    'adId': adId,
    'adUnitId': error.adUnitId,
    'format': error.format.name,
    'latencyMs': error.latency.inMilliseconds,
    'reason': error.reason.name,
    'rawPlatformCode': error.rawPlatformCode,
    'rawPlatformDomain': error.rawPlatformDomain,
    'message': error.message,
    'remediationHint': error.remediationHint,
    'waterfall': error.waterfall?.toJson(),
  };
}

/// Emitted when an ad records an impression.
final class AdImpressionEvent extends AdDiagnosticEvent {
  /// Creates an [AdImpressionEvent].
  AdImpressionEvent({
    required this.adId,
    required this.adUnitId,
    required this.format,
    super.timestamp,
  });

  /// Plugin ad instance ID.
  final int adId;

  /// Ad unit ID.
  final String adUnitId;

  /// Ad format.
  final AdFormat format;

  @override
  String get eventType => 'impression';

  @override
  Map<String, Object?> toJson() => <String, Object?>{
    'eventType': eventType,
    'timestamp': timestamp.toIso8601String(),
    'adId': adId,
    'adUnitId': adUnitId,
    'format': format.name,
  };
}

/// Emitted when an ad records a click.
final class AdClickedEvent extends AdDiagnosticEvent {
  /// Creates an [AdClickedEvent].
  AdClickedEvent({
    required this.adId,
    required this.adUnitId,
    required this.format,
    super.timestamp,
  });

  /// Plugin ad instance ID.
  final int adId;

  /// Ad unit ID.
  final String adUnitId;

  /// Ad format.
  final AdFormat format;

  @override
  String get eventType => 'clicked';

  @override
  Map<String, Object?> toJson() => <String, Object?>{
    'eventType': eventType,
    'timestamp': timestamp.toIso8601String(),
    'adId': adId,
    'adUnitId': adUnitId,
    'format': format.name,
  };
}

/// Emitted when an ad records an estimated revenue event with normalized integer micros.
final class AdPaidEvent extends AdDiagnosticEvent {
  /// Creates an [AdPaidEvent].
  AdPaidEvent({
    required this.adId,
    required this.adUnitId,
    required this.format,
    required this.valueMicros,
    required this.precision,
    required this.currencyCode,
    this.responseInfo,
    super.timestamp,
  });

  /// Plugin ad instance ID.
  final int adId;

  /// Ad unit ID.
  final String adUnitId;

  /// Ad format.
  final AdFormat format;

  /// Normalized estimated revenue in micro-units (1,000,000 micros = 1 currency unit).
  final int valueMicros;

  /// Precision reported by the SDK.
  final PrecisionType precision;

  /// ISO 4217 currency code (e.g., `USD`).
  final String currencyCode;

  /// Associated [ResponseInfo], if available.
  final ResponseInfo? responseInfo;

  @override
  String get eventType => 'paid';

  @override
  Map<String, Object?> toJson() => <String, Object?>{
    'eventType': eventType,
    'timestamp': timestamp.toIso8601String(),
    'adId': adId,
    'adUnitId': adUnitId,
    'format': format.name,
    'valueMicros': valueMicros,
    'precision': precision.name,
    'currencyCode': currencyCode,
    'adSource': responseInfo?.loadedAdapterResponseInfo?.adSourceName,
  };
}

/// Emitted for full-screen presentation lifecycle outcomes (showed, dismissed, failed).
final class AdShowOutcomeEvent extends AdDiagnosticEvent {
  /// Creates an [AdShowOutcomeEvent].
  AdShowOutcomeEvent({
    required this.adId,
    required this.adUnitId,
    required this.format,
    required this.outcome,
    this.error,
    super.timestamp,
  });

  /// Plugin ad instance ID.
  final int adId;

  /// Ad unit ID.
  final String adUnitId;

  /// Ad format.
  final AdFormat format;

  /// Outcome label (`showed`, `dismissed`, `failed`, `not_available`).
  final String outcome;

  /// Presentation error, if [outcome] is `failed`.
  final AdPresentationException? error;

  @override
  String get eventType => 'show_outcome';

  @override
  Map<String, Object?> toJson() => <String, Object?>{
    'eventType': eventType,
    'timestamp': timestamp.toIso8601String(),
    'adId': adId,
    'adUnitId': adUnitId,
    'format': format.name,
    'outcome': outcome,
    'error': error?.reason.name,
    'message': error?.message,
  };
}

/// Emitted when an ad is disposed.
final class AdDisposedEvent extends AdDiagnosticEvent {
  /// Creates an [AdDisposedEvent].
  AdDisposedEvent({
    required this.adId,
    required this.adUnitId,
    required this.format,
    super.timestamp,
  });

  /// Plugin ad instance ID.
  final int adId;

  /// Ad unit ID.
  final String adUnitId;

  /// Ad format.
  final AdFormat format;

  @override
  String get eventType => 'disposed';

  @override
  Map<String, Object?> toJson() => <String, Object?>{
    'eventType': eventType,
    'timestamp': timestamp.toIso8601String(),
    'adId': adId,
    'adUnitId': adUnitId,
    'format': format.name,
  };
}

/// Emitted when a native preloader changes buffer state.
final class AdPreloadEvent extends AdDiagnosticEvent {
  /// Creates an [AdPreloadEvent].
  AdPreloadEvent({
    required this.preloadId,
    required this.format,
    required this.action,
    this.availableCount,
    this.bufferSize,
    this.waterfall,
    this.error,
    super.timestamp,
  });

  /// Preloader identifier.
  final String preloadId;

  /// Ad format.
  final AdFormat format;

  /// Action label (`started`, `preloaded`, `exhausted`, `failed`, `polled`, `destroyed`).
  final String action;

  /// Current number of buffered ads, if known.
  final int? availableCount;

  /// Configured buffer capacity, if known.
  final int? bufferSize;

  /// Waterfall report for a preloaded ad, if available.
  final MediationWaterfallReport? waterfall;

  /// Load failure details if preloading failed.
  final AdLoadException? error;

  @override
  String get eventType => 'preload';

  @override
  Map<String, Object?> toJson() => <String, Object?>{
    'eventType': eventType,
    'timestamp': timestamp.toIso8601String(),
    'preloadId': preloadId,
    'format': format.name,
    'action': action,
    'availableCount': availableCount,
    'bufferSize': bufferSize,
    'errorReason': error?.reason.name,
    'waterfall': waterfall?.toJson(),
  };
}

/// Emitted when UMP consent state is refreshed or updated.
final class AdConsentUpdatedEvent extends AdDiagnosticEvent {
  /// Creates an [AdConsentUpdatedEvent].
  AdConsentUpdatedEvent({
    required this.consentStatus,
    required this.canRequestAds,
    required this.privacyOptionsStatus,
    this.error,
    super.timestamp,
  });

  /// Current UMP consent status.
  final ConsentStatus consentStatus;

  /// Whether ad requests are currently permitted.
  final bool canRequestAds;

  /// Whether a privacy options entry point is required.
  final PrivacyOptionsRequirementStatus privacyOptionsStatus;

  /// Consent error if the update or form failed.
  final AdConsentException? error;

  @override
  String get eventType => 'consent_updated';

  @override
  Map<String, Object?> toJson() => <String, Object?>{
    'eventType': eventType,
    'timestamp': timestamp.toIso8601String(),
    'consentStatus': consentStatus.name,
    'canRequestAds': canRequestAds,
    'privacyOptionsStatus': privacyOptionsStatus.name,
    'errorReason': error?.reason.name,
    'errorMessage': error?.message,
  };
}

/// Pluggable production observability observer for monetization health & revenue.
class AdTelemetryObserver {
  /// Creates an [AdTelemetryObserver].
  const AdTelemetryObserver({
    this.onLoadStarted,
    this.onLoadSucceeded,
    this.onLoadFailed,
    this.onPaid,
    this.onImpression,
    this.onClick,
    this.onShowOutcome,
    this.onWaterfallCompleted,
    this.onConsentChanged,
    this.onEvent,
  });

  /// Called when an ad load starts.
  final void Function(AdLoadStartedEvent event)? onLoadStarted;

  /// Called when an ad load succeeds.
  final void Function(AdLoadSucceededEvent event)? onLoadSucceeded;

  /// Called when an ad load fails.
  final void Function(AdLoadException error)? onLoadFailed;

  /// Called when an ad records paid revenue.
  final void Function(AdPaidEvent event)? onPaid;

  /// Called when an ad records an impression.
  final void Function(AdImpressionEvent event)? onImpression;

  /// Called when an ad is clicked.
  final void Function(AdClickedEvent event)? onClick;

  /// Called on full-screen ad show outcomes.
  final void Function(AdShowOutcomeEvent event)? onShowOutcome;

  /// Called whenever a [MediationWaterfallReport] is produced.
  final void Function(MediationWaterfallReport report)? onWaterfallCompleted;

  /// Called when UMP consent state updates.
  final void Function(AdConsentUpdatedEvent event)? onConsentChanged;

  /// Catch-all callback for every [AdDiagnosticEvent].
  final void Function(AdDiagnosticEvent event)? onEvent;
}

/// Snapshot metadata for one tracked preloader buffer.
class PreloaderBufferSnapshot {
  /// Creates a [PreloaderBufferSnapshot].
  const PreloaderBufferSnapshot({
    required this.preloadId,
    required this.adUnitId,
    required this.format,
    required this.bufferSize,
    required this.availableCount,
    this.lastErrorReason,
    this.winningAdapter,
  });

  /// Preloader ID.
  final String preloadId;

  /// Ad unit ID.
  final String adUnitId;

  /// Ad format.
  final AdFormat format;

  /// Configured buffer capacity.
  final int bufferSize;

  /// Last observed ready count.
  final int availableCount;

  /// Last preload error reason, if any.
  final String? lastErrorReason;

  /// Winning adapter of the next buffered ad, if peeked/known.
  final String? winningAdapter;

  /// Serializes this snapshot to JSON.
  Map<String, Object?> toJson() => <String, Object?>{
    'preloadId': preloadId,
    'adUnitId': adUnitId,
    'format': format.name,
    'bufferSize': bufferSize,
    'availableCount': availableCount,
    'lastErrorReason': lastErrorReason,
    'winningAdapter': winningAdapter,
  };
}

/// Central observability hub exposed via `MobileAds.instance.diagnostics`.
class AdDiagnostics {
  AdDiagnostics._();

  /// Shared singleton instance.
  static final AdDiagnostics instance = AdDiagnostics._();

  static const int _maxHistoryLength = 200;

  final StreamController<AdDiagnosticEvent> _controller =
      StreamController<AdDiagnosticEvent>.broadcast();
  final ListQueue<AdDiagnosticEvent> _history = ListQueue<AdDiagnosticEvent>();
  final List<AdTelemetryObserver> _observers = <AdTelemetryObserver>[];
  final Map<String, PreloaderBufferSnapshot> _preloadBuffers =
      <String, PreloaderBufferSnapshot>{};
  AdConsentUpdatedEvent? _lastConsentEvent;
  Map<String, Object?>? _lastPreflightJson;

  /// Live broadcast stream of all diagnostic events.
  Stream<AdDiagnosticEvent> get events => _controller.stream;

  /// Ring-buffered recent diagnostic events (up to 200 entries).
  List<AdDiagnosticEvent> get history =>
      List<AdDiagnosticEvent>.unmodifiable(_history);

  /// Active preloader buffer snapshots keyed by `format:preloadId`.
  Map<String, PreloaderBufferSnapshot> get preloadBuffers =>
      Map<String, PreloaderBufferSnapshot>.unmodifiable(_preloadBuffers);

  /// Most recent consent status event, if observed.
  AdConsentUpdatedEvent? get lastConsentEvent => _lastConsentEvent;

  /// Registers a telemetry observer.
  void addObserver(AdTelemetryObserver observer) {
    if (!_observers.contains(observer)) {
      _observers.add(observer);
    }
  }

  /// Unregisters a previously added telemetry observer.
  void removeObserver(AdTelemetryObserver observer) {
    _observers.remove(observer);
  }

  /// Clears ring-buffer history and cached snapshots (primarily for testing).
  @visibleForTesting
  void reset() {
    _history.clear();
    _observers.clear();
    _preloadBuffers.clear();
    _lastConsentEvent = null;
    _lastPreflightJson = null;
  }

  /// Records a preflight report JSON snapshot for DevTools inspection.
  void recordPreflightReport(Map<String, Object?> reportJson) {
    _lastPreflightJson = Map<String, Object?>.unmodifiable(reportJson);
  }

  /// Updates tracked preloader buffer state for DevTools.
  void updatePreloadBuffer(PreloaderBufferSnapshot snapshot) {
    _preloadBuffers['${snapshot.format.name}:${snapshot.preloadId}'] = snapshot;
  }

  /// Removes a tracked preloader buffer entry.
  void removePreloadBuffer(AdFormat format, String preloadId) {
    _preloadBuffers.remove('${format.name}:$preloadId');
  }

  /// Removes all tracked preloader buffers for [format].
  void clearPreloadBuffersForFormat(AdFormat format) {
    final String prefix = '${format.name}:';
    _preloadBuffers.removeWhere((String key, _) => key.startsWith(prefix));
  }

  /// Records and dispatches [event] to stream listeners and registered observers.
  void record(AdDiagnosticEvent event) {
    if (_history.length >= _maxHistoryLength) {
      _history.removeFirst();
    }
    _history.addLast(event);

    if (event is AdConsentUpdatedEvent) {
      _lastConsentEvent = event;
    }

    if (!_controller.isClosed) {
      _controller.add(event);
    }

    for (final AdTelemetryObserver observer in List<AdTelemetryObserver>.of(
      _observers,
    )) {
      observer.onEvent?.call(event);
      switch (event) {
        case AdLoadStartedEvent():
          observer.onLoadStarted?.call(event);
        case AdLoadSucceededEvent():
          observer.onLoadSucceeded?.call(event);
          if (event.waterfall != null) {
            observer.onWaterfallCompleted?.call(event.waterfall!);
          }
        case AdLoadFailedEvent():
          observer.onLoadFailed?.call(event.error);
          if (event.error.waterfall != null) {
            observer.onWaterfallCompleted?.call(event.error.waterfall!);
          }
        case AdPaidEvent():
          observer.onPaid?.call(event);
        case AdImpressionEvent():
          observer.onImpression?.call(event);
        case AdClickedEvent():
          observer.onClick?.call(event);
        case AdShowOutcomeEvent():
          observer.onShowOutcome?.call(event);
        case AdConsentUpdatedEvent():
          observer.onConsentChanged?.call(event);
        case AdDisposedEvent():
        case AdPreloadEvent():
          break;
      }
    }
  }

  /// Builds a JSON-encodable snapshot for the Flutter DevTools Extension.
  Map<String, Object?> buildSnapshot({
    required List<Map<String, Object?>> activeAds,
  }) {
    return <String, Object?>{
      'generatedAt': DateTime.now().toIso8601String(),
      'activeAds': activeAds,
      'preloadBuffers': _preloadBuffers.values
          .map((PreloaderBufferSnapshot b) => b.toJson())
          .toList(),
      'events': _history.map((AdDiagnosticEvent e) => e.toJson()).toList(),
      'consent': _lastConsentEvent?.toJson(),
      'preflight': _lastPreflightJson,
    };
  }
}
