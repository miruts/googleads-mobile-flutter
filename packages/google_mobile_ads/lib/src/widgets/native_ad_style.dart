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

import 'package:flutter/material.dart';
import 'package:google_mobile_ads_platform_interface/google_mobile_ads_platform_interface.dart';

/// Call-to-action button styling for [NativeTemplateAd].
@immutable
final class NativeCtaStyle {
  const NativeCtaStyle({
    this.backgroundColor,
    this.textColor,
    this.fontSize = 14,
    this.cornerRadius = 12,
  });

  const NativeCtaStyle.pill({
    Color? backgroundColor,
    Color? textColor,
    double fontSize = 14,
  }) : this(
          backgroundColor: backgroundColor,
          textColor: textColor,
          fontSize: fontSize,
          cornerRadius: 24,
        );

  final Color? backgroundColor;
  final Color? textColor;
  final double fontSize;
  final double cornerRadius;
}

/// Material-aware styling tokens applied identically to Android Decagon
/// `NativeAdView` and iOS Nonagon `NativeAdView`.
@immutable
final class NativeAdStyle {
  const NativeAdStyle({
    this.backgroundColor,
    this.borderColor,
    this.borderWidth = 1,
    this.borderRadius = const BorderRadius.all(Radius.circular(12)),
    this.padding = 12,
    this.headlineColor,
    this.headlineFontSize = 16,
    this.bodyColor,
    this.bodyFontSize = 13,
    this.secondaryColor,
    this.secondaryFontSize = 12,
    this.ctaStyle = const NativeCtaStyle.pill(),
    this.badgeBackgroundColor,
    this.badgeTextColor,
    this.isDarkMode = false,
  });

  /// Automatically inherits colors, dark mode, and typography from `Theme.of(context)`.
  factory NativeAdStyle.fromTheme(
    BuildContext context, {
    BorderRadius? borderRadius,
    double? borderWidth,
    double? padding,
    NativeCtaStyle? ctaStyle,
  }) {
    final ThemeData theme = Theme.of(context);
    final ColorScheme scheme = theme.colorScheme;
    final bool dark = theme.brightness == Brightness.dark;
    return NativeAdStyle(
      backgroundColor: scheme.surfaceContainerLow,
      borderColor: scheme.outlineVariant,
      borderWidth: borderWidth ?? 1,
      borderRadius: borderRadius ?? const BorderRadius.all(Radius.circular(16)),
      padding: padding ?? 12,
      headlineColor: scheme.onSurface,
      headlineFontSize: theme.textTheme.titleSmall?.fontSize ?? 16,
      bodyColor: scheme.onSurfaceVariant,
      bodyFontSize: theme.textTheme.bodySmall?.fontSize ?? 13,
      secondaryColor: scheme.onSurfaceVariant,
      secondaryFontSize: 12,
      ctaStyle: ctaStyle ??
          NativeCtaStyle.pill(
            backgroundColor: scheme.primary,
            textColor: scheme.onPrimary,
          ),
      badgeBackgroundColor: scheme.secondaryContainer,
      badgeTextColor: scheme.onSecondaryContainer,
      isDarkMode: dark,
    );
  }

  final Color? backgroundColor;
  final Color? borderColor;
  final double borderWidth;
  final BorderRadius borderRadius;
  final double padding;
  final Color? headlineColor;
  final double headlineFontSize;
  final Color? bodyColor;
  final double bodyFontSize;
  final Color? secondaryColor;
  final double secondaryFontSize;
  final NativeCtaStyle ctaStyle;
  final Color? badgeBackgroundColor;
  final Color? badgeTextColor;
  final bool isDarkMode;

  NativeAdStyleData toPlatformData() => NativeAdStyleData(
        backgroundColorArgb: backgroundColor?.toARGB32(),
        borderColorArgb: borderColor?.toARGB32(),
        borderWidth: borderWidth,
        cornerRadius: borderRadius.topLeft.x,
        padding: padding,
        headlineColorArgb: headlineColor?.toARGB32(),
        headlineFontSize: headlineFontSize,
        bodyColorArgb: bodyColor?.toARGB32(),
        bodyFontSize: bodyFontSize,
        secondaryColorArgb: secondaryColor?.toARGB32(),
        secondaryFontSize: secondaryFontSize,
        ctaBackgroundColorArgb: ctaStyle.backgroundColor?.toARGB32(),
        ctaTextColorArgb: ctaStyle.textColor?.toARGB32(),
        ctaFontSize: ctaStyle.fontSize,
        ctaCornerRadius: ctaStyle.cornerRadius,
        badgeBackgroundColorArgb: badgeBackgroundColor?.toARGB32(),
        badgeTextColorArgb: badgeTextColor?.toARGB32(),
        isDarkMode: isDarkMode,
      );
}
