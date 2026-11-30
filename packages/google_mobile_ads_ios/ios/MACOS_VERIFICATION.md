# macOS / Xcode Verification Guide for `google_mobile_ads_ios`

This package targets **Nonagon iOS (`Google-Mobile-Ads-SDK ~> 13.11`)** and **UserMessagingPlatform** in pure **Swift 5.9+** with generated Pigeon `@ProxyApi` bindings (`GoogleAdsApi.g.swift`). Because Xcode is unavailable on Linux, run the following commands on macOS (Xcode 16+ / iOS 18+ Simulator):

## 1. Verify Pigeon Codegen & Dart Tests (cross-platform)

```bash
cd packages/google_mobile_ads_ios
flutter pub get
dart run pigeon --input pigeons/google_ads_api.dart
flutter analyze
flutter test
```

## 2. Verify CocoaPods Lint & Build

```bash
cd packages/google_mobile_ads_ios/ios
pod lib lint google_mobile_ads_ios.podspec --allow-warnings --use-libraries
```

## 3. Verify SwiftPM Build & XCTests (Xcode)

```bash
cd samples/admob/api_demo
flutter pub get
flutter build ios --simulator --no-codesign

# Run native Swift XCTests against iOS Simulator:
cd ios
xcodebuild test \
  -workspace Runner.xcworkspace \
  -scheme Runner \
  -destination 'platform=iOS Simulator,name=iPhone 16 Pro'
```

## 4. Verify `quick_start` iOS Simulator Build

```bash
cd samples/admob/quick_start
flutter pub get
flutter build ios --simulator --no-codesign
```
