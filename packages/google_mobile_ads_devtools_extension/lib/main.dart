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

import 'dart:async';
import 'dart:convert';

import 'package:devtools_extensions/devtools_extensions.dart';
import 'package:flutter/material.dart';

import 'src/inspector_view.dart';

void main() {
  runApp(const GoogleMobileAdsDevToolsExtension());
}

/// Root Flutter DevTools Extension for `google_mobile_ads`.
class GoogleMobileAdsDevToolsExtension extends StatelessWidget {
  const GoogleMobileAdsDevToolsExtension({super.key});

  @override
  Widget build(BuildContext context) {
    return const DevToolsExtension(
      child: _GoogleMobileAdsInspectorScreen(),
    );
  }
}

class _GoogleMobileAdsInspectorScreen extends StatefulWidget {
  const _GoogleMobileAdsInspectorScreen();

  @override
  State<_GoogleMobileAdsInspectorScreen> createState() =>
      _GoogleMobileAdsInspectorScreenState();
}

class _GoogleMobileAdsInspectorScreenState
    extends State<_GoogleMobileAdsInspectorScreen> {
  Map<String, dynamic> _snapshot = const <String, dynamic>{};
  String? _statusMessage;
  bool _loading = false;
  bool _autoRefresh = true;
  Timer? _pollTimer;

  @override
  void initState() {
    super.initState();
    unawaited(_refreshSnapshot());
    _startPolling();
  }

  @override
  void dispose() {
    _pollTimer?.cancel();
    super.dispose();
  }

  void _startPolling() {
    _pollTimer?.cancel();
    if (!_autoRefresh) {
      return;
    }
    _pollTimer = Timer.periodic(const Duration(seconds: 2), (_) {
      unawaited(_refreshSnapshot(silent: true));
    });
  }

  Future<void> _refreshSnapshot({bool silent = false}) async {
    if (!silent && mounted) {
      setState(() {
        _loading = true;
      });
    }
    try {
      final response = await serviceManager.callServiceExtensionOnMainIsolate(
        'ext.google_mobile_ads.getSnapshot',
      );
      if (!mounted) {
        return;
      }
      setState(() {
        _snapshot = Map<String, dynamic>.from(
          response.json ?? const <String, dynamic>{},
        );
        _statusMessage = null;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) {
        return;
      }
      setState(() {
        _statusMessage = 'Waiting for google_mobile_ads VM extension: $e';
        _loading = false;
      });
    }
  }

  Future<void> _resetConsent() async {
    try {
      await serviceManager.callServiceExtensionOnMainIsolate(
        'ext.google_mobile_ads.resetConsent',
      );
      extensionManager.showNotification('UMP consent state reset.');
      await _refreshSnapshot();
    } catch (e) {
      extensionManager.showNotification('Failed to reset consent: $e');
    }
  }

  Future<void> _openAdInspector() async {
    try {
      final response = await serviceManager.callServiceExtensionOnMainIsolate(
        'ext.google_mobile_ads.openAdInspector',
      );
      final Map<String, dynamic> data = Map<String, dynamic>.from(
        response.json ?? const <String, dynamic>{},
      );
      if (data['ok'] == true) {
        extensionManager.showNotification('Ad Inspector closed.');
      } else {
        extensionManager.showNotification(
          'Ad Inspector error: ${data['errorMessage'] ?? 'unknown'}',
        );
      }
    } catch (e) {
      extensionManager.showNotification('Failed to open Ad Inspector: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    return GoogleMobileAdsInspectorView(
      snapshot: _snapshot,
      statusMessage: _statusMessage,
      loading: _loading,
      autoRefresh: _autoRefresh,
      onToggleAutoRefresh: (bool value) {
        setState(() {
          _autoRefresh = value;
        });
        _startPolling();
      },
      onRefresh: _refreshSnapshot,
      onCopySnapshot: () {
        extensionManager.copyToClipboard(
          const JsonEncoder.withIndent('  ').convert(_snapshot),
          successMessage: 'Copied GMA snapshot JSON to clipboard.',
        );
      },
      onResetConsent: _resetConsent,
      onOpenAdInspector: _openAdInspector,
    );
  }
}
