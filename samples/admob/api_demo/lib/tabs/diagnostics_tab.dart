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
import 'package:google_mobile_ads/google_mobile_ads.dart';

/// Live in-app diagnostics, mediation waterfall log, preflight report, and UMP controls.
class DiagnosticsTab extends StatelessWidget {
  const DiagnosticsTab({super.key});

  @override
  Widget build(BuildContext context) {
    final AdDiagnosticsController diagnostics = GoogleAds.instance.diagnostics;
    return ListenableBuilder(
      listenable: diagnostics,
      builder: (BuildContext context, _) {
        final ConsentSnapshot? consent = diagnostics.lastConsentSnapshot;
        final PreflightCheckResult? preflight = diagnostics.lastPreflight;
        return ListView(
          padding: const EdgeInsets.all(16),
          children: <Widget>[
            Card(
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      'UMP Privacy & Ad Inspector',
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    const SizedBox(height: 6),
                    Text(
                      'Can request ads: ${consent?.canRequestAds ?? false} • '
                      'Status: ${consent?.status.name ?? 'unknown'}',
                    ),
                    if (preflight != null)
                      Text(
                        'Preflight App ID: ${preflight.applicationId ?? 'missing'} '
                        '(${preflight.issues.length} issue(s))',
                      ),
                    const SizedBox(height: 12),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: <Widget>[
                        FilledButton.icon(
                          onPressed: () => GoogleAds.instance.openAdInspector(),
                          icon: const Icon(Icons.bug_report_outlined),
                          label: const Text('Ad Inspector'),
                        ),
                        FilledButton.tonal(
                          onPressed: () =>
                              GoogleAds.instance.consent.showPrivacyOptionsForm(),
                          child: const Text('Privacy Options'),
                        ),
                        OutlinedButton(
                          onPressed: () => GoogleAds.instance.consent.reset(),
                          child: const Text('Reset UMP'),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 12),
            Text(
              'Active Ads (${diagnostics.activeAds.length}) • '
              'Preload Buffers (${diagnostics.preloadBuffers.length})',
              style: Theme.of(context).textTheme.titleSmall,
            ),
            const SizedBox(height: 8),
            Text(
              'Recent Waterfall & Telemetry Events (${diagnostics.recentEvents.length})',
              style: Theme.of(context).textTheme.titleSmall,
            ),
            const SizedBox(height: 6),
            if (diagnostics.recentEvents.isEmpty)
              const Text('No events recorded yet.')
            else
              for (final AdDiagnosticEvent event
                  in diagnostics.recentEvents.reversed.take(25))
                Card(
                  margin: const EdgeInsets.only(bottom: 6),
                  child: ListTile(
                    dense: true,
                    title: Text('${event.toJson()['kind']} • ${event.toJson()['format'] ?? ''}'),
                    subtitle: Text(
                      (event.toJson()['waterfall'] ??
                              event.toJson()['remediationHint'] ??
                              event.toJson()['adUnitId'] ??
                              '')
                          .toString(),
                    ),
                  ),
                ),
          ],
        );
      },
    );
  }
}
