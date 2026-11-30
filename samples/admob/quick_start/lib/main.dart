import 'dart:async';
import 'package:flutter/material.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';

final _interstitial = InterstitialPlacement(adUnitId: AdUnitId.testInterstitial);
final _rewarded = RewardedPlacement(adUnitId: AdUnitId.testRewarded);
final _appOpen = AppOpenPlacement(
  adUnitId: AdUnitId.testAppOpen,
  showOnAppForeground: true,
);

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  unawaited(
    MobileAds.bootstrap(
      preload: <AdPlacement<dynamic>>[_interstitial, _rewarded, _appOpen],
      observer: AdTelemetryObserver(
        onPaid: (AdPaidEvent e) => debugPrint('Paid: ${e.valueMicros} ${e.currencyCode}'),
        onLoadFailed: (AdLoadException e) => debugPrint(e.toDiagnosticReport()),
      ),
    ),
  );
  runApp(const QuickStartApp());
}

class QuickStartApp extends StatefulWidget {
  const QuickStartApp({super.key});
  @override
  State<QuickStartApp> createState() => _QuickStartAppState();
}

class _QuickStartAppState extends State<QuickStartApp> {
  int _coins = 0;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      theme: ThemeData(colorSchemeSeed: Colors.indigo, useMaterial3: true),
      home: Scaffold(
        appBar: AppBar(title: Text('GMA Quick Start • Coins: $_coins')),
        body: ListView(
          padding: const EdgeInsets.all(16),
          children: <Widget>[
            FilledButton(
              onPressed: () => _interstitial.show(fallback: EmptyBufferBehavior.loadOnDemand),
              child: const Text('Show Interstitial'),
            ),
            const SizedBox(height: 8),
            ValueListenableBuilder<PlacementState>(
              valueListenable: _rewarded,
              builder: (_, PlacementState state, _) => FilledButton.tonal(
                onPressed: () async {
                  if (await _rewarded.show() case RewardedEarned(:final reward)) {
                    setState(() => _coins += reward.amount.toInt());
                  }
                },
                child: Text(state.isReady ? 'Watch Rewarded Ad' : 'Loading Rewarded...'),
              ),
            ),
            const SizedBox(height: 16),
            const NativeTemplateAdWidget(adUnitId: AdUnitId.testNative, template: TemplateType.compactRow),
          ],
        ),
        bottomNavigationBar: const SafeArea(child: AnchoredBannerAdWidget(adUnitId: AdUnitId.testBanner)),
      ),
    );
  }
}
