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

/// Demonstrates bounded PlatformView recycling across a 100-item feed.
class FeedPoolTab extends StatefulWidget {
  const FeedPoolTab({super.key});

  @override
  State<FeedPoolTab> createState() => _FeedPoolTabState();
}

class _FeedPoolTabState extends State<FeedPoolTab> {
  late final AdFeedPool _pool;

  @override
  void initState() {
    super.initState();
    _pool = AdFeedPool.native(
      adUnitId: AdUnitId.testNative,
      template: NativeAdTemplate.compactRow,
      maxActiveViews: 4,
    );
  }

  @override
  void dispose() {
    unawaited(_pool.dispose());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: <Widget>[
        ListenableBuilder(
          listenable: _pool,
          builder: (BuildContext context, _) {
            return MaterialBanner(
              content: Text(
                'AdFeedPool: ${_pool.loadedCount}/${_pool.maxActiveViews} PlatformViews allocated '
                '(${_pool.activeMountedSlots} mounted)',
              ),
              actions: const <Widget>[SizedBox.shrink()],
            );
          },
        ),
        Expanded(
          child: ListView.builder(
            padding: const EdgeInsets.all(12),
            itemCount: 100,
            itemBuilder: (BuildContext context, int index) {
              if (index % 7 == 3) {
                return Padding(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  child: AdFeedSlot(pool: _pool, slotIndex: index),
                );
              }
              return Card(
                margin: const EdgeInsets.symmetric(vertical: 6),
                child: ListTile(
                  leading: CircleAvatar(child: Text('${index + 1}')),
                  title: Text('Feed Story #${index + 1}'),
                  subtitle: const Text(
                    'Scrolling recycles bounded PlatformViews safely with zero double-mount crashes.',
                  ),
                ),
              );
            },
          ),
        ),
      ],
    );
  }
}
