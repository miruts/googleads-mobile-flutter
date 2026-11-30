import 'package:flutter/material.dart';
import 'package:google_mobile_ads/google_mobile_ads.dart';

final levelEndAd = InterstitialPlacement(adUnitId: AdUnitId.testInterstitial);
final bonusCoinsAd = RewardedPlacement(adUnitId: AdUnitId.testRewarded);
final appOpenAd = AppOpenPlacement(
  adUnitId: AdUnitId.testAppOpen,
  showOnAppForeground: true,
);

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await GoogleAds.instance.start(
    consent: const ConsentConfig.auto(),
    preload: [levelEndAd, bonusCoinsAd, appOpenAd],
    observer: AdTelemetryObserver(
      onPaid: (e) => debugPrint('Paid ${e.valueMicros} ${e.currencyCode}'),
      onError: (e) => debugPrint(e.toDiagnosticReport()),
    ),
  );
  runApp(const MaterialApp(home: QuickStartScreen()));
}

class QuickStartScreen extends StatelessWidget {
  const QuickStartScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('GMA v10 Quick Start')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          NativeTemplateAd(
            adUnitId: AdUnitId.testNative,
            template: NativeAdTemplate.cardMediaTop,
            style: NativeAdStyle.fromTheme(context),
          ),
          const SizedBox(height: 12),
          FilledButton(onPressed: levelEndAd.show, child: const Text('Show Interstitial')),
          const SizedBox(height: 8),
          FilledButton.tonal(
            onPressed: () async {
              if (await bonusCoinsAd.show() case RewardedEarned(:final reward)) {
                debugPrint('Earned ${reward.amount} ${reward.type}');
              }
            },
            child: const Text('Watch Rewarded Video'),
          ),
        ],
      ),
      bottomNavigationBar: const SafeArea(child: AnchoredBannerAd(adUnitId: AdUnitId.testBanner)),
    );
  }
}
