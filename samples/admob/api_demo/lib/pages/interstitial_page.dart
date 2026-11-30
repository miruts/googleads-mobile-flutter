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

/// Demonstrates preloader-backed [InterstitialPlacement] and sealed [AdShowOutcome].
class InterstitialPage extends StatefulWidget {
  const InterstitialPage({super.key});

  @override
  State<InterstitialPage> createState() => _InterstitialPageState();
}

class _InterstitialPageState extends State<InterstitialPage> {
  final InterstitialPlacement _placement = InterstitialPlacement(
    adUnitId: AdUnitId.testInterstitial,
    preloadId: 'demo_interstitial',
    bufferSize: 2,
  );
  EmptyBufferBehavior _fallback = EmptyBufferBehavior.loadOnDemand;
  String _lastOutcome = 'Ready to show an interstitial ad.';

  @override
  void initState() {
    super.initState();
    unawaited(_placement.start());
  }

  @override
  void dispose() {
    unawaited(_placement.dispose());
    super.dispose();
  }

  Future<void> _show() async {
    final AdShowOutcome outcome = await _placement.show(fallback: _fallback);
    if (!mounted) return;
    setState(() {
      _lastOutcome = switch (outcome) {
        AdShownAndDismissed() => 'Interstitial shown and dismissed.',
        AdNotAvailable(:final AdLoadException? lastError) =>
          'No ad available (${lastError?.reason.name ?? 'buffer empty'}).',
        AdShowFailed(:final AdPresentationException error) =>
          'Presentation failed: ${error.reason.name}',
      };
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Interstitial Placement')),
      body: Padding(
        padding: const EdgeInsets.all(20),
        child: ValueListenableBuilder<PlacementState>(
          valueListenable: _placement,
          builder: (BuildContext context, PlacementState state, _) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(
                          'Buffer: ${state.availableCount} / ${state.bufferSize} (${state.status.name})',
                          style: Theme.of(context).textTheme.titleMedium,
                        ),
                        const SizedBox(height: 8),
                        LinearProgressIndicator(
                          value: state.bufferSize > 0
                              ? state.availableCount / state.bufferSize
                              : 0,
                        ),
                        const SizedBox(height: 8),
                        Text(_lastOutcome),
                      ],
                    ),
                  ),
                ),
                const SizedBox(height: 16),
                SegmentedButton<EmptyBufferBehavior>(
                  segments: const <ButtonSegment<EmptyBufferBehavior>>[
                    ButtonSegment(
                      value: EmptyBufferBehavior.skip,
                      label: Text('Skip'),
                    ),
                    ButtonSegment(
                      value: EmptyBufferBehavior.waitUpTo,
                      label: Text('Wait 2s'),
                    ),
                    ButtonSegment(
                      value: EmptyBufferBehavior.loadOnDemand,
                      label: Text('On-Demand'),
                    ),
                  ],
                  selected: <EmptyBufferBehavior>{_fallback},
                  onSelectionChanged: (Set<EmptyBufferBehavior> next) =>
                      setState(() => _fallback = next.first),
                ),
                const SizedBox(height: 20),
                FilledButton.icon(
                  onPressed: _show,
                  icon: const Icon(Icons.play_arrow),
                  label: Text(
                    state.isReady
                        ? 'Show Preloaded Interstitial'
                        : 'Show (${_fallback.name})',
                  ),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}
