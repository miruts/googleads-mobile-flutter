// Copyright 2023 Google LLC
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

/// Template types for [NativeTemplateStyle].
enum TemplateType {
  /// Legacy small template layout.
  small,

  /// Legacy medium template layout.
  medium,

  /// Compact single-row layout suited for news and chat lists.
  compactRow,

  /// Social/commerce feed card with top media, header, body, and full-width CTA.
  cardMediaTop,

  /// Editorial feed card with header, body, bottom media, and full-width CTA.
  cardMediaBottom,

  /// Horizontal split tile with left media and right text/CTA stack.
  horizontalSplit,

  /// Video-first spotlight card with compact footer and CTA.
  videoSpotlight,

  /// Slim native banner strip suited for inline separators.
  bannerStrip,
}

/// Alias for [TemplateType] for ergonomic declarative usage.
typedef NativeAdTemplate = TemplateType;
