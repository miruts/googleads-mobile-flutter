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

import 'package:flutter/material.dart';

/// Pure presentation widget for the 4-tab Google Mobile Ads DevTools Inspector.
class GoogleMobileAdsInspectorView extends StatelessWidget {
  const GoogleMobileAdsInspectorView({
    super.key,
    required this.snapshot,
    required this.loading,
    required this.autoRefresh,
    required this.onToggleAutoRefresh,
    required this.onRefresh,
    required this.onCopySnapshot,
    required this.onResetConsent,
    required this.onOpenAdInspector,
    this.statusMessage,
  });

  final Map<String, dynamic> snapshot;
  final String? statusMessage;
  final bool loading;
  final bool autoRefresh;
  final ValueChanged<bool> onToggleAutoRefresh;
  final VoidCallback onRefresh;
  final VoidCallback onCopySnapshot;
  final VoidCallback onResetConsent;
  final VoidCallback onOpenAdInspector;

  List<Map<String, dynamic>> _listOfMaps(String key) {
    final Object? raw = snapshot[key];
    if (raw is! List) {
      return const <Map<String, dynamic>>[];
    }
    return raw
        .whereType<Map<dynamic, dynamic>>()
        .map((Map<dynamic, dynamic> m) => Map<String, dynamic>.from(m))
        .toList();
  }

