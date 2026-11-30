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

/// Raw platform error attached to a mediation adapter waterfall attempt.
@immutable
final class AdapterError {
  const AdapterError({
    required this.code,
    required this.domain,
    required this.message,
  });

  final int code;
  final String domain;
  final String message;

  @override
  String toString() => '$domain($code): $message';
}

/// Per-network mediation attempt normalized to millisecond latency.
@immutable
final class AdapterResponseInfo {
  const AdapterResponseInfo({
    required this.adapterClassName,
    required this.latencyMillis,
    this.adSourceName = '',
    this.adSourceId = '',
    this.adSourceInstanceName = '',
    this.adSourceInstanceId = '',
    this.credentials = const <String, String>{},
    this.error,
  });

  final String adapterClassName;
  final int latencyMillis;
  final String adSourceName;
  final String adSourceId;
  final String adSourceInstanceName;
  final String adSourceInstanceId;
  final Map<String, String> credentials;
  final AdapterError? error;

  String get displayName =>
      adSourceName.isNotEmpty ? adSourceName : adapterClassName;

  Duration get latency => Duration(milliseconds: latencyMillis);

  bool get succeeded => error == null;
}

/// Structured response metadata returned for loaded or failed ad requests.
@immutable
final class ResponseInfo {
  const ResponseInfo({
    this.responseId,
    this.mediationAdapterClassName,
    this.adapterResponses = const <AdapterResponseInfo>[],
    this.loadedAdapterResponseInfo,
    this.responseExtras = const <String, String>{},
  });

  final String? responseId;
  final String? mediationAdapterClassName;
  final List<AdapterResponseInfo> adapterResponses;
  final AdapterResponseInfo? loadedAdapterResponseInfo;
  final Map<String, String> responseExtras;

  MediationWaterfallReport toWaterfallReport() =>
      MediationWaterfallReport.fromResponseInfo(this);
}

/// Actionable analytics view over a mediation waterfall attempt.
@immutable
final class MediationWaterfallReport {
  const MediationWaterfallReport({
    required this.responseId,
    required this.attempts,
    required this.winningAdapter,
    required this.failedAdapters,
    required this.slowestAdapter,
    required this.totalMediationLatency,
  });

  factory MediationWaterfallReport.fromResponseInfo(ResponseInfo info) {
    final List<AdapterResponseInfo> attempts = info.adapterResponses;
    final List<AdapterResponseInfo> failed = attempts
        .where((AdapterResponseInfo a) => a.error != null)
        .toList(growable: false);

    AdapterResponseInfo? slowest;
    int totalMs = 0;
    for (final AdapterResponseInfo attempt in attempts) {
      totalMs += attempt.latencyMillis;
      if (slowest == null || attempt.latencyMillis > slowest.latencyMillis) {
        slowest = attempt;
      }
    }

    return MediationWaterfallReport(
      responseId: info.responseId,
      attempts: attempts,
      winningAdapter: info.loadedAdapterResponseInfo,
      failedAdapters: failed,
      slowestAdapter: slowest,
      totalMediationLatency: Duration(milliseconds: totalMs),
    );
  }

  final String? responseId;
  final List<AdapterResponseInfo> attempts;
  final AdapterResponseInfo? winningAdapter;
  final List<AdapterResponseInfo> failedAdapters;
  final AdapterResponseInfo? slowestAdapter;
  final Duration totalMediationLatency;

  String toDiagnosticSummary() {
    if (attempts.isEmpty) {
      return 'No adapter responses recorded.';
    }
    final String breakdown = attempts.map((AdapterResponseInfo a) {
      final String status = a.error == null ? 'filled' : 'error=${a.error!.code}';
      return '${a.displayName} (${a.latencyMillis}ms: $status)';
    }).join(', ');
    return '${attempts.length} adapter(s) tried -> $breakdown';
  }
}
