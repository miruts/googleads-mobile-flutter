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

import 'package:flutter/foundation.dart';

import '../ad_containers.dart';
import '../app_background_event_notifier.dart';
import '../diagnostics/ad_diagnostics.dart';
import '../diagnostics/ad_exceptions.dart';
import '../diagnostics/ad_format.dart';
import '../dx/ad_results.dart';
import '../dx/async_ad_extensions.dart';
import 'fullscreen_ad_mutex.dart';

/// Behavior when `placement.show()` is called while the native preloader buffer is empty.
enum EmptyBufferBehavior {
  /// Immediately return `AdNotAvailable` without blocking user flow (default).
  skip,

  /// Wait briefly for the native preloader to emit a preloaded ad up to `waitTimeout`.
  waitUpTo,

  /// Fall back to a single on-demand ad load if the buffer is empty.
  loadOnDemand,
}

/// High-level readiness state for a preloader-backed [AdPlacement].
enum PlacementStatus {
  /// Placement has not been started yet.
  idle,

  /// Native preloader is warming up its buffer.
  warmingUp,

  /// At least one ad is buffered and ready for instant presentation.
  ready,

  /// Buffer is empty and the last preload attempt failed or exhausted.
  exhausted,

  /// Placement has been disposed.
  disposed,
}

/// Immutable UI-observable snapshot emitted by [AdPlacement].
@immutable
class PlacementState {
  /// Creates a [PlacementState].
  const PlacementState({
    required this.status,
    required this.availableCount,
    required this.bufferSize,
    this.peekResponseInfo,
    this.peekReward,
    this.lastError,
  });

  /// Initial idle state before `start()` is called.
  const PlacementState.idle({required int bufferSize})
    : this(
        status: PlacementStatus.idle,
        availableCount: 0,
        bufferSize: bufferSize,
      );

  /// Current readiness status.
  final PlacementStatus status;

  /// Number of buffered ads currently ready to show.
  final int availableCount;

  /// Configured native preloader buffer capacity.
  final int bufferSize;

  /// Peeked [ResponseInfo] of the next buffered ad, if available.
  final ResponseInfo? peekResponseInfo;

  /// Last known pre-show [RewardItem] for rewarded placements, if available.
  final RewardItem? peekReward;

  /// Most recent normalized load/preload error, if any.
  final AdLoadException? lastError;

  /// True when at least one ad is ready to present immediately.
  bool get isReady => status == PlacementStatus.ready && availableCount > 0;

  /// True while the placement is warming up its initial buffer.
  bool get isWarmingUp => status == PlacementStatus.warmingUp;

  /// Returns a copy with selectively updated fields.
  PlacementState copyWith({
    PlacementStatus? status,
    int? availableCount,
    int? bufferSize,
    ResponseInfo? peekResponseInfo,
    bool clearPeekResponseInfo = false,
    RewardItem? peekReward,
    AdLoadException? lastError,
    bool clearLastError = false,
  }) {
    return PlacementState(
      status: status ?? this.status,
      availableCount: availableCount ?? this.availableCount,
      bufferSize: bufferSize ?? this.bufferSize,
      peekResponseInfo: clearPeekResponseInfo
          ? null
          : (peekResponseInfo ?? this.peekResponseInfo),
      peekReward: peekReward ?? this.peekReward,
      lastError: clearLastError ? null : (lastError ?? this.lastError),
    );
  }
}

