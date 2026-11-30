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

/// Demonstrates declarative [AnchoredBannerAdWidget] and [InlineBannerAdWidget].
class BannerPage extends StatefulWidget {
  const BannerPage({super.key});

  @override
  State<BannerPage> createState() => _BannerPageState();
}

class _BannerPageState extends State<BannerPage> {
  bool _showOverlay = true;
  String _status = 'Loading adaptive banners...';

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Adaptive Banners'),
        actions: <Widget>[
          IconButton(
            tooltip: 'Toggle AdDebugOverlay',
            onPressed: () => setState(() => _showOverlay = !_showOverlay),
            icon: Icon(
              _showOverlay ? Icons.bug_report : Icons.bug_report_outlined,
            ),
          ),
        ],
      ),
      body: Column(
        children: <Widget>[
          Expanded(
            child: ListView(
              padding: const EdgeInsets.all(16),
              children: <Widget>[
                Card(
                  child: ListTile(
                    leading: const Icon(Icons.info_outline),
                    title: const Text('Banner Status'),
                    subtitle: Text(_status),
                  ),
                ),
                const SizedBox(height: 16),
                Text(
                  'Inline Adaptive Banner (Scrollable Content)',
                  style: Theme.of(context).textTheme.titleSmall,
                ),
                const SizedBox(height: 8),
                InlineBannerAdWidget(
                  adUnitId: AdUnitId.testBanner,
                  maxHeight: 250,
                  showDebugOverlay: _showOverlay,
                  onLoaded: (_, AdSize size) => setState(
                    () => _status =
                        'Inline banner loaded (${size.width}x${size.height})',
                  ),
                  onFailed: (AdLoadException error) => setState(
                    () => _status = 'Inline failed: ${error.reason.name}',
                  ),
                ),
              ],
            ),
          ),
          SafeArea(
            top: false,
            child: AnchoredBannerAdWidget(
              adUnitId: AdUnitId.testBanner,
              showDebugOverlay: _showOverlay,
              onLoaded: (ResponseInfo? info) => setState(
                () => _status =
                    'Anchored banner filled via ${info?.toWaterfallReport().winningAdapter?.displayName ?? 'GMA'}',
              ),
              onFailed: (AdLoadException error) => setState(
                () => _status = 'Anchored failed: ${error.reason.name}',
              ),
            ),
          ),
        ],
      ),
    );
  }
}
