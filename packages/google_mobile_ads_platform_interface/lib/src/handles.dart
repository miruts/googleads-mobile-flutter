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

import 'package:flutter/widgets.dart';

import 'types/ad_format.dart';
import 'types/ad_request.dart';
import 'types/ad_size.dart';
import 'types/ad_value.dart';
import 'types/diagnostics.dart';
import 'types/response_info.dart';

/// Base handle for a platform-backed loaded ad instance.
abstract class AdHandle {
  String get instanceId;
  String get adUnitId;
  AdFormat get format;
  ResponseInfo? get responseInfo;
  bool get isDisposed;
  Stream<AdLifecycleEvent> get events;

  Future<void> dispose();
}

/// Platform-backed banner ad handle capable of building its native view widget.
abstract class BannerAdHandle extends AdHandle {
  @override
  AdFormat get format => AdFormat.banner;

  AdSize get size;
  bool get isCollapsible;

  /// Builds the platform view widget embedding the native banner view.
  Widget buildPlatformView(BuildContext context, {Key? key});
}

/// Platform-backed native ad handle rendered inside a native `NativeAdView`
/// (Decagon Android) or `GADNativeAdView` (Nonagon iOS).
abstract class NativeAdHandle extends AdHandle {
  @override
  AdFormat get format => AdFormat.native;

  /// Intrinsic logical height reported by native layout measurement.
  double? get intrinsicHeight;

  /// Measures the native view height for the given logical [width].
  Future<double?> measureHeight(double width);

  /// Builds the platform view widget embedding the native `NativeAdView`.
  Widget buildPlatformView(BuildContext context, {Key? key});
}

/// Platform-backed full-screen ad handle (Interstitial, Rewarded,
/// RewardedInterstitial, or AppOpen).
abstract class FullScreenAdHandle extends AdHandle {
  /// Pre-show reward item for rewarded / rewarded interstitial formats.
  RewardItem? get rewardItem;

  Future<void> setImmersiveMode(bool enabled);

  Future<void> setServerSideVerificationOptions(
    ServerSideVerificationOptions options,
  );

  /// Presents the full-screen ad. Lifecycle events stream via [events].
  Future<void> show();
}