/// Base class for typed, native-preloader-backed full-screen ad placements.
abstract class AdPlacement<T extends PreloadableAd>
    implements ValueListenable<PlacementState> {
  /// Creates an [AdPlacement].
  AdPlacement({
    required this.adUnitId,
    required this.format,
    String? preloadId,
    this.request = const AdRequest(),
    this.bufferSize = 2,
    this.useTestIdsInDebug = false,
  }) : preloadId = preloadId ?? '${format.name}_${_nextPlacementSeq++}',
       _notifier = ValueNotifier<PlacementState>(
         PlacementState.idle(bufferSize: bufferSize),
       );

  static int _nextPlacementSeq = 1;

  /// String ad unit ID or [AdUnitId].
  final Object adUnitId;

  /// Ad format managed by this placement.
  final AdFormat format;

  /// Native preloader identifier.
  final String preloadId;

  /// Targeting request options.
  final AdRequest request;

  /// Native preloader buffer capacity.
  final int bufferSize;

  /// Substitutes official Google test IDs automatically in debug mode.
  final bool useTestIdsInDebug;

  final ValueNotifier<PlacementState> _notifier;
  final List<Completer<bool>> _readyWaiters = <Completer<bool>>[];
  bool _started = false;
  bool _disposed = false;

  /// Resolved string ad unit ID for the current platform.
  String get resolvedAdUnitId => resolveAdUnitIdInput(
    adUnitId,
    format: format,
    useTestIdsInDebug: useTestIdsInDebug,
  );

  /// True if `start()` has been called and the placement is not disposed.
  bool get isStarted => _started && !_disposed;

  @override
  PlacementState get value => _notifier.value;

  @override
  void addListener(VoidCallback listener) => _notifier.addListener(listener);

  @override
  void removeListener(VoidCallback listener) =>
      _notifier.removeListener(listener);

  /// Starts the underlying native preloader (idempotent).
  Future<void> start() async {
    if (_disposed || _started) {
      return;
    }
    _started = true;
    _setState(
      value.copyWith(status: PlacementStatus.warmingUp, clearLastError: true),
    );

    final PreloadConfiguration config = PreloadConfiguration(
      adUnitId: resolvedAdUnitId,
      request: request,
      bufferSize: bufferSize,
    );
    await startNativePreloader(
      preloadId: preloadId,
      config: config,
      callback: PreloadCallback(
        onAdPreloaded: (String id, ResponseInfo responseInfo) {
          if (_disposed) return;
          unawaited(_handleAdPreloaded(responseInfo));
        },
        onAdsExhausted: (String id) {
          if (_disposed) return;
          _setState(
            value.copyWith(
              status: PlacementStatus.exhausted,
              availableCount: 0,
              clearPeekResponseInfo: true,
            ),
          );
          _syncDiagnostics();
        },
        onAdFailedToPreload: (String id, AdError error) {
          if (_disposed) return;
          final AdLoadException loadException = error.toAdException(
            adUnitId: resolvedAdUnitId,
            format: format,
          );
          final PlacementStatus nextStatus = value.availableCount > 0
              ? PlacementStatus.ready
              : PlacementStatus.exhausted;
          _setState(
            value.copyWith(status: nextStatus, lastError: loadException),
          );
          _completeWaiters(false);
          _syncDiagnostics();
        },
      ),
    );
    await refreshState();
  }

  /// Refreshes [value] from native preloader availability & peeked response info.
  Future<void> refreshState() async {
    if (_disposed || !_started) {
      return;
    }
    int count = 0;
    try {
      count = await getNativeNumAdsAvailable(preloadId);
    } catch (_) {
      count = value.availableCount;
    }
    ResponseInfo? peekInfo;
    if (count > 0) {
      try {
        peekInfo = await peekNativeResponseInfo(preloadId);
      } catch (_) {
        peekInfo = value.peekResponseInfo;
      }
    }
    if (_disposed) return;
    _setState(
      value.copyWith(
        status: count > 0
            ? PlacementStatus.ready
            : (value.lastError != null
                ? PlacementStatus.exhausted
                : PlacementStatus.warmingUp),
        availableCount: count,
        peekResponseInfo: peekInfo,
        clearPeekResponseInfo: count == 0,
      ),
    );
    _syncDiagnostics();
  }

  /// Peeks at the next buffered ad's [ResponseInfo] without consuming it.
  Future<ResponseInfo?> peekResponseInfo() {
    return peekNativeResponseInfo(preloadId);
  }

  /// Stops the native preloader and releases Dart listeners.
  @mustCallSuper
  Future<void> dispose() async {
    if (_disposed) return;
    _disposed = true;
    _started = false;
    _completeWaiters(false);
    _setState(
      value.copyWith(
        status: PlacementStatus.disposed,
        availableCount: 0,
        clearPeekResponseInfo: true,
      ),
    );
    try {
      await destroyNativePreloader(preloadId);
    } catch (_) {
      // Best-effort cleanup on dispose.
    }
    _notifier.dispose();
  }

  Future<void> _handleAdPreloaded(ResponseInfo responseInfo) async {
    int count = value.availableCount + 1;
    try {
      final int nativeCount = await getNativeNumAdsAvailable(preloadId);
      if (nativeCount > 0) {
        count = nativeCount;
      }
    } catch (_) {
      // Keep optimistic count when channel mock omits getNumAdsAvailable.
    }
    if (_disposed) return;
    _setState(
      value.copyWith(
        status: PlacementStatus.ready,
        availableCount: count,
        peekResponseInfo: responseInfo,
        clearLastError: true,
      ),
    );
    _completeWaiters(true);
    _syncDiagnostics();
  }

  /// Waits up to [timeout] for a preloaded ad to enter the buffer.
  @protected
  Future<bool> waitForAd(Duration timeout) async {
    if (value.isReady) {
      return true;
    }
    final Completer<bool> completer = Completer<bool>();
    _readyWaiters.add(completer);
    return completer.future.timeout(
      timeout,
      onTimeout: () {
        _readyWaiters.remove(completer);
        return false;
      },
    );
  }

  void _completeWaiters(bool ready) {
    final List<Completer<bool>> waiters = List<Completer<bool>>.of(
      _readyWaiters,
    );
    _readyWaiters.clear();
    for (final Completer<bool> c in waiters) {
      if (!c.isCompleted) {
        c.complete(ready);
      }
    }
  }

  /// Updates the observable [PlacementState].
  @protected
  void setState(PlacementState next) => _setState(next);

  void _setState(PlacementState next) {
    if (!_disposed || next.status == PlacementStatus.disposed) {
      _notifier.value = next;
    }
  }

  void _syncDiagnostics() {
    AdDiagnostics.instance.updatePreloadBuffer(
      PreloaderBufferSnapshot(
        preloadId: preloadId,
        adUnitId: resolvedAdUnitId,
        format: format,
        bufferSize: bufferSize,
        availableCount: value.availableCount,
        lastErrorReason: value.lastError?.reason.name,
        winningAdapter:
            value.peekResponseInfo?.loadedAdapterResponseInfo?.adSourceName,
      ),
    );
  }

  /// Subclass hook to start the native preloader.
  @protected
  Future<void> startNativePreloader({
    required String preloadId,
    required PreloadConfiguration config,
    required PreloadCallback callback,
  });

  /// Subclass hook to poll one buffered ad.
  @protected
  Future<T?> pollNativeAd(String preloadId);

  /// Subclass hook to query buffered ad count.
  @protected
  Future<int> getNativeNumAdsAvailable(String preloadId);

  /// Subclass hook to peek the next buffered ad's [ResponseInfo].
  @protected
  Future<ResponseInfo?> peekNativeResponseInfo(String preloadId);

  /// Subclass hook to destroy the native preloader.
  @protected
  Future<void> destroyNativePreloader(String preloadId);
}

