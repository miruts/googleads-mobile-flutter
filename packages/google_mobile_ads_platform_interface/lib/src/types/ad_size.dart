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

import 'ad_format.dart';

/// Sizing strategy backing an [AdSize].
enum AdSizeType {
  standard,
  largeAnchoredAdaptive,
  inlineAdaptive,
  fluid,
}

/// Banner ad dimensions with adaptive metadata preserved across platform calls.
@immutable
final class AdSize {
  const AdSize({
    required this.width,
    required this.height,
    this.type = AdSizeType.standard,
    this.orientation = AdOrientation.current,
    this.maxHeight,
  });

  const AdSize.standard({
    required int width,
    required int height,
  }) : this(width: width, height: height, type: AdSizeType.standard);

  const AdSize.largeAnchoredAdaptive({
    required int width,
    required int height,
    AdOrientation orientation = AdOrientation.current,
  }) : this(
          width: width,
          height: height,
          type: AdSizeType.largeAnchoredAdaptive,
          orientation: orientation,
        );

  const AdSize.inlineAdaptive({
    required int width,
    int height = 0,
    AdOrientation orientation = AdOrientation.current,
    int? maxHeight,
  }) : this(
          width: width,
          height: height,
          type: AdSizeType.inlineAdaptive,
          orientation: orientation,
          maxHeight: maxHeight,
        );

  static const AdSize banner = AdSize.standard(width: 320, height: 50);
  static const AdSize largeBanner = AdSize.standard(width: 320, height: 100);
  static const AdSize mediumRectangle =
      AdSize.standard(width: 300, height: 250);
  static const AdSize fullBanner = AdSize.standard(width: 468, height: 60);
  static const AdSize leaderboard = AdSize.standard(width: 728, height: 90);
  static const AdSize fluid = AdSize(
    width: -3,
    height: -4,
    type: AdSizeType.fluid,
  );

  final int width;
  final int height;
  final AdSizeType type;
  final AdOrientation orientation;
  final int? maxHeight;

  bool get isFluid => type == AdSizeType.fluid;

  @override
  bool operator ==(Object other) {
    return other is AdSize &&
        other.width == width &&
        other.height == height &&
        other.type == type &&
        other.orientation == orientation &&
        other.maxHeight == maxHeight;
  }

  @override
  int get hashCode => Object.hash(width, height, type, orientation, maxHeight);

  @override
  String toString() => 'AdSize($width×$height, ${type.name})';
}
