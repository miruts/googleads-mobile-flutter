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

import 'tabs/diagnostics_tab.dart';
import 'tabs/feed_pool_tab.dart';
import 'tabs/native_gallery_tab.dart';
import 'tabs/placements_tab.dart';

final InterstitialPlacement levelEndPlacement = InterstitialPlacement(
  adUnitId: AdUnitId.testInterstitial,
  preloadId: 'demo_interstitial',
);

final RewardedPlacement bonusCoinsPlacement = RewardedPlacement(
  adUnitId: AdUnitId.testRewarded,
  preloadId: 'demo_rewarded',
  defaultRewardHint: const RewardItem(amount: 10, type: 'coins'),
);

final RewardedInterstitialPlacement checkpointPlacement =
    RewardedInterstitialPlacement(
  adUnitId: AdUnitId.testRewardedInterstitial,
  preloadId: 'demo_rewarded_interstitial',
  defaultRewardHint: const RewardItem(amount: 5, type: 'gems'),
);

final AppOpenPlacement resumeAppPlacement = AppOpenPlacement(
  adUnitId: AdUnitId.testAppOpen,
  preloadId: 'demo_app_open',
  showOnAppForeground: true,
);

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await GoogleAds.instance.start(
    consent: const ConsentConfig.auto(),
    requestConfiguration: const RequestConfiguration(
      maxAdContentRating: MaxAdContentRating.pg,
    ),
    preload: <AdPlacement>[
      levelEndPlacement,
      bonusCoinsPlacement,
      checkpointPlacement,
      resumeAppPlacement,
    ],
    observer: AdTelemetryObserver(
      onPaid: (AdPaidDiagnostic e) =>
          debugPrint('[Demo Telemetry] Paid ${e.valueMicros} ${e.currencyCode}'),
      onError: (AdException e) => debugPrint(e.toDiagnosticReport()),
    ),
  );
  runApp(const ApiDemoApp());
}

class ApiDemoApp extends StatefulWidget {
  const ApiDemoApp({super.key});

  @override
  State<ApiDemoApp> createState() => _ApiDemoAppState();
}

class _ApiDemoAppState extends State<ApiDemoApp> {
  ThemeMode _themeMode = ThemeMode.system;
  int _selectedIndex = 0;

  @override
  Widget build(BuildContext context) {
    final List<Widget> tabs = <Widget>[
      PlacementsTab(
        interstitial: levelEndPlacement,
        rewarded: bonusCoinsPlacement,
        rewardedInterstitial: checkpointPlacement,
        appOpen: resumeAppPlacement,
      ),
      const NativeGalleryTab(),
      const FeedPoolTab(),
      const DiagnosticsTab(),
    ];

    return MaterialApp(
      title: 'GMA Flutter v10 Demo',
      themeMode: _themeMode,
      theme: ThemeData(
        colorSchemeSeed: const Color(0xFF1A73E8),
        useMaterial3: true,
      ),
      darkTheme: ThemeData(
        colorSchemeSeed: const Color(0xFF8AB4F8),
        brightness: Brightness.dark,
        useMaterial3: true,
      ),
      home: Scaffold(
        appBar: AppBar(
          title: const Text('GMA Flutter v10 Demo'),
          actions: <Widget>[
            IconButton(
              tooltip: 'Toggle Light / Dark theme',
              icon: Icon(
                _themeMode == ThemeMode.dark
                    ? Icons.light_mode
                    : Icons.dark_mode,
              ),
              onPressed: () {
                setState(() {
                  _themeMode = _themeMode == ThemeMode.dark
                      ? ThemeMode.light
                      : ThemeMode.dark;
                });
              },
            ),
          ],
        ),
        body: IndexedStack(index: _selectedIndex, children: tabs),
        bottomNavigationBar: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            const AdDebugOverlay(
              child: AnchoredBannerAd(adUnitId: AdUnitId.testBanner),
            ),
            NavigationBar(
              selectedIndex: _selectedIndex,
              onDestinationSelected: (int i) =>
                  setState(() => _selectedIndex = i),
              destinations: const <NavigationDestination>[
                NavigationDestination(
                  icon: Icon(Icons.bolt),
                  label: 'Placements',
                ),
                NavigationDestination(
                  icon: Icon(Icons.view_agenda_outlined),
                  label: 'Native 6×',
                ),
                NavigationDestination(
                  icon: Icon(Icons.dynamic_feed),
                  label: 'Feed Pool',
                ),
                NavigationDestination(
                  icon: Icon(Icons.analytics_outlined),
                  label: 'Diagnostics',
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