/// Preloader-first placement for [InterstitialAd].
class InterstitialPlacement extends AdPlacement<InterstitialAd> {
  /// Creates an [InterstitialPlacement].
  InterstitialPlacement({
    required super.adUnitId,
    super.preloadId,
    super.request,
    super.bufferSize,
    super.useTestIdsInDebug,
  }) : super(format: AdFormat.interstitial);

  /// Shows a preloaded interstitial ad and completes when dismissed.
  Future<AdShowOutcome> show({
    EmptyBufferBehavior fallback = EmptyBufferBehavior.skip,
    Duration waitTimeout = const Duration(seconds: 2),
    void Function(AdPaidValue value)? onPaid,
  }) async {
    if (!isStarted) {
      await start();
    }
    InterstitialAd? ad = await pollNativeAd(preloadId);
    if (ad == null && fallback == EmptyBufferBehavior.waitUpTo) {
      final bool ready = await waitForAd(waitTimeout);
      if (ready) {
        ad = await pollNativeAd(preloadId);
      }
    }
    if (ad == null && fallback == EmptyBufferBehavior.loadOnDemand) {
      final AdLoadResult<InterstitialAd> loaded =
          await InterstitialAd.loadResult(
            adUnitId: adUnitId,
            request: request,
            useTestIdsInDebug: useTestIdsInDebug,
          );
      switch (loaded) {
        case AdLoaded<InterstitialAd>(ad: final InterstitialAd loadedAd):
          ad = loadedAd;
        case AdLoadFailed<InterstitialAd>(:final AdLoadException error):
          setState(value.copyWith(lastError: error));
          return AdNotAvailable(lastError: error);
      }
    }
    if (ad == null) {
      await refreshState();
      return AdNotAvailable(lastError: value.lastError);
    }
    unawaited(refreshState());
    final AdShowOutcome outcome = await ad.showAndWait(onPaid: onPaid);
    unawaited(refreshState());
    return outcome;
  }

