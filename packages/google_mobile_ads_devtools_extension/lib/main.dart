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

import 'package:devtools_extensions/devtools_extensions.dart';
import 'package:flutter/material.dart';

void main() {
  runApp(const GoogleMobileAdsDevToolsApp());
}

class GoogleMobileAdsDevToolsApp extends StatelessWidget {
  const GoogleMobileAdsDevToolsApp({super.key});

  @override
  Widget build(BuildContext context) {
    return const DevToolsExtension(
      child: _GmaInspectorScreen(),
    );
  }
}

class _GmaInspectorScreen extends StatefulWidget {
  const _GmaInspectorScreen();

  @override
  State<_GmaInspectorScreen> createState() => _GmaInspectorScreenState();
}

class _GmaInspectorScreenState extends State<_GmaInspectorScreen> {
  Map<String, Object?>? _snapshot;
  String? _statusMessage;
  bool _loading = false;
  Timer? _pollTimer;

  @override
  void initState() {
    super.initState();
    unawaited(_refresh());
    _pollTimer = Timer.periodic(
      const Duration(seconds: 3),
      (_) => unawaited(_refresh()),
    );
  }

  @override
  void dispose() {
    _pollTimer?.cancel();
    super.dispose();
  }

  Future<void> _refresh() async {
    if (_loading) return;
    setState(() => _loading = true);
    try {
      final response = await serviceManager.callServiceExtensionOnMainIsolate(
        'ext.google_mobile_ads.getSnapshot',
      );
      final Map<String, Object?>? json = response.json;
      final Object? raw = json?['result'] ?? json;
      Map<String, Object?> parsed;
      if (raw is String) {
        parsed = jsonDecode(raw) as Map<String, Object?>;
      } else if (raw is Map<String, Object?>) {
        parsed = raw;
      } else {
        parsed = <String, Object?>{};
      }
      if (mounted) {
        setState(() {
          _snapshot = parsed;
          _statusMessage = null;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _statusMessage = 'Waiting for GoogleAds.instance.start(): $e';
        });
      }
    } finally {
      if (mounted) {
        setState(() => _loading = false);
      }
    }
  }

