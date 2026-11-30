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

/// Demonstrates [AppOpenPlacement] with automatic foreground presentation & mutex safety.
class AppOpenPage extends StatefulWidget {
  const AppOpenPage({super.key});

  @override
  State<AppOpenPage> createState() => _AppOpenPageState();
}

class _AppOpenPageState extends State<AppOpenPage> {
  late final AppOpenPlacement _placement;
  String _status =
      'Background and resume the app (or tap Show) to present an App Open ad.';

  @override
  void initState() {
    super.initState();
    _placement = AppOpenPlacement(
      adUnitId: AdUnitId.testAppOpen,
      preloadId: 'demo_app_open',
      showOnAppForeground: true,
      minimumBackgroundDuration: const Duration(seconds: 3),
      onForegroundShowOutcome: (AdShowOutcome outcome) {
        if (!mounted) return;
        setState(() => _status = 'Foreground auto-show: ${outcome.runtimeType}');
      },
    );
    unawaited(_placement.start());
  }

  @override
  void dispose() {
    unawaited(_placement.dispose());
    super.dispose();
  }

  Future<void> _showNow() async {
    final AdShowOutcome outcome = await _placement.show(
      fallback: EmptyBufferBehavior.loadOnDemand,
    );
    if (!mounted) return;
    setState(() {
      _status = switch (outcome) {
        AdShownAndDismissed() => 'App Open ad shown and dismissed.',
        AdNotAvailable(:final AdLoadException? lastError) =>
          'Not available: ${lastError?.reason.name ?? 'empty buffer'}',
        AdShowFailed(:final AdPresentationException error) =>
          'Show failed: ${error.reason.name}',
      };
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('App Open Placement')),
      body: Padding(
        padding: const EdgeInsets.all(20),
        child: ValueListenableBuilder<PlacementState>(
          valueListenable: _placement,
          builder: (BuildContext context, PlacementState state, _) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Card(
                  child: ListTile(
                    leading: const Icon(Icons.open_in_new),
                    title: Text(
                      'Buffered: ${state.availableCount}/${state.bufferSize} (${state.status.name})',
                    ),
                    subtitle: Text(_status),
                  ),
                ),
                const SizedBox(height: 20),
                FilledButton(
                  onPressed: _showNow,
                  child: const Text('Show App Open Ad Now'),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}