  @override
  Future<void> startNativePreloader({
    required String preloadId,
    required PreloadConfiguration config,
    required PreloadCallback callback,
  }) => InterstitialAdPreloader.start(
    preloadId: preloadId,
    preloadConfiguration: config,
    callback: callback,
  );

  @override
  Future<InterstitialAd?> pollNativeAd(String preloadId) =>
      InterstitialAdPreloader.pollAd(preloadId);

  @override
  Future<int> getNativeNumAdsAvailable(String preloadId) =>
      InterstitialAdPreloader.getNumAdsAvailable(preloadId);

  @override
  Future<ResponseInfo?> peekNativeResponseInfo(String preloadId) =>
      InterstitialAdPreloader.peekAdResponseInfo(preloadId);

  @override
  Future<void> destroyNativePreloader(String preloadId) =>
      InterstitialAdPreloader.destroy(preloadId);
}

/// Preloader-first placement for [RewardedAd].
class RewardedPlacement extends AdPlacement<RewardedAd> {
  /// Creates a [RewardedPlacement].
  RewardedPlacement({
    required super.adUnitId,
    super.preloadId,
    super.request,
    super.bufferSize,
    super.useTestIdsInDebug,
    this.serverSideVerificationOptions,
  }) : super(format: AdFormat.rewarded);

  /// Optional SSV options applied to each polled ad before showing.
  final ServerSideVerificationOptions? serverSideVerificationOptions;

  /// Shows a preloaded rewarded ad and returns a sealed [RewardedShowOutcome].
  Future<RewardedShowOutcome> show({
    EmptyBufferBehavior fallback = EmptyBufferBehavior.skip,
    Duration waitTimeout = const Duration(seconds: 2),
    void Function(AdPaidValue value)? onPaid,
  }) async {
    if (!isStarted) {
      await start();
    }
    RewardedAd? ad = await pollNativeAd(preloadId);
    if (ad == null && fallback == EmptyBufferBehavior.waitUpTo) {
      final bool ready = await waitForAd(waitTimeout);
      if (ready) {
        ad = await pollNativeAd(preloadId);
      }
    }
    if (ad == null && fallback == EmptyBufferBehavior.loadOnDemand) {
      final AdLoadResult<RewardedAd> loaded = await RewardedAd.loadResult(
        adUnitId: adUnitId,
        request: request,
        useTestIdsInDebug: useTestIdsInDebug,
      );
      switch (loaded) {
        case AdLoaded<RewardedAd>(ad: final RewardedAd loadedAd):
          ad = loadedAd;
        case AdLoadFailed<RewardedAd>(:final AdLoadException error):
          setState(value.copyWith(lastError: error));
          return RewardedAdNotAvailable(lastError: error);
      }
    }
    if (ad == null) {
      await refreshState();
      return RewardedAdNotAvailable(lastError: value.lastError);
    }
    if (ad.rewardItem != null) {
      setState(value.copyWith(peekReward: ad.rewardItem));
    }
    if (serverSideVerificationOptions != null) {
      await ad.setServerSideOptions(serverSideVerificationOptions!);
    }
    unawaited(refreshState());
    final RewardedShowOutcome outcome = await ad.showAndWait(onPaid: onPaid);
    unawaited(refreshState());
    return outcome;
  }

  @override
  Future<void> startNativePreloader({
    required String preloadId,
    required PreloadConfiguration config,
    required PreloadCallback callback,
  }) => RewardedAdPreloader.start(
    preloadId: preloadId,
    preloadConfiguration: config,
    callback: callback,
  );

  @override
  Future<RewardedAd?> pollNativeAd(String preloadId) =>
      RewardedAdPreloader.pollAd(preloadId);

  @override
  Future<int> getNativeNumAdsAvailable(String preloadId) =>
      RewardedAdPreloader.getNumAdsAvailable(preloadId);

  @override
  Future<ResponseInfo?> peekNativeResponseInfo(String preloadId) =>
      RewardedAdPreloader.peekAdResponseInfo(preloadId);

  @override
  Future<void> destroyNativePreloader(String preloadId) =>
      RewardedAdPreloader.destroy(preloadId);
}

