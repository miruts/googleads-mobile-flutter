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

/// Google Ad Manager targeting options attached to a unified [AdRequest].
@immutable
final class AdManagerOptions {
  const AdManagerOptions({
    this.customTargeting = const <String, String>{},
    this.customTargetingLists = const <String, List<String>>{},
    this.publisherProvidedId,
    this.categoryExclusions = const <String>[],
  });

  final Map<String, String> customTargeting;
  final Map<String, List<String>> customTargetingLists;
  final String? publisherProvidedId;
  final List<String> categoryExclusions;

  bool get isEmpty =>
      customTargeting.isEmpty &&
      customTargetingLists.isEmpty &&
      publisherProvidedId == null &&
      categoryExclusions.isEmpty;
}

/// Network-specific mediation extras passed to a 3P mediation adapter.
@immutable
base class MediationExtras {
  const MediationExtras({
    this.androidClassName,
    this.iosClassName,
    this.extras = const <String, Object>{},
  });

  final String? androidClassName;
  final String? iosClassName;
  final Map<String, Object> extras;
}

/// Unified ad request supporting both AdMob and Google Ad Manager.
@immutable
final class AdRequest {
  const AdRequest({
    this.keywords = const <String>[],
    this.contentUrl,
    this.neighboringContentUrls = const <String>[],
    this.nonPersonalizedAds = false,
    this.adMobExtras = const <String, String>{},
    this.adManager,
    this.mediationExtras = const <MediationExtras>[],
    this.placementId,
  });

  final List<String> keywords;
  final String? contentUrl;
  final List<String> neighboringContentUrls;
  final bool nonPersonalizedAds;
  final Map<String, String> adMobExtras;
  final AdManagerOptions? adManager;
  final List<MediationExtras> mediationExtras;
  final int? placementId;

  bool get isAdManagerRequest => adManager != null && !adManager!.isEmpty;
}

/// Options for rewarded server-side verification (SSV) callbacks.
@immutable
final class ServerSideVerificationOptions {
  const ServerSideVerificationOptions({
    this.userId,
    this.customData,
  });

  final String? userId;
  final String? customData;
}
