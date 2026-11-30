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

/// Demonstrates reactive [RewardedPlacement] with pre-show reward preview.
class RewardedPage extends StatefulWidget {
  const RewardedPage({super.key});

  @override
  State<RewardedPage> createState() => _RewardedPageState();
}

class _RewardedPageState extends State<RewardedPage> {
  final RewardedPlacement _placement = RewardedPlacement(
    adUnitId: AdUnitId.testRewarded,
    preloadId: 'demo_rewarded',
    bufferSize: 2,
  );
  int _coins = 0;
  String _status = 'Warming up rewarded ad buffer...';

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

  Future<void> _watchToEarn() async {
    final RewardedShowOutcome outcome = await _placement.show(
      fallback: EmptyBufferBehavior.loadOnDemand,
    );
    if (!mounted) return;
    setState(() {
      switch (outcome) {
        case RewardedEarned(:final RewardItem reward):
          _coins += reward.amount.toInt();
          _status = 'Earned ${reward.amount} ${reward.type}!';
        case RewardedDismissedWithoutReward():
          _status = 'Ad closed before reward completion.';
        case RewardedAdNotAvailable(:final AdLoadException? lastError):
          _status = 'Unavailable: ${lastError?.reason.name ?? 'empty buffer'}';
        case RewardedShowFailed(:final AdPresentationException error):
          _status = 'Presentation failed: ${error.reason.name}';
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Rewarded Placement')),
      body: Padding(
        padding: const EdgeInsets.all(20),
        child: ValueListenableBuilder<PlacementState>(
          valueListenable: _placement,
          builder: (BuildContext context, PlacementState state, _) {
            final RewardItem? peek = state.peekReward;
            return Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                Card(
                  child: ListTile(
                    leading: const Icon(Icons.monetization_on_outlined),
                    title: Text('Coins: $_coins'),
                    subtitle: Text(
                      'Buffer: ${state.availableCount}/${state.bufferSize} • $_status',
                    ),
                  ),
                ),
                const SizedBox(height: 20),
                FilledButton.icon(
                  onPressed: _watchToEarn,
                  icon: const Icon(Icons.ondemand_video),
                  label: Text(
                    peek != null
                        ? 'Watch Ad to Earn ${peek.amount} ${peek.type}'
                        : (state.isReady
                              ? 'Watch Preloaded Rewarded Ad'
                              : 'Load & Watch Rewarded Ad'),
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
