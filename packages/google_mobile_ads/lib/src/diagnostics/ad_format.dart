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

/// Canonical ad format identifiers used across diagnostics and declarative APIs.
enum AdFormat {
  /// Standard or anchored adaptive banner ad.
  banner,

  /// Inline adaptive banner ad.
  inlineBanner,

  /// Fluid Ad Manager banner ad.
  fluidBanner,

  /// Full-screen interstitial ad.
  interstitial,

  /// Full-screen rewarded ad.
  rewarded,

  /// Full-screen rewarded interstitial ad.
  rewardedInterstitial,

  /// Full-screen app open ad.
  appOpen,

  /// Native ad (template or custom factory).
  native,
}
