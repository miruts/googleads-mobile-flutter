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

/// Global presentation mutex preventing overlapping full-screen ads or
/// App Open auto-shows while another full-screen ad or UMP form is visible.
class FullScreenPresentationGuard {
  FullScreenPresentationGuard._();

  static final FullScreenPresentationGuard instance =
      FullScreenPresentationGuard._();

  int _activeCount = 0;

  bool get isPresenting => _activeCount > 0;

  Future<T> runExclusive<T>(Future<T> Function() action) async {
    _activeCount++;
    try {
      return await action();
    } finally {
      _activeCount = _activeCount > 0 ? _activeCount - 1 : 0;
    }
  }

  void reset() {
    _activeCount = 0;
  }
}
