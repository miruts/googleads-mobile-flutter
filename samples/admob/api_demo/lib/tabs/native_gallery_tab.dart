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
import 'package:google_mobile_ads/google_mobile_ads.dart';

/// Gallery demonstrating all 6 cross-platform OMID-compliant Native Templates
/// with automatic `NativeAdStyle.fromTheme(context)` Light/Dark parity and
/// native-measured intrinsic heights.
class NativeGalleryTab extends StatelessWidget {
  const NativeGalleryTab({super.key});

  @override
  Widget build(BuildContext context) {
    final NativeAdStyle style = NativeAdStyle.fromTheme(
      context,
      borderRadius: BorderRadius.circular(16),
    );
    return ListView.separated(
      padding: const EdgeInsets.all(16),
      itemCount: NativeAdTemplate.values.length,
      separatorBuilder: (_, _) => const SizedBox(height: 20),
      itemBuilder: (BuildContext context, int index) {
        final NativeAdTemplate template = NativeAdTemplate.values[index];
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            Text(
              'NativeAdTemplate.${template.name}',
              style: Theme.of(context).textTheme.titleSmall,
            ),
            const SizedBox(height: 8),
            AdDebugOverlay(
              child: NativeTemplateAd(
                adUnitId: AdUnitId.testNative,
                template: template,
                style: style,
              ),
            ),
          ],
        );
      },
    );
  }
}
