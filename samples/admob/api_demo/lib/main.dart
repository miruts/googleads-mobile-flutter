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

import 'pages/app_open_page.dart';
import 'pages/banner_page.dart';
import 'pages/diagnostics_page.dart';
import 'pages/feed_pool_page.dart';
import 'pages/interstitial_page.dart';
import 'pages/native_platform_page.dart';
import 'pages/native_template_page.dart';
import 'pages/rewarded_interstitial_page.dart';
import 'pages/rewarded_page.dart';

void main() {
  WidgetsFlutterBinding.ensureInitialized();
  runApp(const ApiDemoApp());
}

/// Root application widget with Light/Dark Material 3 theme support.
class ApiDemoApp extends StatefulWidget {
  const ApiDemoApp({super.key});

  @override
  State<ApiDemoApp> createState() => _ApiDemoAppState();
}

class _ApiDemoAppState extends State<ApiDemoApp> {
  ThemeMode _themeMode = ThemeMode.system;

  void _toggleTheme() {
    setState(() {
      _themeMode = _themeMode == ThemeMode.dark
          ? ThemeMode.light
          : ThemeMode.dark;
    });
  }

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'Google Mobile Ads API Demo (v9.x)',
      debugShowCheckedModeBanner: false,
      themeMode: _themeMode,
      theme: ThemeData(colorSchemeSeed: Colors.indigo, useMaterial3: true),
      darkTheme: ThemeData(
        colorSchemeSeed: Colors.indigo,
        brightness: Brightness.dark,
        useMaterial3: true,
      ),
      home: LandingPage(
        isDarkMode: _themeMode == ThemeMode.dark,
        onToggleTheme: _toggleTheme,
      ),
    );
  }
}

class _DemoEntry {
  const _DemoEntry(this.title, this.subtitle, this.icon, this.builder);

  final String title;
  final String subtitle;
  final IconData icon;
  final WidgetBuilder builder;
}

/// Landing page orchestrating SDK bootstrap and navigating to format demos.
class LandingPage extends StatefulWidget {
  const LandingPage({
    super.key,
    required this.isDarkMode,
    required this.onToggleTheme,
  });

  final bool isDarkMode;
  final VoidCallback onToggleTheme;

  @override
  State<LandingPage> createState() => _LandingPageState();
}

class _LandingPageState extends State<LandingPage> {
  BootstrapResult? _bootstrapResult;
  String _sdkVersion = '';

  late final List<_DemoEntry> _demos = <_DemoEntry>[
    _DemoEntry(
      'Adaptive Banner',
      'AnchoredBannerAdWidget + InlineBannerAdWidget with debug overlay',
      Icons.view_stream_outlined,
      (_) => const BannerPage(),
    ),
    _DemoEntry(
      'Interstitial Placement',
      'Preloader-backed InterstitialPlacement + sealed AdShowOutcome',
      Icons.fullscreen,
      (_) => const InterstitialPage(),
    ),
    _DemoEntry(
      'Rewarded Placement',
      'Reactive RewardedPlacement with pre-show reward preview',
      Icons.card_giftcard,
      (_) => const RewardedPage(),
    ),
    _DemoEntry(
      'Rewarded Interstitial',
      'RewardedInterstitialPlacement + introductory dialog',
      Icons.stars_outlined,
      (_) => const RewardedInterstitialPage(),
    ),
    _DemoEntry(
      'App Open Placement',
      'Foreground lifecycle reactor guarded by FullScreenAdMutex',
      Icons.open_in_new,
      (_) => const AppOpenPage(),
    ),
    _DemoEntry(
      'Native Templates (6 Layouts)',
      'NativeTemplateAdWidget + NativeAdStyle.fromTheme (Light/Dark)',
      Icons.dashboard_customize_outlined,
      (_) => NativeTemplatePage(
        isDarkMode: widget.isDarkMode,
        onToggleTheme: widget.onToggleTheme,
      ),
    ),
    _DemoEntry(
      'Feed Recycling Pool',
      'AdFeedPool + AdFeedSlot bounded recycling in 100-item ListView',
      Icons.dynamic_feed,
      (_) => const FeedPoolPage(),
    ),
    _DemoEntry(
      'Diagnostics & Waterfall',
      'Live event stream, Preflight report, UMP & Ad Inspector',
      Icons.analytics_outlined,
      (_) => DiagnosticsPage(preflightReport: _bootstrapResult?.preflightReport),
    ),
    _DemoEntry(
      'Custom Native Platform Factory',
      'Backwards-compatible factoryId XML/XIB native layout',
      Icons.code,
      (_) => const NativePlatformPage(),
    ),
  ];

  @override
  void initState() {
    super.initState();
    unawaited(_bootstrap());
  }

  Future<void> _bootstrap() async {
    final BootstrapResult result = await MobileAds.bootstrap(
      observer: AdTelemetryObserver(
        onLoadFailed: (AdLoadException e) => debugPrint(e.toDiagnosticReport()),
      ),
    );
    final String version = result.sdkInitialized
        ? await MobileAds.instance.getVersionString()
        : 'not initialized';
    if (!mounted) return;
    setState(() {
      _bootstrapResult = result;
      _sdkVersion = version;
    });
  }

  @override
  Widget build(BuildContext context) {
    final bool showPrivacy = _bootstrapResult?.isPrivacyOptionsRequired ?? false;
    return Scaffold(
      appBar: AppBar(
        title: const Text('GMA Flutter v9.x Demo'),
        actions: <Widget>[
          IconButton(
            tooltip: 'Toggle Light/Dark Theme',
            onPressed: widget.onToggleTheme,
            icon: Icon(widget.isDarkMode ? Icons.light_mode : Icons.dark_mode),
          ),
          PopupMenuButton<String>(
            onSelected: (String value) {
              if (value == 'privacy') {
                ConsentForm.showPrivacyOptionsForm((FormError? error) {
                  if (error != null && context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(content: Text(error.toAdException().message)),
                    );
                  }
                });
              } else if (value == 'inspector') {
                MobileAds.instance.openAdInspector((_) {});
              }
            },
            itemBuilder: (_) => <PopupMenuEntry<String>>[
              if (showPrivacy)
                const PopupMenuItem<String>(
                  value: 'privacy',
                  child: Text('Privacy Settings'),
                ),
              const PopupMenuItem<String>(
                value: 'inspector',
                child: Text('Ad Inspector'),
              ),
            ],
          ),
        ],
      ),
      body: ListView.separated(
        padding: const EdgeInsets.all(16),
        itemCount: _demos.length,
        separatorBuilder: (_, _) => const SizedBox(height: 8),
        itemBuilder: (BuildContext context, int index) {
          final _DemoEntry item = _demos[index];
          return Card(
            child: ListTile(
              leading: Icon(item.icon),
              title: Text(item.title),
              subtitle: Text(item.subtitle),
              trailing: const Icon(Icons.chevron_right),
              onTap: () => Navigator.of(
                context,
              ).push(MaterialPageRoute<void>(builder: item.builder)),
            ),
          );
        },
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
          child: Text(
            'SDK: ${_sdkVersion.isEmpty ? 'bootstrapping...' : _sdkVersion} • '
            'Consent: ${_bootstrapResult?.consentStatus.name ?? 'pending'}',
            textAlign: TextAlign.center,
            style: Theme.of(context).textTheme.bodySmall,
          ),
        ),
      ),
    );
  }
}