/// Preloader-first placement for [RewardedInterstitialAd].
class RewardedInterstitialPlacement
    extends AdPlacement<RewardedInterstitialAd> {
  /// Creates a [RewardedInterstitialPlacement].
  RewardedInterstitialPlacement({
    required super.adUnitId,
    super.preloadId,
    super.request,
    super.bufferSize,
    super.useTestIdsInDebug,
    this.serverSideVerificationOptions,
  }) : super(format: AdFormat.rewardedInterstitial);

  /// Optional SSV options applied to each polled ad before showing.
  final ServerSideVerificationOptions? serverSideVerificationOptions;

  /// Shows a preloaded rewarded interstitial ad and returns [RewardedShowOutcome].
  Future<RewardedShowOutcome> show({
    EmptyBufferBehavior fallback = EmptyBufferBehavior.skip,
    Duration waitTimeout = const Duration(seconds: 2),
    void Function(AdPaidValue value)? onPaid,
  }) async {
    if (!isStarted) {
      await start();
    }
    RewardedInterstitialAd? ad = await pollNativeAd(preloadId);
    if (ad == null && fallback == EmptyBufferBehavior.waitUpTo) {
      final bool ready = await waitForAd(waitTimeout);
      if (ready) {
        ad = await pollNativeAd(preloadId);
      }
    }
    if (ad == null && fallback == EmptyBufferBehavior.loadOnDemand) {
      final AdLoadResult<RewardedInterstitialAd> loaded =
          await RewardedInterstitialAd.loadResult(
            adUnitId: adUnitId,
            request: request,
            useTestIdsInDebug: useTestIdsInDebug,
          );
      switch (loaded) {
        case AdLoaded<RewardedInterstitialAd>(
          ad: final RewardedInterstitialAd loadedAd,
        ):
          ad = loadedAd;
        case AdLoadFailed<RewardedInterstitialAd>(:final AdLoadException error):
          setState(value.copyWith(lastError: error));
          return RewardedAdNotAvailable(lastError: error);
      }
    }
    if (ad == null) {
      await refreshState();
      return RewardedAdNotAvailable(lastError: value.lastError);
    }
    if (ad.rewardItem != null) {
      setState(value.copyWith(peekReward: ad.rewardItem));
    }
    if (serverSideVerificationOptions != null) {
      await ad.setServerSideOptions(serverSideVerificationOptions!);
    }
    unawaited(refreshState());
    final RewardedShowOutcome outcome = await ad.showAndWait(onPaid: onPaid);
    unawaited(refreshState());
    return outcome;
  }

  @override
  Future<void> startNativePreloader({
    required String preloadId,
    required PreloadConfiguration config,
    required PreloadCallback callback,
  }) => RewardedInterstitialAdPreloader.start(
    preloadId: preloadId,
    preloadConfiguration: config,
    callback: callback,
  );

  @override
  Future<RewardedInterstitialAd?> pollNativeAd(String preloadId) =>
      RewardedInterstitialAdPreloader.pollAd(preloadId);

  @override
  Future<int> getNativeNumAdsAvailable(String preloadId) =>
      RewardedInterstitialAdPreloader.getNumAdsAvailable(preloadId);

  @override
  Future<ResponseInfo?> peekNativeResponseInfo(String preloadId) =>
      RewardedInterstitialAdPreloader.peekAdResponseInfo(preloadId);

  @override
  Future<void> destroyNativePreloader(String preloadId) =>
      RewardedInterstitialAdPreloader.destroy(preloadId);
}

/// Preloader-first placement for [AppOpenAd] with optional foreground reactor.
class AppOpenPlacement extends AdPlacement<AppOpenAd> {
  /// Creates an [AppOpenPlacement].
  AppOpenPlacement({
    required super.adUnitId,
    super.preloadId,
    super.request,
    super.bufferSize = 1,
    super.useTestIdsInDebug,
    this.showOnAppForeground = false,
    this.minimumBackgroundDuration = Duration.zero,
    this.onForegroundShowOutcome,
    Stream<AppState>? appStateStream,
    DateTime Function()? clock,
  }) : _appStateStreamOverride = appStateStream,
       _clock = clock ?? DateTime.now,
       super(format: AdFormat.appOpen);

  /// Automatically presents a preloaded app open ad when returning to foreground.
  final bool showOnAppForeground;

  /// Minimum time spent in background before auto-showing on foreground return.
  final Duration minimumBackgroundDuration;

