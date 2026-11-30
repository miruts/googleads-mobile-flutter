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

/// Demonstrates bounded native ad recycling across a 100-item feed via [AdFeedPool].
class FeedPoolPage extends StatefulWidget {
  const FeedPoolPage({super.key});

  @override
  State<FeedPoolPage> createState() => _FeedPoolPageState();
}

class _FeedPoolPageState extends State<FeedPoolPage> {
  late final AdFeedPool _pool = AdFeedPool(
    adUnitId: AdUnitId.testNative,
    type: AdFeedSlotType.nativeTemplate,
    template: TemplateType.compactRow,
    maxActiveAds: 3,
  );

  @override
  void dispose() {
    _pool.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Feed Recycling Pool'),
        actions: <Widget>[
          ListenableBuilder(
            listenable: _pool,
            builder: (BuildContext context, _) => Padding(
              padding: const EdgeInsets.only(right: 12),
              child: Chip(
                label: Text(
                  'Live ${_pool.activeAdCount}/${_pool.maxActiveAds} • Mounted ${_pool.leasedAdCount}',
                ),
              ),
            ),
          ),
        ],
      ),
      body: ListView.builder(
        padding: const EdgeInsets.all(12),
        itemCount: 100,
        itemBuilder: (BuildContext context, int index) {
          if (index > 0 && index % 6 == 0) {
            return Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: AdFeedSlot(
                pool: _pool,
                slotIndex: index,
                showDebugOverlay: true,
              ),
            );
          }
          return Card(
            child: ListTile(
              leading: CircleAvatar(child: Text('${index + 1}')),
              title: Text('Feed Story #${index + 1}'),
              subtitle: const Text(
                'Scroll rapidly to observe bounded PlatformView recycling.',
              ),
            ),
          );
        },
      ),
    );
  }
}
