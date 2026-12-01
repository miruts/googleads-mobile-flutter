# Direct Native Interop Readiness (Option 6 — Flutter 3.50+ `JNIgen` / `FFIgen`)

`google_mobile_ads_platform_interface` v10 is designed so that **Option 5** (Pigeon `@ProxyApi` over `MethodChannel`) ships today on Flutter 3.38+ while **Option 6** (Direct Native Interop via `JNIgen`, `FFIgen`/`swift2objc`, or Pigeon's Native Interop backend) can drop in behind `GoogleAdsPlatform` **with zero breaking changes to the public `google_mobile_ads` API**.

## Architectural Hook: `SyncCapabilities`

`GoogleAdsPlatform` exposes an optional synchronous capability contract:

```dart
abstract class SyncCapabilities {
  AdSize resolveLargeAnchoredAdaptiveBannerSizeSync({
    required int width,
    AdOrientation orientation = AdOrientation.current,
  });

  bool canRequestAdsSync();

  bool isPreloadedAdAvailableSync({
    required PreloadableAdFormat format,
    required String preloadId,
  });
}
```

### How Public Widgets & Placements Consume It Automatically

1. **Frame-1 Zero-CLS Banner Sizing (`AnchoredBannerAd`)**:
   - When `GoogleAdsPlatform.instance.syncCapabilities` is non-null, `AnchoredBannerAd` resolves `resolveLargeAnchoredAdaptiveBannerSizeSync(width: ...)` synchronously inside `LayoutBuilder` on **frame 1**, reserving exact native height without waiting for an async platform round-trip.
   - When `syncCapabilities == null` (Pigeon channel backend), `AnchoredBannerAd` transparently falls back to `await resolveLargeAnchoredAdaptiveBannerSize(...)` while keeping the exact same widget API.

2. **Instant Consent & Preloader Readiness**:
   - `GoogleAds.instance.canRequestAdsSync` and `AdPlacement.isReadySync` delegate to `syncCapabilities` when available, avoiding `FutureBuilder` boilerplate in Flutter 3.50+ apps running with merged UI/platform threads.

## Native Interop Drop-In Plan (Flutter 3.50+)

| Layer | Option 5 (Current v10 Default) | Option 6 (Flutter 3.50+ Direct Interop Backend) |
| :--- | :--- | :--- |
| **Android `AdSize` / Preloaders / UMP** | Pigeon `@HostApi` + `@ProxyApi` over Kotlin Decagon | `jnigen` generated bindings directly against `ads-mobile-sdk:1.5.0` & `user-messaging-platform:4.0.0` JAR bytecode |
| **iOS `AdSize` / Preloaders / UMP** | Pigeon `@HostApi` + `@ProxyApi` over Swift Nonagon | `ffigen` / `objective_c` / `swift2objc` bindings directly against `GoogleMobileAds.xcframework` & `UserMessagingPlatform.xcframework` |
| **Inline Banner & Native Views** | `AndroidView` / `UiKitView` via `PlatformViewFactory` | Still requires thin native `PlatformViewFactory` (~300 LOC) because `AdView`/`NativeAdView`/`GADBannerView`/`GADNativeAdView` are OS views required for OMID viewability and Confirmed Click |
| **Decagon `MobileAds.initialize()` Threading** | Two-phase `async`/`await` over `Dispatchers.IO` (Phase 1 returns when core SDK is ready; Phase 2 streams adapter status) | Still async off-main-thread on Flutter 3.50 (merged UI/Platform thread cannot block on `@WorkerThread` init); sync JNI fast-paths apply to non-blocking getters |
| **Public Dart API (`google_mobile_ads`)** | Unchanged | **Unchanged** (synchronous fast-paths automatically activate via `SyncCapabilities`) |