  /// Optional callback invoked after an automatic foreground show attempt.
  final void Function(AdShowOutcome outcome)? onForegroundShowOutcome;

  final Stream<AppState>? _appStateStreamOverride;
  final DateTime Function() _clock;
  StreamSubscription<AppState>? _appStateSub;
  DateTime? _backgroundedAt;

  @override
  Future<void> start() async {
    await super.start();
    if (showOnAppForeground && _appStateSub == null) {
      if (_appStateStreamOverride == null) {
        try {
          await AppStateEventNotifier.startListening();
        } catch (_) {
          // Non-fatal in headless test environments.
        }
      }
      final Stream<AppState> stream =
          _appStateStreamOverride ?? AppStateEventNotifier.appStateStream;
      _appStateSub = stream.listen(_onAppStateChanged);
    }
  }

  void _onAppStateChanged(AppState state) {
    if (state == AppState.background) {
      _backgroundedAt = _clock();
      return;
    }
    if (state == AppState.foreground) {
      final DateTime? bgAt = _backgroundedAt;
      _backgroundedAt = null;
      if (bgAt != null &&
          minimumBackgroundDuration > Duration.zero &&
          _clock().difference(bgAt) < minimumBackgroundDuration) {
        return;
      }
      if (FullScreenAdMutex.isBusy) {
        return;
      }
      unawaited(
        show().then((AdShowOutcome outcome) {
          onForegroundShowOutcome?.call(outcome);
        }),
      );
    }
  }

  /// Shows a preloaded app open ad and completes when dismissed.
  Future<AdShowOutcome> show({
    EmptyBufferBehavior fallback = EmptyBufferBehavior.skip,
    Duration waitTimeout = const Duration(seconds: 2),
    void Function(AdPaidValue value)? onPaid,
  }) async {
    if (FullScreenAdMutex.isBusy) {
      return const AdNotAvailable();
    }
    if (!isStarted) {
      await start();
    }
    AppOpenAd? ad = await pollNativeAd(preloadId);
    if (ad == null && fallback == EmptyBufferBehavior.waitUpTo) {
      final bool ready = await waitForAd(waitTimeout);
      if (ready) {
        ad = await pollNativeAd(preloadId);
      }
    }
    if (ad == null && fallback == EmptyBufferBehavior.loadOnDemand) {
      final AdLoadResult<AppOpenAd> loaded = await AppOpenAd.loadResult(
        adUnitId: adUnitId,
        request: request,
        useTestIdsInDebug: useTestIdsInDebug,
      );
      switch (loaded) {
        case AdLoaded<AppOpenAd>(ad: final AppOpenAd loadedAd):
          ad = loadedAd;
        case AdLoadFailed<AppOpenAd>(:final AdLoadException error):
          setState(value.copyWith(lastError: error));
          return AdNotAvailable(lastError: error);
      }
    }
    if (ad == null) {
      await refreshState();
      return AdNotAvailable(lastError: value.lastError);
    }
    unawaited(refreshState());
    final AdShowOutcome outcome = await ad.showAndWait(onPaid: onPaid);
    unawaited(refreshState());
    return outcome;
  }

  @override
  Future<void> dispose() async {
    await _appStateSub?.cancel();
    _appStateSub = null;
    if (showOnAppForeground && _appStateStreamOverride == null) {
      try {
        await AppStateEventNotifier.stopListening();
      } catch (_) {
        // Best-effort cleanup.
      }
    }
    await super.dispose();
  }

  @override
  Future<void> startNativePreloader({
    required String preloadId,
    required PreloadConfiguration config,
    required PreloadCallback callback,
  }) => AppOpenAdPreloader.start(
    preloadId: preloadId,
    preloadConfiguration: config,
    callback: callback,
  );

  @override
  Future<AppOpenAd?> pollNativeAd(String preloadId) =>
      AppOpenAdPreloader.pollAd(preloadId);

  @override
  Future<int> getNativeNumAdsAvailable(String preloadId) =>
      AppOpenAdPreloader.getNumAdsAvailable(preloadId);

  @override
  Future<ResponseInfo?> peekNativeResponseInfo(String preloadId) =>
      AppOpenAdPreloader.peekAdResponseInfo(preloadId);

  @override
  Future<void> destroyNativePreloader(String preloadId) =>
      AppOpenAdPreloader.destroy(preloadId);
}
