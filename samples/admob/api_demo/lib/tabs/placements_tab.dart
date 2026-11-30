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

class PlacementsTab extends StatefulWidget {
  const PlacementsTab({
    super.key,
    required this.interstitial,
    required this.rewarded,
    required this.rewardedInterstitial,
    required this.appOpen,
  });

  final InterstitialPlacement interstitial;
  final RewardedPlacement rewarded;
  final RewardedInterstitialPlacement rewardedInterstitial;
  final AppOpenPlacement appOpen;

  @override
  State<PlacementsTab> createState() => _PlacementsTabState();
}

class _PlacementsTabState extends State<PlacementsTab> {
  int _coins = 0;

  void _toast(String text) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: <Widget>[
        Card(
          child: ListTile(
            leading: const Icon(Icons.monetization_on_outlined),
            title: Text('Reward Balance: $_coins coins'),
            subtitle: const Text(
              'All 4 full-screen formats backed 1:1 by native Decagon/Nonagon Preloaders.',
            ),
          ),
        ),
        const SizedBox(height: 12),
        _PlacementCard(
          title: 'Interstitial Placement',
          placement: widget.interstitial,
          buttonLabel: 'Show Interstitial',
          onShow: () async {
            final AdShowOutcome outcome = await widget.interstitial.show(
              fallback: const FallbackBehavior.loadOnDemand(),
            );
            switch (outcome) {
              case AdDismissed():
                _toast('Interstitial dismissed & auto-disposed.');
              case AdNotAvailable(:final AdLoadException? lastError):
                _toast('No interstitial ready: ${lastError?.reason.name ?? 'empty'}');
              case AdShowFailed(:final AdPresentationException error):
                _toast('Show failed: ${error.reason.name}');
            }
          },
        ),
        _PlacementCard(
          title: 'Rewarded Placement',
          placement: widget.rewarded,
          buttonLabelBuilder: (PlacementState s) =>
              'Watch for ${s.peekReward?.amount ?? 10} ${s.peekReward?.type ?? 'coins'}',
          onShow: () async {
            final RewardedShowOutcome outcome = await widget.rewarded.show(
              fallback: const FallbackBehavior.loadOnDemand(),
            );
            switch (outcome) {
              case RewardedEarned(:final RewardItem reward):
                setState(() => _coins += reward.amount);
                _toast('Earned ${reward.amount} ${reward.type}!');
              case RewardedDismissedWithoutReward():
                _toast('Dismissed before earning reward.');
              case RewardedNotAvailable():
                _toast('No rewarded ad ready.');
              case RewardedShowFailed(:final AdPresentationException error):
                _toast('Show failed: ${error.reason.name}');
            }
          },
        ),
        _PlacementCard(
          title: 'Rewarded Interstitial Placement',
          placement: widget.rewardedInterstitial,
          buttonLabel: 'Show Rewarded Interstitial',
          onShow: () async {
            final RewardedShowOutcome outcome =
                await widget.rewardedInterstitial.show(
              fallback: const FallbackBehavior.loadOnDemand(),
            );
            if (outcome case RewardedEarned(:final RewardItem reward)) {
              setState(() => _coins += reward.amount);
              _toast('Earned ${reward.amount} ${reward.type}!');
            }
          },
        ),
        _PlacementCard(
          title: 'App Open Placement (Foreground Auto-Show)',
          placement: widget.appOpen,
          buttonLabel: 'Show App Open Now',
          onShow: () async {
            final AdShowOutcome outcome = await widget.appOpen.show(
              fallback: const FallbackBehavior.loadOnDemand(),
            );
            _toast('App Open outcome: ${outcome.runtimeType}');
          },
        ),
        const SizedBox(height: 16),
        Text(
          'Inline Adaptive Banner',
          style: Theme.of(context).textTheme.titleMedium,
        ),
        const SizedBox(height: 8),
        const AdDebugOverlay(
          child: InlineBannerAd(
            adUnitId: AdUnitId.testBanner,
            maxHeight: 160,
          ),
        ),
      ],
    );
  }
}

class _PlacementCard extends StatelessWidget {
  const _PlacementCard({
    required this.title,
    required this.placement,
    required this.onShow,
    this.buttonLabel,
    this.buttonLabelBuilder,
  });

  final String title;
  final AdPlacement placement;
  final VoidCallback onShow;
  final String? buttonLabel;
  final String Function(PlacementState state)? buttonLabelBuilder;

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<PlacementState>(
      valueListenable: placement,
      builder: (BuildContext context, PlacementState state, _) {
        return Card(
          margin: const EdgeInsets.only(bottom: 10),
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Row(
              children: <Widget>[
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: <Widget>[
                      Text(title, style: Theme.of(context).textTheme.titleSmall),
                      const SizedBox(height: 4),
                      Text(
                        'Buffer: ${state.availableCount}/${state.bufferSize} (${state.status.name})',
                        style: Theme.of(context).textTheme.bodySmall,
                      ),
                    ],
                  ),
                ),
                FilledButton(
                  onPressed: onShow,
                  child: Text(
                    buttonLabelBuilder?.call(state) ?? buttonLabel ?? 'Show',
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}
