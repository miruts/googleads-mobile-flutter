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

import 'package:flutter/foundation.dart';

import '../diagnostics/ad_format.dart';

/// Platform-aware AdMob / Ad Manager ad unit identifier with built-in test IDs.
@immutable
class AdUnitId {
  /// Creates an [AdUnitId] with distinct Android and iOS unit IDs.
  const AdUnitId.platform({required this.android, required this.ios});

  /// Creates an [AdUnitId] that resolves to the same [id] on every platform.
  const AdUnitId.fixed(String id) : android = id, ios = id;

  /// Android ad unit ID.
  final String android;

  /// iOS ad unit ID.
  final String ios;

  static const String _googleTestPublisherPrefix = 'ca-app-pub-3940256099942544';

  /// Official Google AdMob test adaptive banner ad unit ID.
  static const AdUnitId testBanner = AdUnitId.platform(
    android: 'ca-app-pub-3940256099942544/9214589741',
    ios: 'ca-app-pub-3940256099942544/2435281174',
  );

  /// Official Google AdMob test interstitial ad unit ID.
  static const AdUnitId testInterstitial = AdUnitId.platform(
    android: 'ca-app-pub-3940256099942544/1033173712',
    ios: 'ca-app-pub-3940256099942544/4411468910',
  );

  /// Official Google AdMob test rewarded ad unit ID.
  static const AdUnitId testRewarded = AdUnitId.platform(
    android: 'ca-app-pub-3940256099942544/5224354917',
    ios: 'ca-app-pub-3940256099942544/1712485313',
  );

  /// Official Google AdMob test rewarded interstitial ad unit ID.
  static const AdUnitId testRewardedInterstitial = AdUnitId.platform(
    android: 'ca-app-pub-3940256099942544/5354046379',
    ios: 'ca-app-pub-3940256099942544/6978759866',
  );

  /// Official Google AdMob test app open ad unit ID.
  static const AdUnitId testAppOpen = AdUnitId.platform(
    android: 'ca-app-pub-3940256099942544/9257395921',
    ios: 'ca-app-pub-3940256099942544/5575463023',
  );

  /// Official Google AdMob test native ad unit ID.
  static const AdUnitId testNative = AdUnitId.platform(
    android: 'ca-app-pub-3940256099942544/2247696110',
    ios: 'ca-app-pub-3940256099942544/3986624511',
  );

  /// Returns the official Google test [AdUnitId] for [format].
  static AdUnitId testForFormat(AdFormat format) {
    switch (format) {
      case AdFormat.banner:
      case AdFormat.inlineBanner:
      case AdFormat.fluidBanner:
        return testBanner;
      case AdFormat.interstitial:
        return testInterstitial;
      case AdFormat.rewarded:
        return testRewarded;
      case AdFormat.rewardedInterstitial:
        return testRewardedInterstitial;
      case AdFormat.appOpen:
        return testAppOpen;
      case AdFormat.native:
        return testNative;
    }
  }

  /// Resolves the unit ID for [platform] (defaults to [defaultTargetPlatform]).
  ///
  /// When [useTestIdsInDebug] is true in `kDebugMode` and [format] is provided,
  /// substitutes the official Google test unit ID automatically.
  String resolve({
    TargetPlatform? platform,
    bool useTestIdsInDebug = false,
    AdFormat? format,
  }) {
    final TargetPlatform resolvedPlatform = platform ?? defaultTargetPlatform;
    if (useTestIdsInDebug && kDebugMode && format != null) {
      return testForFormat(format).resolve(platform: resolvedPlatform);
    }
    if (resolvedPlatform == TargetPlatform.iOS) {
      return ios;
    }
    return android;
  }

  /// Returns true if the resolved ID for [platform] is an official Google test unit ID.
  bool isTestId({TargetPlatform? platform}) {
    return resolve(platform: platform).startsWith(_googleTestPublisherPrefix);
  }

  @override
  bool operator ==(Object other) {
    return other is AdUnitId && android == other.android && ios == other.ios;
  }

  @override
  int get hashCode => Object.hash(android, ios);

  @override
  String toString() => 'AdUnitId(android: $android, ios: $ios)';
}
