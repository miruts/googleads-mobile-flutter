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

/// Showcases all 6 new responsive cross-platform native templates with auto Light/Dark theming.
class NativeTemplatePage extends StatefulWidget {
  const NativeTemplatePage({
    super.key,
    required this.isDarkMode,
    required this.onToggleTheme,
  });

  final bool isDarkMode;
  final VoidCallback onToggleTheme;

  @override
  State<NativeTemplatePage> createState() => _NativeTemplatePageState();
}

class _NativeTemplatePageState extends State<NativeTemplatePage> {
  static const List<TemplateType> _responsiveTemplates = <TemplateType>[
    TemplateType.compactRow,
    TemplateType.cardMediaTop,
    TemplateType.cardMediaBottom,
    TemplateType.horizontalSplit,
    TemplateType.videoSpotlight,
    TemplateType.bannerStrip,
  ];

  TemplateType _selected = TemplateType.cardMediaTop;
  bool _showOverlay = true;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Native Templates (6)'),
        actions: <Widget>[
          IconButton(
            tooltip: 'Toggle Light/Dark Theme',
            onPressed: widget.onToggleTheme,
            icon: Icon(widget.isDarkMode ? Icons.light_mode : Icons.dark_mode),
          ),
          IconButton(
            tooltip: 'Toggle Debug Overlay',
            onPressed: () => setState(() => _showOverlay = !_showOverlay),
            icon: Icon(
              _showOverlay ? Icons.bug_report : Icons.bug_report_outlined,
            ),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: <Widget>[
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: _responsiveTemplates
                .map(
                  (TemplateType t) => ChoiceChip(
                    label: Text(t.name),
                    selected: _selected == t,
                    onSelected: (_) => setState(() => _selected = t),
                  ),
                )
                .toList(),
          ),
          const SizedBox(height: 16),
          NativeTemplateAdWidget(
            adUnitId: AdUnitId.testNative,
            template: _selected,
            borderRadius: BorderRadius.circular(16),
            showDebugOverlay: _showOverlay,
          ),
        ],
      ),
    );
  }
}
