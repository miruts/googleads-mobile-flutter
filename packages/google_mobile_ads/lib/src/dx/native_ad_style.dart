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

import '../nativetemplates/native_template_font_style.dart';
import '../nativetemplates/native_template_style.dart';
import '../nativetemplates/native_template_text_style.dart';
import '../nativetemplates/template_type.dart';

/// Call-to-action button corner style presets for [NativeAdStyle.fromTheme].
@immutable
class NativeCtaStyle {
  /// Creates a [NativeCtaStyle] with an explicit corner [cornerRadius].
  const NativeCtaStyle.rounded(this.cornerRadius);

  /// Pill-shaped CTA button preset.
  const NativeCtaStyle.pill() : cornerRadius = 22.0;

  /// Square CTA button preset.
  const NativeCtaStyle.rectangle() : cornerRadius = 0.0;

  /// Corner radius in logical pixels / dp.
  final double cornerRadius;
}

/// Material 3 theme bridge for building cross-platform [NativeTemplateStyle] instances.
abstract final class NativeAdStyle {
  /// Creates a [NativeTemplateStyle] derived from `Theme.of(context)` (Light & Dark aware).
  static NativeTemplateStyle fromTheme(
    BuildContext context, {
    TemplateType template = TemplateType.cardMediaTop,
    BorderRadius? borderRadius,
    NativeCtaStyle? ctaStyle,
    Color? backgroundColor,
    Color? ctaBackgroundColor,
    Color? ctaTextColor,
  }) {
    final ThemeData theme = Theme.of(context);
    final ColorScheme scheme = theme.colorScheme;
    final TextTheme text = theme.textTheme;
    final double radius =
        borderRadius?.topLeft.x ?? ctaStyle?.cornerRadius ?? 12.0;

    return NativeTemplateStyle(
      templateType: template,
      mainBackgroundColor: backgroundColor ?? scheme.surfaceContainerLow,
      cornerRadius: radius,
      callToActionTextStyle: NativeTemplateTextStyle(
        textColor: ctaTextColor ?? scheme.onPrimary,
        backgroundColor: ctaBackgroundColor ?? scheme.primary,
        style: NativeTemplateFontStyle.bold,
        size: text.labelLarge?.fontSize ?? 14.0,
      ),
      primaryTextStyle: NativeTemplateTextStyle(
        textColor: scheme.onSurface,
        style: NativeTemplateFontStyle.bold,
        size: text.titleMedium?.fontSize ?? 15.0,
      ),
      secondaryTextStyle: NativeTemplateTextStyle(
        textColor: scheme.onSurfaceVariant,
        style: NativeTemplateFontStyle.normal,
        size: text.bodySmall?.fontSize ?? 12.0,
      ),
      tertiaryTextStyle: NativeTemplateTextStyle(
        textColor: scheme.onSurfaceVariant,
        style: NativeTemplateFontStyle.normal,
        size: text.bodyMedium?.fontSize ?? 13.0,
      ),
    );
  }
}
