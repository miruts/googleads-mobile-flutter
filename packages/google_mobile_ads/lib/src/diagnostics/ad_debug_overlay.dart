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
import 'package:flutter/material.dart';

import '../ad_containers.dart';
import 'ad_exceptions.dart';
import 'ad_format.dart';

/// Debug-only overlay badge displaying fill latency, winning adapter, and a tap-to-inspect sheet.
///
/// In release mode (`!kDebugMode`), renders [child] directly with zero overhead.
class AdDebugOverlay extends StatelessWidget {
  /// Creates an [AdDebugOverlay].
  const AdDebugOverlay({
    super.key,
    required this.child,
    required this.format,
    required this.adUnitId,
    this.enabled = true,
    this.latency,
    this.sizeLabel,
    this.responseInfo,
    this.error,
  });

  /// The underlying ad widget.
  final Widget child;

  /// Ad format displayed.
  final AdFormat format;

  /// Ad unit ID being inspected.
  final String adUnitId;

  /// Toggles the badge in debug mode.
  final bool enabled;

  /// Measured ad load latency.
  final Duration? latency;

  /// Optional rendered size label (e.g., `390x65`).
  final String? sizeLabel;

  /// Loaded ad [ResponseInfo], if available.
  final ResponseInfo? responseInfo;

  /// Normalized load error, if loading failed.
  final AdLoadException? error;

  @override
  Widget build(BuildContext context) {
    if (!kDebugMode || !enabled) {
      return child;
    }

    final MediationWaterfallReport? waterfall = error?.waterfall ??
        (responseInfo == null
            ? null
            : MediationWaterfallReport.fromResponseInfo(responseInfo));
    final String adapterLabel = error != null
        ? error!.reason.name
        : (waterfall?.winningAdapter?.displayName ?? format.name);
    final List<String> parts = <String>[
      adapterLabel,
      if (latency != null) '${latency!.inMilliseconds}ms',
      if (sizeLabel != null && sizeLabel!.isNotEmpty) sizeLabel!,
    ];

    return Stack(
      clipBehavior: Clip.none,
      children: <Widget>[
        child,
        Positioned(
          top: 4,
          right: 4,
          child: Semantics(
            button: true,
            label: 'Inspect ad diagnostics',
            child: GestureDetector(
              onTap: () => _showInspectorSheet(context, waterfall),
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                decoration: BoxDecoration(
                  color: error != null
                      ? Colors.red.shade800.withAlpha(220)
                      : Colors.black87,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: Colors.white24),
                ),
                child: Text(
                  parts.join(' • '),
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 10,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }

  void _showInspectorSheet(
    BuildContext context,
    MediationWaterfallReport? waterfall,
  ) {
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (BuildContext sheetContext) {
        return SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
            child: SingleChildScrollView(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  Text(
                    'Ad Diagnostics • ${format.name}',
                    style: Theme.of(sheetContext).textTheme.titleMedium,
                  ),
                  const SizedBox(height: 8),
                  Text('Ad Unit: $adUnitId'),
                  if (latency != null)
                    Text('Latency: ${latency!.inMilliseconds}ms'),
                  if (sizeLabel != null) Text('Size: $sizeLabel'),
                  if (error != null) ...<Widget>[
                    const SizedBox(height: 8),
                    SelectableText(
                      error!.toDiagnosticReport(),
                      style: const TextStyle(
                        fontFamily: 'monospace',
                        fontSize: 12,
                      ),
                    ),
                  ] else if (waterfall != null) ...<Widget>[
                    const SizedBox(height: 8),
                    SelectableText(
                      waterfall.toDiagnosticReport(),
                      style: const TextStyle(
                        fontFamily: 'monospace',
                        fontSize: 12,
                      ),
                    ),
                  ],
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}
