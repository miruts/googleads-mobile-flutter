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
import 'package:google_mobile_ads_platform_interface/google_mobile_ads_platform_interface.dart';

/// Platform-aware ad unit identifier with built-in Google test unit IDs.
@immutable
final class AdUnitId {
  const AdUnitId.platform({
    required this.android,
    required this.ios,
  });

  const AdUnitId.fixed(String value)
      : android = value,
        ios = value;

  final String android;
  final String ios;

  static const AdUnitId testBanner = AdUnitId.platform(
    android: 'ca-app-pub-3940256099942544/9214589741',
    ios: 'ca-app-pub-3940256099942544/2435281174',
  );

  static const AdUnitId testInterstitial = AdUnitId.platform(
    android: 'ca-app-pub-3940256099942544/1033173712',
    ios: 'ca-app-pub-3940256099942544/4411468910',
  );

  static const AdUnitId testRewarded = AdUnitId.platform(
    android: 'ca-app-pub-3940256099942544/5224354917',
    ios: 'ca-app-pub-3940256099942544/1712485313',
  );

  static const AdUnitId testRewardedInterstitial = AdUnitId.platform(
    android: 'ca-app-pub-3940256099942544/5354046379',
    ios: 'ca-app-pub-3940256099942544/6978759866',
  );

  static const AdUnitId testAppOpen = AdUnitId.platform(
    android: 'ca-app-pub-3940256099942544/9257395921',
    ios: 'ca-app-pub-3940256099942544/5575463023',
  );

  static const AdUnitId testNative = AdUnitId.platform(
    android: 'ca-app-pub-3940256099942544/2247696110',
    ios: 'ca-app-pub-3940256099942544/3986624511',
  );

  static AdUnitId testForFormat(AdFormat format) => switch (format) {
        AdFormat.banner => testBanner,
        AdFormat.interstitial => testInterstitial,
        AdFormat.rewarded => testRewarded,
        AdFormat.rewardedInterstitial => testRewardedInterstitial,
        AdFormat.appOpen => testAppOpen,
        AdFormat.native => testNative,
      };

  /// Resolves the platform-specific ad unit ID string.
  String resolve({
    bool useTestIdsInDebug = false,
    AdFormat? format,
    TargetPlatform? platformOverride,
  }) {
    final TargetPlatform platform = platformOverride ?? defaultTargetPlatform;
    final AdUnitId effective =
        (kDebugMode && useTestIdsInDebug && format != null)
            ? testForFormat(format)
            : this;
    return switch (platform) {
      TargetPlatform.iOS || TargetPlatform.macOS => effective.ios,
      _ => effective.android,
    };
  }

  /// Whether this ID belongs to Google's official sample publisher account.
  bool get isGoogleTestId =>
      android.startsWith('ca-app-pub-3940256099942544/') &&
      ios.startsWith('ca-app-pub-3940256099942544/');

  @override
  bool operator ==(Object other) =>
      other is AdUnitId && other.android == android && other.ios == ios;

  @override
  int get hashCode => Object.hash(android, ios);

  @override
  String toString() => 'AdUnitId(android: $android, ios: $ios)';
}
