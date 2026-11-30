# `google_mobile_ads` v10 (Post-Play-Services Clean-Slate Prototype)

Federated, Dart 3-native Google Mobile Ads SDK for Flutter targeting **Decagon Android (`ads-mobile-sdk:1.5.0`) + UMP `4.0.0`** and **Nonagon iOS (`Google-Mobile-Ads-SDK ~> 13.11`) + UMP** exclusively over Pigeon `@ProxyApi`.

## Key Highlights

- **Single Entry Point**: `await GoogleAds.instance.start(consent: const ConsentConfig.auto(), preload: [...], observer: ...)`
- **Declarative Inline Widgets**: `AnchoredBannerAd`, `InlineBannerAd`, `NativeTemplateAd` (6 OMID-compliant cross-platform templates with auto-theming & native-measured intrinsic height), `AdFeedPool` + `AdFeedSlot`, and `AdDebugOverlay`.
- **Preloader-First Full-Screen Placements**: `InterstitialPlacement`, `RewardedPlacement`, `RewardedInterstitialPlacement`, and `AppOpenPlacement(showOnAppForeground: true)` returning exhaustive Dart 3 `AdShowOutcome` / `RewardedShowOutcome`.
- **3-Layer Diagnostics & DevTools Extension**: Canonical `sealed class AdException`, `MediationWaterfallReport`, `AdTelemetryObserver`, debug preflight checks, and bundled Flutter DevTools Extension (`extension/devtools/`).
- **First-Class Unit Testing**: Swap `GoogleAdsPlatform.instance = FakeGoogleAdsPlatform()` from `package:google_mobile_ads_platform_interface/testing.dart`.
- **Migration Tooling**: `dart fix --apply` via `lib/fix_data.yaml` and incremental `google_mobile_ads_v9_compat` adapter.
