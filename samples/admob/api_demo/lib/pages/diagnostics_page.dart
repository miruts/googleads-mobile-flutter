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

import 'package:flutter/material.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';

/// Live in-app diagnostics stream, preflight audit, and consent/inspector controls.
class DiagnosticsPage extends StatefulWidget {
  const DiagnosticsPage({super.key, this.preflightReport});

  final PreflightReport? preflightReport;

  @override
  State<DiagnosticsPage> createState() => _DiagnosticsPageState();
}

class _DiagnosticsPageState extends State<DiagnosticsPage> {
  PreflightReport? _report;
  StreamSubscription<AdDiagnosticEvent>? _sub;

  @override
  void initState() {
    super.initState();
    _report = widget.preflightReport;
    _sub = MobileAds.instance.diagnostics.events.listen((_) {
      if (mounted) setState(() {});
    });
    if (_report == null) {
      unawaited(_runPreflight());
    }
  }

  @override
  void dispose() {
    unawaited(_sub?.cancel());
    super.dispose();
  }

  Future<void> _runPreflight() async {
    final PreflightReport report = await MobileAdsPreflight.run(
      logToConsole: false,
    );
    if (!mounted) return;
    setState(() => _report = report);
  }

  @override
  Widget build(BuildContext context) {
    final List<AdDiagnosticEvent> events =
        MobileAds.instance.diagnostics.history.reversed.toList();
    return Scaffold(
      appBar: AppBar(title: const Text('Diagnostics & Waterfall')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: <Widget>[
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: <Widget>[
              FilledButton.icon(
                onPressed: () => MobileAds.instance.openAdInspector((_) {}),
                icon: const Icon(Icons.bug_report_outlined),
                label: const Text('Open Ad Inspector'),
              ),
              OutlinedButton.icon(
                onPressed: _runPreflight,
                icon: const Icon(Icons.fact_check_outlined),
                label: const Text('Run Preflight'),
              ),
              OutlinedButton.icon(
                onPressed: () async {
                  await ConsentInformation.instance.reset();
                  if (context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text('UMP consent reset.')),
                    );
                  }
                },
                icon: const Icon(Icons.restart_alt),
                label: const Text('Reset UMP'),
              ),
            ],
          ),
          if (_report != null) ...<Widget>[
            const SizedBox(height: 12),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: SelectableText(
                  _report!.toConsoleSummary(),
                  style: const TextStyle(fontFamily: 'monospace', fontSize: 12),
                ),
              ),
            ),
          ],
          const SizedBox(height: 12),
          Text(
            'Recent Events (${events.length})',
            style: Theme.of(context).textTheme.titleMedium,
          ),
          const SizedBox(height: 8),
          for (final AdDiagnosticEvent event in events)
            Card(
              child: ListTile(
                dense: true,
                title: Text(event.eventType),
                subtitle: Text(event.toJson().toString()),
              ),
            ),
        ],
      ),
    );
  }
}
