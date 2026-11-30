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
import 'dart:developer' as developer;

import 'package:flutter/foundation.dart';

import '../ad_inspector_containers.dart';
import '../ad_instance_manager.dart';
import '../ump/consent_information.dart';
import 'ad_diagnostics.dart';

/// Registers `kDebugMode`-only VM service extensions consumed by the DevTools extension.
abstract final class AdVmServiceExtensions {
  static bool _registered = false;

  /// Registers VM service extensions when running in debug mode.
  static void registerIfDebug() {
    if (!kDebugMode || _registered) {
      return;
    }
    _registered = true;
    try {
      developer.registerExtension('ext.google_mobile_ads.getSnapshot', (
        String method,
        Map<String, String> parameters,
      ) async {
        final Map<String, Object?> snapshot = buildCurrentSnapshot();
        return developer.ServiceExtensionResponse.result(jsonEncode(snapshot));
      });

      developer.registerExtension('ext.google_mobile_ads.resetConsent', (
        String method,
        Map<String, String> parameters,
      ) async {
        try {
          await ConsentInformation.instance.reset();
          final ConsentStatus status =
              await ConsentInformation.instance.getConsentStatus();
          final bool canRequest =
              await ConsentInformation.instance.canRequestAds();
          final PrivacyOptionsRequirementStatus privacy =
              await ConsentInformation.instance
                  .getPrivacyOptionsRequirementStatus();
          AdDiagnostics.instance.record(
            AdConsentUpdatedEvent(
              consentStatus: status,
              canRequestAds: canRequest,
              privacyOptionsStatus: privacy,
            ),
          );
          return developer.ServiceExtensionResponse.result(
            jsonEncode(<String, Object?>{'ok': true}),
          );
        } catch (e) {
          return developer.ServiceExtensionResponse.error(
            developer.ServiceExtensionResponse.extensionError,
            e.toString(),
          );
        }
      });

      developer.registerExtension('ext.google_mobile_ads.openAdInspector', (
        String method,
        Map<String, String> parameters,
      ) async {
        final Completer<AdInspectorError?> completer =
            Completer<AdInspectorError?>();
        instanceManager.openAdInspector((AdInspectorError? error) {
          if (!completer.isCompleted) {
            completer.complete(error);
          }
        });
        final AdInspectorError? error = await completer.future;
        return developer.ServiceExtensionResponse.result(
          jsonEncode(<String, Object?>{
            'ok': error == null,
            'errorCode': error?.code,
            'errorMessage': error?.message,
          }),
        );
      });
    } catch (_) {
      // Ignore duplicate registration across test isolates.
    }
  }

  /// Builds the live diagnostics snapshot returned by `ext.google_mobile_ads.getSnapshot`.
  static Map<String, Object?> buildCurrentSnapshot() {
    return AdDiagnostics.instance.buildSnapshot(
      activeAds: instanceManager.getActiveAdsSnapshot(),
    );
  }
}
