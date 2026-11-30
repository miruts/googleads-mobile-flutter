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

/// Global coordinator preventing overlapping full-screen ads or UMP consent forms.
abstract final class FullScreenAdMutex {
  static bool _isPresenting = false;
  static bool _isConsentFormOpen = false;

  /// True while any full-screen ad or UMP consent form is actively presented.
  static bool get isBusy => _isPresenting || _isConsentFormOpen;

  /// True while a full-screen ad is actively presented.
  static bool get isPresentingAd => _isPresenting;

  /// True while a UMP consent form is open.
  static bool get isConsentFormOpen => _isConsentFormOpen;

  /// Attempts to acquire the full-screen ad presentation lock.
  static bool tryAcquireAd() {
    if (isBusy) {
      return false;
    }
    _isPresenting = true;
    return true;
  }

  /// Releases the full-screen ad presentation lock.
  static void releaseAd() {
    _isPresenting = false;
  }

  /// Marks whether a UMP consent form is currently open.
  static void setConsentFormOpen(bool open) {
    _isConsentFormOpen = open;
  }

  /// Resets mutex state for testing.
  @visibleForTesting
  static void reset() {
    _isPresenting = false;
    _isConsentFormOpen = false;
  }
}
