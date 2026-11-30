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

/// Metadata reported by declarative ad widgets to an enclosing [AdDebugOverlay].
@immutable
final class AdDebugBadgeInfo {
  const AdDebugBadgeInfo({
    required this.adUnitId,
    required this.format,
    required this.latency,
    this.responseInfo,
    this.sizeLabel,
    this.error,
  });

  final String adUnitId;
  final AdFormat format;
  final Duration latency;
  final ResponseInfo? responseInfo;
  final String? sizeLabel;
  final AdLoadException? error;

  String get badgeText {
    if (error != null) {
      return '${error!.reason.name} • ${latency.inMilliseconds}ms';
    }
    final String source =
        responseInfo?.loadedAdapterResponseInfo?.displayName ?? 'AdMob';
    final String size = sizeLabel != null ? ' • $sizeLabel' : '';
    return '$source • ${latency.inMilliseconds}ms$size';
  }
}

/// Flutter notification dispatched by inline ad widgets for [AdDebugOverlay].
final class AdDebugInfoNotification extends Notification {
  const AdDebugInfoNotification(this.info);

  final AdDebugBadgeInfo info;
}

/// Wraps any declarative inline ad widget to show a tappable diagnostics pill
/// in debug mode (zero visual overhead in release builds unless [forceEnable]
/// is set).
class AdDebugOverlay extends StatefulWidget {
  const AdDebugOverlay({
    super.key,
    required this.child,
    this.enabled = true,
    this.forceEnableInRelease = false,
  });

  final Widget child;
  final bool enabled;
  final bool forceEnableInRelease;

  @override
  State<AdDebugOverlay> createState() => _AdDebugOverlayState();
}

class _AdDebugOverlayState extends State<AdDebugOverlay> {
  AdDebugBadgeInfo? _info;

  bool get _isActive {
    if (!widget.enabled) return false;
    bool inDebug = false;
    assert(() {
      inDebug = true;
      return true;
    }());
    return inDebug || widget.forceEnableInRelease;
  }

  void _showWaterfallSheet(BuildContext context, AdDebugBadgeInfo info) {
    final MediationWaterfallReport? report =
        info.error?.waterfall ?? info.responseInfo?.toWaterfallReport();
    showModalBottomSheet<void>(
      context: context,
      showDragHandle: true,
      builder: (BuildContext ctx) {
        return Padding(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 24),
          child: SingleChildScrollView(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                Text(
                  'GMA Ad Inspector • ${info.format.name}',
                  style: Theme.of(ctx).textTheme.titleMedium,
                ),
                const SizedBox(height: 8),
                Text('Ad Unit: ${info.adUnitId}'),
                Text('Latency: ${info.latency.inMilliseconds} ms'),
                if (info.sizeLabel != null) Text('Size: ${info.sizeLabel}'),
                if (info.responseInfo?.responseId != null)
                  Text('Response ID: ${info.responseInfo!.responseId}'),
                if (info.error != null) ...<Widget>[
                  const SizedBox(height: 12),
                  Text(
                    info.error!.toDiagnosticReport(),
                    style: Theme.of(ctx).textTheme.bodySmall?.copyWith(
                          fontFamily: 'monospace',
                        ),
                  ),
                ],
                if (report != null && report.attempts.isNotEmpty) ...<Widget>[
                  const SizedBox(height: 12),
                  Text(
                    'Mediation Waterfall (${report.attempts.length} adapter(s))',
                    style: Theme.of(ctx).textTheme.titleSmall,
                  ),
                  const SizedBox(height: 6),
                  for (final AdapterResponseInfo a in report.attempts)
                    ListTile(
                      dense: true,
                      contentPadding: EdgeInsets.zero,
                      leading: Icon(
                        a.succeeded ? Icons.check_circle : Icons.error_outline,
                        color: a.succeeded ? Colors.green : Colors.orange,
                        size: 18,
                      ),
                      title: Text(a.displayName),
                      subtitle: Text(
                        a.error == null
                            ? 'Filled'
                            : 'Failed: ${a.error!.message} (code=${a.error!.code})',
                      ),
                      trailing: Text('${a.latencyMillis} ms'),
                    ),
                ],
              ],
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    if (!_isActive) {
      return widget.child;
    }

    return NotificationListener<AdDebugInfoNotification>(
      onNotification: (AdDebugInfoNotification n) {
        if (mounted) {
          setState(() {
            _info = n.info;
          });
        }
        return true;
      },
      child: Stack(
        clipBehavior: Clip.none,
        children: <Widget>[
          widget.child,
          if (_info != null)
            Positioned(
              top: 4,
              right: 4,
              child: GestureDetector(
                onTap: () => _showWaterfallSheet(context, _info!),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 8,
                    vertical: 3,
                  ),
                  decoration: BoxDecoration(
                    color: _info!.error != null
                        ? Colors.red.shade700.withAlpha(220)
                        : Colors.black87,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Text(
                    _info!.badgeText,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 10,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}
