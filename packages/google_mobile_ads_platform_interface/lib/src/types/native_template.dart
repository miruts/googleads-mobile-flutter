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

import 'package:meta/meta.dart';

/// Six OMID-compliant cross-platform native ad layouts rendered inside genuine
/// Decagon `NativeAdView` (Android) and Nonagon `NativeAdView` (iOS).
enum NativeAdTemplate {
  compactRow,
  cardMediaTop,
  cardMediaBottom,
  horizontalSplit,
  videoSpotlight,
  bannerStrip,
}

/// AdChoices overlay corner placement.
enum AdChoicesPlacement {
  topRight,
  topLeft,
  bottomRight,
  bottomLeft,
}

/// Preferred aspect ratio for native media assets.
enum NativeMediaAspectRatio {
  unknown,
  any,
  landscape,
  portrait,
  square,
}

/// Video playback preferences for native ads.
@immutable
final class NativeVideoOptions {
  const NativeVideoOptions({
    this.startMuted = true,
    this.customControlsRequested = false,
    this.clickToExpandRequested = false,
  });

  final bool startMuted;
  final bool customControlsRequested;
  final bool clickToExpandRequested;
}

/// Request options passed directly to Decagon `NativeAdRequest.Builder` and
/// Nonagon `NativeAdViewAdOptions` / `NativeAdMediaAdLoaderOptions`.
@immutable
final class NativeAdOptions {
  const NativeAdOptions({
    this.adChoicesPlacement = AdChoicesPlacement.topRight,
    this.mediaAspectRatio = NativeMediaAspectRatio.any,
    this.videoOptions = const NativeVideoOptions(),
    this.disableImageDownloading = false,
  });

  final AdChoicesPlacement adChoicesPlacement;
  final NativeMediaAspectRatio mediaAspectRatio;
  final NativeVideoOptions videoOptions;
  final bool disableImageDownloading;
}

/// Platform-serializable styling tokens for [NativeAdTemplate].
@immutable
final class NativeAdStyleData {
  const NativeAdStyleData({
    this.backgroundColorArgb,
    this.borderColorArgb,
    this.borderWidth = 0,
    this.cornerRadius = 12,
    this.padding = 12,
    this.headlineColorArgb,
    this.headlineFontSize = 16,
    this.bodyColorArgb,
    this.bodyFontSize = 13,
    this.secondaryColorArgb,
    this.secondaryFontSize = 12,
    this.ctaBackgroundColorArgb,
    this.ctaTextColorArgb,
    this.ctaFontSize = 14,
    this.ctaCornerRadius = 20,
    this.badgeBackgroundColorArgb,
    this.badgeTextColorArgb,
    this.isDarkMode = false,
  });

  final int? backgroundColorArgb;
  final int? borderColorArgb;
  final double borderWidth;
  final double cornerRadius;
  final double padding;
  final int? headlineColorArgb;
  final double headlineFontSize;
  final int? bodyColorArgb;
  final double bodyFontSize;
  final int? secondaryColorArgb;
  final double secondaryFontSize;
  final int? ctaBackgroundColorArgb;
  final int? ctaTextColorArgb;
  final double ctaFontSize;
  final double ctaCornerRadius;
  final int? badgeBackgroundColorArgb;
  final int? badgeTextColorArgb;
  final bool isDarkMode;
}