  Future<void> _invokeAction(String method, String label) async {
    try {
      await serviceManager.callServiceExtensionOnMainIsolate(method);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('$label succeeded')),
        );
      }
      await _refresh();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('$label failed: $e')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final List<Object?> activeAds =
        (_snapshot?['activeAds'] as List<Object?>?) ?? const <Object?>[];
    final List<Object?> buffers =
        (_snapshot?['preloadBuffers'] as List<Object?>?) ?? const <Object?>[];
    final List<Object?> events =
        (_snapshot?['recentEvents'] as List<Object?>?) ?? const <Object?>[];
    final Map<String, Object?>? consent =
        _snapshot?['consent'] as Map<String, Object?>?;
    final Map<String, Object?>? preflight =
        _snapshot?['preflight'] as Map<String, Object?>?;

    return DefaultTabController(
      length: 4,
      child: Scaffold(
        appBar: AppBar(
          title: const Text('Google Mobile Ads Inspector (v10)'),
          actions: <Widget>[
            IconButton(
              tooltip: 'Refresh snapshot',
              onPressed: _refresh,
              icon: const Icon(Icons.refresh),
            ),
            IconButton(
              tooltip: 'Launch Ad Inspector on device',
              onPressed: () => _invokeAction(
                'ext.google_mobile_ads.openAdInspector',
                'Open Ad Inspector',
              ),
              icon: const Icon(Icons.bug_report_outlined),
            ),
            IconButton(
              tooltip: 'Reset UMP consent state',
              onPressed: () => _invokeAction(
                'ext.google_mobile_ads.resetConsent',
                'Reset UMP Consent',
              ),
              icon: const Icon(Icons.privacy_tip_outlined),
            ),
          ],
          bottom: TabBar(
            tabs: <Widget>[
              Tab(text: 'Active Ads (${activeAds.length})'),
              Tab(text: 'Preload Buffers (${buffers.length})'),
              Tab(text: 'Waterfall & Events (${events.length})'),
              const Tab(text: 'Consent & Preflight'),
            ],
          ),
        ),
        body: _statusMessage != null && _snapshot == null
            ? Center(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: Text(_statusMessage!, textAlign: TextAlign.center),
                ),
              )
            : TabBarView(
                children: <Widget>[
                  _ActiveAdsTab(activeAds: activeAds),
                  _PreloadBuffersTab(buffers: buffers),
                  _EventsTab(
                    events: events,
                    onClear: () => _invokeAction(
                      'ext.google_mobile_ads.clearEvents',
                      'Clear events',
                    ),
                  ),
                  _ConsentPreflightTab(
                    consent: consent,
                    preflight: preflight,
                    onResetConsent: () => _invokeAction(
                      'ext.google_mobile_ads.resetConsent',
                      'Reset UMP Consent',
                    ),
                    onOpenInspector: () => _invokeAction(
                      'ext.google_mobile_ads.openAdInspector',
                      'Open Ad Inspector',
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

  final List<Object?> activeAds;

  @override
  Widget build(BuildContext context) {
    if (activeAds.isEmpty) {
      return const Center(child: Text('No active ad instances tracked.'));
    }
    return ListView.separated(
      padding: const EdgeInsets.all(12),
      itemCount: activeAds.length,
      separatorBuilder: (_, _) => const Divider(height: 1),
      itemBuilder: (BuildContext context, int index) {
        final Map<String, Object?> ad =
            (activeAds[index] as Map<Object?, Object?>).cast<String, Object?>();
        final bool mounted = ad['isMounted'] == true;
        final int ageSeconds = (ad['ageSeconds'] as num?)?.toInt() ?? 0;
        final bool leakRisk = !mounted && ageSeconds > 60;
        return ListTile(
          leading: Icon(
            leakRisk ? Icons.warning_amber_rounded : Icons.ads_click,
            color: leakRisk ? Colors.red : (mounted ? Colors.green : Colors.grey),
          ),
          title: Text('${ad['format']} • ${ad['adUnitId']}'),
          subtitle: Text(
            'Instance: ${ad['instanceId']} • Adapter: ${ad['winningAdapter'] ?? 'unknown'} • Age: ${ageSeconds}s',
          ),
          trailing: Chip(
            label: Text(
              leakRisk ? 'LEAK RISK' : (mounted ? 'Mounted' : 'Unmounted'),
            ),
          ),
        );
      },
    );
  }
}

class _PreloadBuffersTab extends StatelessWidget {
  const _PreloadBuffersTab({required this.buffers});

  final List<Object?> buffers;

  @override
  Widget build(BuildContext context) {
    if (buffers.isEmpty) {
      return const Center(child: Text('No active preloaders configured.'));
    }
    return ListView.builder(
      padding: const EdgeInsets.all(12),
      itemCount: buffers.length,
      itemBuilder: (BuildContext context, int index) {
        final Map<String, Object?> b =
            (buffers[index] as Map<Object?, Object?>).cast<String, Object?>();
        final int avail = (b['availableCount'] as num?)?.toInt() ?? 0;
        final int cap = (b['bufferSize'] as num?)?.toInt() ?? 1;
        return Card(
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Row(
                  children: <Widget>[
                    Text(
                      '${b['format']} (${b['preloadId']})',
                      style: Theme.of(context).textTheme.titleSmall,
                    ),
                    const Spacer(),
                    Chip(label: Text('$avail / $cap ready (${b['status']})')),
                  ],
                ),
                const SizedBox(height: 6),
                LinearProgressIndicator(value: cap > 0 ? avail / cap : 0),
                const SizedBox(height: 6),
                Text('Ad Unit: ${b['adUnitId']}'),
                if (b['nextResponseId'] != null)
                  Text('Peek Response ID: ${b['nextResponseId']}'),
                if (b['lastErrorReason'] != null)
                  Text(
                    'Last Error: ${b['lastErrorReason']}',
                    style: const TextStyle(color: Colors.redAccent),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }
}

class _EventsTab extends StatelessWidget {
  const _EventsTab({
    required this.events,
    required this.onClear,
  });

  final List<Object?> events;
  final VoidCallback onClear;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: <Widget>[
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
          child: Row(
            children: <Widget>[
              Text('Recent events (${events.length})'),
              const Spacer(),
              TextButton.icon(
                onPressed: onClear,
                icon: const Icon(Icons.delete_outline, size: 18),
                label: const Text('Clear'),
              ),
            ],
          ),
        ),
        const Divider(height: 1),
        Expanded(
          child: events.isEmpty
              ? const Center(child: Text('No ad events recorded yet.'))
              : ListView.separated(
                  itemCount: events.length,
                  separatorBuilder: (_, _) => const Divider(height: 1),
                  itemBuilder: (BuildContext context, int index) {
                    final Map<String, Object?> e = (events[events.length - 1 - index]
                            as Map<Object?, Object?>)
                        .cast<String, Object?>();
                    final String kind = (e['kind'] as String?) ?? 'event';
                    final bool isError =
                        kind == 'loadFailed' || kind == 'presentationFailed';
                    return ListTile(
                      dense: true,
                      leading: Icon(
                        isError
                            ? Icons.error_outline
                            : (kind == 'paid'
                                ? Icons.attach_money
                                : Icons.check_circle_outline),
                        color: isError
                            ? Colors.red
                            : (kind == 'paid' ? Colors.amber : Colors.green),
                      ),
                      title: Text(
                        '$kind • ${e['format'] ?? ''} ${e['reason'] ?? e['winningAdapter'] ?? ''}',
                      ),
                      subtitle: Text(
                        (e['waterfall'] ?? e['remediationHint'] ?? e['adUnitId'] ?? '')
                            .toString(),
                      ),
                      trailing: e['latencyMs'] != null
                          ? Text('${e['latencyMs']} ms')
                          : null,
                    );
                  },
                ),
        ),
      ],
    );
  }
}

class _ConsentPreflightTab extends StatelessWidget {
  const _ConsentPreflightTab({
    required this.consent,
    required this.preflight,
    required this.onResetConsent,
    required this.onOpenInspector,
  });

  final Map<String, Object?>? consent;
  final Map<String, Object?>? preflight;
  final VoidCallback onResetConsent;
  final VoidCallback onOpenInspector;

  @override
  Widget build(BuildContext context) {
    final List<Object?> issues =
        (preflight?['issues'] as List<Object?>?) ?? const <Object?>[];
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
                  'UMP Consent State',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                const SizedBox(height: 8),
                Text('Can Request Ads: ${consent?['canRequestAds'] ?? 'unknown'}'),
                Text('Consent Status: ${consent?['status'] ?? 'unknown'}'),
                Text(
                  'Privacy Options: ${consent?['privacyOptionsStatus'] ?? 'unknown'}',
                ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 8,
                  children: <Widget>[
                    FilledButton.tonalIcon(
                      onPressed: onResetConsent,
                      icon: const Icon(Icons.restart_alt),
                      label: const Text('Reset UMP Consent'),
                    ),
                    FilledButton.icon(
                      onPressed: onOpenInspector,
                      icon: const Icon(Icons.bug_report),
                      label: const Text('Launch Ad Inspector'),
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
                  'Startup Preflight Check',
                  style: Theme.of(context).textTheme.titleMedium,
                ),
                const SizedBox(height: 8),
                Text(
                  'Application ID: ${preflight?['applicationId'] ?? 'Not detected'}',
                ),
                if (issues.isEmpty)
                  const Padding(
                    padding: EdgeInsets.only(top: 8),
                    child: Text('All startup preflight checks passed.'),
                  )
                else
                  for (final Object? raw in issues)
                    Builder(
                      builder: (BuildContext context) {
                        final Map<String, Object?> issue =
                            (raw! as Map<Object?, Object?>)
                                .cast<String, Object?>();
                        return ListTile(
                          contentPadding: EdgeInsets.zero,
                          leading: const Icon(
                            Icons.warning_amber,
                            color: Colors.orange,
                          ),
                          title: Text('${issue['message']}'),
                          subtitle: Text('${issue['remediation']}'),
                        );
                      },
                    ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
