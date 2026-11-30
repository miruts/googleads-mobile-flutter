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

/// Demonstrates [RewardedInterstitialPlacement] with an opt-out confirmation dialog.
class RewardedInterstitialPage extends StatefulWidget {
  const RewardedInterstitialPage({super.key});

  @override
  State<RewardedInterstitialPage> createState() =>
      _RewardedInterstitialPageState();
}

class _RewardedInterstitialPageState extends State<RewardedInterstitialPage> {
  final RewardedInterstitialPlacement _placement =
      RewardedInterstitialPlacement(
        adUnitId: AdUnitId.testRewardedInterstitial,
        preloadId: 'demo_rewarded_interstitial',
        bufferSize: 2,
      );
  int _coins = 0;
  String _status = 'Warming up rewarded interstitial buffer...';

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

  Future<void> _confirmAndShow() async {
    final bool? proceed = await showDialog<bool>(
      context: context,
      builder: (BuildContext dialogContext) => AlertDialog(
        title: const Text('Watch Rewarded Interstitial?'),
        content: const Text('Watch a short ad to earn bonus coins.'),
        actions: <Widget>[
          TextButton(
            onPressed: () => Navigator.of(dialogContext).pop(false),
            child: const Text('No thanks'),
          ),
          FilledButton(
            onPressed: () => Navigator.of(dialogContext).pop(true),
            child: const Text('Watch'),
          ),
        ],
      ),
    );
    if (proceed != true || !mounted) return;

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
          _status = 'Dismissed before earning reward.';
        case RewardedAdNotAvailable(:final AdLoadException? lastError):
          _status = 'Unavailable: ${lastError?.reason.name ?? 'empty buffer'}';
        case RewardedShowFailed(:final AdPresentationException error):
          _status = 'Show failed: ${error.reason.name}';
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Rewarded Interstitial')),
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
                    leading: const Icon(Icons.stars_outlined),
                    title: Text('Bonus Coins: $_coins'),
                    subtitle: Text(
                      'Buffer: ${state.availableCount}/${state.bufferSize} • $_status',
                    ),
                  ),
                ),
                const SizedBox(height: 20),
                FilledButton(
                  onPressed: _confirmAndShow,
                  child: const Text('Show Rewarded Interstitial'),
                ),
              ],
            );
          },
        ),
      ),
    );
  }
}
