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

package io.flutter.plugins.googlemobileads

import android.os.Handler
import android.os.Looper

internal object Constants {
  const val PLUGIN_VERSION = "10.0.0"
  const val REQUEST_AGENT = "Flutter-GMA-$PLUGIN_VERSION"
  const val PLATFORM_VIEW_TYPE = "plugins.flutter.io/google_mobile_ads_v10/ad_view"
  const val APPLICATION_ID_KEY = "com.google.android.gms.ads.APPLICATION_ID"
  const val DECAGON_DOMAIN = "com.google.android.libraries.ads.mobile.sdk"
  const val UMP_DOMAIN = "com.google.android.ump"
}

/**
 * Main-thread readiness gate for Decagon's background `MobileAds.initialize()` call.
 *
 * Queues SDK-touching calls made while initialization is in flight and drains
 * them on the main thread as soon as `MobileAds.initialize()` returns.
 */
internal class SdkReadyGate(
  private val runOnMain: (() -> Unit) -> Unit = { block ->
    if (Looper.myLooper() == Looper.getMainLooper()) {
      block()
    } else {
      Handler(Looper.getMainLooper()).post(block)
    }
  },
) {
  private val lock = Any()
  private var state: State = State.NOT_STARTED
  private var failureMessage: String? = null
  private val pendingActions = mutableListOf<PendingAction>()

  private enum class State {
    NOT_STARTED,
    INITIALIZING,
    READY,
    FAILED,
  }

  private data class PendingAction(
    val onReady: () -> Unit,
    val onFailure: (String) -> Unit,
  )

  fun markInitializing() {
    synchronized(lock) {
      if (state == State.NOT_STARTED || state == State.FAILED) {
        state = State.INITIALIZING
        failureMessage = null
      }
    }
  }

  fun markReady() {
    val actionsToRun: List<PendingAction>
    synchronized(lock) {
      state = State.READY
      failureMessage = null
      actionsToRun = pendingActions.toList()
      pendingActions.clear()
    }
    if (actionsToRun.isNotEmpty()) {
      runOnMain {
        actionsToRun.forEach { it.onReady() }
      }
    }
  }

  fun markFailed(reason: String) {
    val actionsToFail: List<PendingAction>
    synchronized(lock) {
      state = State.FAILED
      failureMessage = reason
      actionsToFail = pendingActions.toList()
      pendingActions.clear()
    }
    if (actionsToFail.isNotEmpty()) {
      runOnMain {
        actionsToFail.forEach { it.onFailure(reason) }
      }
    }
  }

  val isReady: Boolean
    get() = synchronized(lock) { state == State.READY }

  fun runWhenReady(
    onReady: () -> Unit,
    onFailure: (String) -> Unit = {},
  ) {
    val immediateAction: (() -> Unit)?
    synchronized(lock) {
      immediateAction = when (state) {
        State.READY, State.NOT_STARTED -> onReady
        State.FAILED -> {
          val reason = failureMessage ?: "Google Mobile Ads SDK initialization failed."
          { onFailure(reason) }
        }
        State.INITIALIZING -> {
          pendingActions.add(PendingAction(onReady, onFailure))
          null
        }
      }
    }
    if (immediateAction != null) {
      runOnMain(immediateAction)
    }
  }
}