  Map<String, dynamic>? _mapOrNull(String key) {
    final Object? raw = snapshot[key];
    if (raw is Map<dynamic, dynamic>) {
      return Map<String, dynamic>.from(raw);
    }
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final List<Map<String, dynamic>> activeAds = _listOfMaps('activeAds');
    final List<Map<String, dynamic>> preloadBuffers = _listOfMaps(
      'preloadBuffers',
    );
    final List<Map<String, dynamic>> events = _listOfMaps(
      'events',
    ).reversed.toList();
    final Map<String, dynamic>? consent = _mapOrNull('consent');
    final Map<String, dynamic>? preflight = _mapOrNull('preflight');
    final int leakCount = activeAds
        .where((Map<String, dynamic> a) => a['suspectedLeak'] == true)
        .length;

    return DefaultTabController(
      length: 4,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Google Mobile Ads Inspector'),
          actions: <Widget>[
            Row(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                const Text('Auto-refresh'),
                Switch(value: autoRefresh, onChanged: onToggleAutoRefresh),
              ],
            ),
            IconButton(
              tooltip: 'Copy Snapshot JSON',
              onPressed: onCopySnapshot,
              icon: const Icon(Icons.copy_all_outlined),
            ),
            IconButton(
              tooltip: 'Refresh Now',
              onPressed: loading ? null : onRefresh,
              icon: const Icon(Icons.refresh),
            ),
          ],
          bottom: TabBar(
            isScrollable: true,
            tabs: <Tab>[
              Tab(
                text: leakCount > 0
                    ? 'Active Ads (${activeAds.length} • $leakCount leaks)'
                    : 'Active Ads (${activeAds.length})',
              ),
              Tab(text: 'Preloader Buffers (${preloadBuffers.length})'),
              Tab(text: 'Waterfall Timeline (${events.length})'),
              const Tab(text: 'Consent & Controls'),
            ],
          ),
        ),
        body: Column(
          children: <Widget>[
            if (statusMessage != null)
              MaterialBanner(
                content: Text(statusMessage!),
                actions: <Widget>[
                  TextButton(onPressed: onRefresh, child: const Text('Retry')),
                ],
              ),
            Expanded(
              child: TabBarView(
                children: <Widget>[
                  _ActiveAdsTab(activeAds: activeAds),
                  _PreloaderBuffersTab(buffers: preloadBuffers),
                  _WaterfallTimelineTab(events: events),
                  _ConsentAndControlsTab(
                    consent: consent,
                    preflight: preflight,
                    onResetConsent: onResetConsent,
                    onOpenAdInspector: onOpenAdInspector,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _ActiveAdsTab extends StatelessWidget {
  const _ActiveAdsTab({required this.activeAds});

  final List<Map<String, dynamic>> activeAds;

  @override
  Widget build(BuildContext context) {
    if (activeAds.isEmpty) {
      return const Center(
        child: Text('No live ad instances currently retained in memory.'),
      );
    }
    final int mountedCount = activeAds
        .where((Map<String, dynamic> a) => a['mounted'] == true)
        .length;
    final int leaks = activeAds
        .where((Map<String, dynamic> a) => a['suspectedLeak'] == true)
        .length;

    return ListView(
      padding: const EdgeInsets.all(16),
      children: <Widget>[
        Wrap(
          spacing: 12,
          runSpacing: 12,
          children: <Widget>[
            _MetricCard(label: 'Live Ads', value: '${activeAds.length}'),
            _MetricCard(label: 'Mounted Views', value: '$mountedCount'),
            _MetricCard(
              label: 'Suspected Leaks',
              value: '$leaks',
              highlightError: leaks > 0,
            ),
          ],
        ),
        const SizedBox(height: 16),
        SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          child: DataTable(
            columns: const <DataColumn>[
              DataColumn(label: Text('ID')),
              DataColumn(label: Text('Format')),
              DataColumn(label: Text('Ad Unit')),
              DataColumn(label: Text('Mounted')),
              DataColumn(label: Text('Age (s)')),
              DataColumn(label: Text('Leak Watch')),
            ],
            rows: activeAds.map((Map<String, dynamic> ad) {
              final bool isLeak = ad['suspectedLeak'] == true;
              return DataRow(
                color: isLeak
                    ? WidgetStatePropertyAll<Color>(
                        Theme.of(context).colorScheme.errorContainer,
                      )
                    : null,
                cells: <DataCell>[
                  DataCell(Text('${ad['adId'] ?? '-'}')),
                  DataCell(Text('${ad['format'] ?? '-'}')),
                  DataCell(Text('${ad['adUnitId'] ?? '-'}')),
                  DataCell(Text(ad['mounted'] == true ? 'Yes' : 'No')),
                  DataCell(Text('${ad['ageSeconds'] ?? 0}s')),
                  DataCell(
                    Text(
                      isLeak ? 'SUSPECTED LEAK (call dispose)' : 'OK',
                      style: TextStyle(
                        fontWeight: isLeak ? FontWeight.bold : FontWeight.normal,
                        color: isLeak
                            ? Theme.of(context).colorScheme.error
                            : null,
                      ),
                    ),
                  ),
                ],
              );
            }).toList(),
          ),
        ),
      ],
    );
  }
}

class _PreloaderBuffersTab extends StatelessWidget {
  const _PreloaderBuffersTab({required this.buffers});

  final List<Map<String, dynamic>> buffers;

  @override
  Widget build(BuildContext context) {
    if (buffers.isEmpty) {
      return const Center(
        child: Text(
          'No active preloader placements. Start an AdPlacement or Preloader to inspect buffer fill.',
        ),
      );
    }
    return ListView.separated(
      padding: const EdgeInsets.all(16),
      itemCount: buffers.length,
      separatorBuilder: (_, __) => const SizedBox(height: 12),
      itemBuilder: (BuildContext context, int index) {
        final Map<String, dynamic> buf = buffers[index];
        final int available = (buf['availableCount'] as num?)?.toInt() ?? 0;
        final int capacity = (buf['bufferSize'] as num?)?.toInt() ?? 1;
        final double progress = capacity > 0
            ? (available / capacity).clamp(0.0, 1.0)
            : 0.0;
        final String? winner = buf['winningAdapter'] as String?;
        final String? lastError = buf['lastErrorReason'] as String?;

        return Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Row(
                  children: <Widget>[
                    Chip(label: Text('${buf['format'] ?? 'unknown'}')),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        '${buf['preloadId'] ?? ''}',
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                    ),
                    Text(
                      '$available / $capacity ready',
                      style: Theme.of(context).textTheme.labelLarge,
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                LinearProgressIndicator(value: progress),
                const SizedBox(height: 8),
                Text('Ad Unit: ${buf['adUnitId'] ?? '-'}'),
                if (winner != null) Text('Next Winning Adapter: $winner'),
                if (lastError != null)
                  Text(
                    'Last Preload Error: $lastError',
                    style: TextStyle(color: Theme.of(context).colorScheme.error),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _WaterfallTimelineTab extends StatelessWidget {
  const _WaterfallTimelineTab({required this.events});

  final List<Map<String, dynamic>> events;

  @override
  Widget build(BuildContext context) {
    if (events.isEmpty) {
      return const Center(
        child: Text('No diagnostic events recorded yet.'),
      );
    }
    return ListView.separated(
      padding: const EdgeInsets.all(16),
      itemCount: events.length,
      separatorBuilder: (_, __) => const SizedBox(height: 8),
      itemBuilder: (BuildContext context, int index) {
        final Map<String, dynamic> event = events[index];
        final String type = '${event['eventType'] ?? 'event'}';
        final String format = '${event['format'] ?? ''}';
        final String unit = '${event['adUnitId'] ?? event['preloadId'] ?? ''}';
        final int? latencyMs = (event['latencyMs'] as num?)?.toInt();
        final String? reason = event['reason'] as String?;
        final String? hint = event['remediationHint'] as String?;
        final Map<String, dynamic>? waterfall = event['waterfall'] is Map
            ? Map<String, dynamic>.from(event['waterfall'] as Map)
            : null;
        final bool isFailure = type.contains('failed') || reason != null;

        return Card(
          child: ExpansionTile(
            leading: Icon(
              isFailure ? Icons.error_outline : Icons.check_circle_outline,
              color: isFailure
                  ? Theme.of(context).colorScheme.error
                  : Theme.of(context).colorScheme.primary,
            ),
            title: Text(
              '$type${format.isNotEmpty ? ' • $format' : ''}${latencyMs != null ? ' • ${latencyMs}ms' : ''}',
            ),
            subtitle: Text(
              [
                if (unit.isNotEmpty) unit,
                if (reason != null) 'reason=$reason',
                if (event['winningAdapter'] != null)
                  'winner=${event['winningAdapter']}',
                if (event['valueMicros'] != null)
                  '${event['valueMicros']} micros ${event['currencyCode'] ?? ''}',
              ].join(' • '),
            ),
            children: <Widget>[
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text('Timestamp: ${event['timestamp'] ?? '-'}'),
                    if (event['message'] != null)
                      Text('Message: ${event['message']}'),
                    if (hint != null) ...<Widget>[
                      const SizedBox(height: 4),
                      Text(
                        'Next Action: $hint',
                        style: const TextStyle(fontWeight: FontWeight.w600),
                      ),
                    ],
                    if (waterfall != null) ...<Widget>[
                      const SizedBox(height: 8),
                      const Text(
                        'Mediation Waterfall:',
                        style: TextStyle(fontWeight: FontWeight.bold),
                      ),
                      ...((waterfall['attempts'] as List?) ?? const <Object?>[])
                          .whereType<Map<dynamic, dynamic>>()
                          .map((Map<dynamic, dynamic> a) {
                            final bool won = a['didWin'] == true;
                            return Text(
                              '  • ${a['displayName'] ?? a['adapterClassName']}: '
                              '${a['latencyMs'] ?? 0}ms [${won ? 'FILLED' : (a['normalizedReason'] ?? 'FAILED')}]',
                            );
                          }),
                    ],
                  ],
                ),
              ),
            ],
          ),
        );
      },
    );
  }
}

class _ConsentAndControlsTab extends StatelessWidget {
  const _ConsentAndControlsTab({
    required this.consent,
    required this.preflight,
    required this.onResetConsent,
    required this.onOpenAdInspector,
  });

  final Map<String, dynamic>? consent;
  final Map<String, dynamic>? preflight;
  final VoidCallback onResetConsent;
  final VoidCallback onOpenAdInspector;

  @override
  Widget build(BuildContext context) {
    final List<Map<String, dynamic>> findings =
        ((preflight?['findings'] as List?) ?? const <Object?>[])
            .whereType<Map<dynamic, dynamic>>()
            .map((Map<dynamic, dynamic> m) => Map<String, dynamic>.from(m))
            .toList();

    return ListView(
      padding: const EdgeInsets.all(16),
      children: <Widget>[
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  'Quick Actions',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 12,
                  runSpacing: 12,
                  children: <Widget>[
                    FilledButton.icon(
                      onPressed: onOpenAdInspector,
                      icon: const Icon(Icons.bug_report_outlined),
                      label: const Text('Open Ad Inspector on Device'),
                    ),
                    OutlinedButton.icon(
                      onPressed: onResetConsent,
                      icon: const Icon(Icons.restart_alt),
                      label: const Text('Reset UMP Consent State'),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  'UMP Consent Status',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                const SizedBox(height: 8),
                if (consent == null)
                  const Text('No UMP consent update recorded yet.')
                else ...<Widget>[
                  Text('Status: ${consent!['consentStatus']}'),
                  Text('Can Request Ads: ${consent!['canRequestAds']}'),
                  Text('Privacy Options: ${consent!['privacyOptionsStatus']}'),
                  if (consent!['errorReason'] != null)
                    Text(
                      'Error: ${consent!['errorReason']} (${consent!['errorMessage']})',
                      style: TextStyle(
                        color: Theme.of(context).colorScheme.error,
                      ),
                    ),
                ],
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  'Startup Preflight Diagnostics',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                const SizedBox(height: 8),
                if (preflight == null)
                  const Text('Preflight report not yet run.')
                else ...<Widget>[
                  Text(
                    'Platform: ${preflight!['platform']} • Stack: ${preflight!['sdkStack']} • SDK: ${preflight!['sdkVersion']}',
                  ),
                  Text('App ID Configured: ${preflight!['hasApplicationId']}'),
                  const SizedBox(height: 8),
                  if (findings.isEmpty)
                    const Text('All startup preflight checks passed.')
                  else
                    ...findings.map(
                      (Map<String, dynamic> f) => ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: Icon(
                          f['severity'] == 'error'
                              ? Icons.error
                              : Icons.warning_amber,
                          color: f['severity'] == 'error'
                              ? Theme.of(context).colorScheme.error
                              : Colors.orange,
                        ),
                        title: Text('${f['code']}: ${f['message']}'),
                        subtitle: Text('Fix: ${f['remediationHint']}'),
                      ),
                    ),
                ],
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _MetricCard extends StatelessWidget {
  const _MetricCard({
    required this.label,
    required this.value,
    this.highlightError = false,
  });

  final String label;
  final String value;
  final bool highlightError;

  @override
  Widget build(BuildContext context) {
    return Card(
      color: highlightError
          ? Theme.of(context).colorScheme.errorContainer
          : null,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text(label, style: Theme.of(context).textTheme.labelMedium),
            const SizedBox(height: 4),
            Text(value, style: Theme.of(context).textTheme.headlineSmall),
          ],
        ),
      ),
    );
  }
}
