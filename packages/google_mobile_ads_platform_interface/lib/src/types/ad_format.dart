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

/// Supported Google Mobile Ads formats.
enum AdFormat {
  banner,
  interstitial,
  rewarded,
  rewardedInterstitial,
  appOpen,
  native,
}

/// Full-screen ad formats with 1:1 native preloader parity across Decagon
/// Android and Nonagon iOS.
enum PreloadableAdFormat {
  interstitial(AdFormat.interstitial),
  rewarded(AdFormat.rewarded),
  rewardedInterstitial(AdFormat.rewardedInterstitial),
  appOpen(AdFormat.appOpen);

  const PreloadableAdFormat(this.adFormat);

  final AdFormat adFormat;
}

/// Device orientation for adaptive banner sizing.
enum AdOrientation {
  current,
  portrait,
  landscape,
}
