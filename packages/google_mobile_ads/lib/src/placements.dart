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
import 'package:google_mobile_ads_platform_interface/google_mobile_ads_platform_interface.dart';

import 'ad_unit_id.dart';
import 'diagnostics.dart';
import 'full_screen_ads.dart';
import 'full_screen_presentation_guard.dart';
import 'google_ads.dart';

/// Behavior when `placement.show()` is called while the preload buffer is empty.
@immutable
sealed class FallbackBehavior {
  const FallbackBehavior();

  const factory FallbackBehavior.skip() = _SkipFallback;
  const factory FallbackBehavior.waitUpTo(Duration timeout) = _WaitUpToFallback;
  const factory FallbackBehavior.loadOnDemand() = _LoadOnDemandFallback;
}

final class _SkipFallback extends FallbackBehavior {
  const _SkipFallback();
}

final class _WaitUpToFallback extends FallbackBehavior {
  const _WaitUpToFallback(this.timeout);

  final Duration timeout;
}

final class _LoadOnDemandFallback extends FallbackBehavior {
  const _LoadOnDemandFallback();
}

/// Lifecycle state of a native-preloader-backed [AdPlacement].
enum PlacementStatus {
  idle,
  warmingUp,
  ready,
  exhausted,
}

/// Reactive snapshot emitted via `ValueListenable<PlacementState>`.
@immutable
final class PlacementState {
  const PlacementState({
    this.status = PlacementStatus.idle,
    this.availableCount = 0,
    this.bufferSize = 2,
    this.nextResponseInfo,
    this.peekReward,
    this.lastError,
  });

  final PlacementStatus status;
  final int availableCount;
  final int bufferSize;
  final ResponseInfo? nextResponseInfo;
  final RewardItem? peekReward;
  final AdLoadException? lastError;

  bool get isReady => status == PlacementStatus.ready && availableCount > 0;

  PlacementState copyWith({
    PlacementStatus? status,
    int? availableCount,
    int? bufferSize,
    ResponseInfo? nextResponseInfo,
    bool clearResponseInfo = false,
    RewardItem? peekReward,
    AdLoadException? lastError,
    bool clearLastError = false,
  }) {
    return PlacementState(
      status: status ?? this.status,
      availableCount: availableCount ?? this.availableCount,
      bufferSize: bufferSize ?? this.bufferSize,
      nextResponseInfo:
          clearResponseInfo ? null : (nextResponseInfo ?? this.nextResponseInfo),
      peekReward: peekReward ?? this.peekReward,
      lastError: clearLastError ? null : (lastError ?? this.lastError),
    );
  }
}

/// Base class for Preloader-first full-screen placements backed 1:1 by
/// Decagon Android and Nonagon iOS `*AdPreloader`s.
abstract class AdPlacement extends ValueNotifier<PlacementState> {
  AdPlacement({
    required this.adUnitId,
    required this.format,
    this.request = const AdRequest(),
    this.bufferSize = 2,
    String? preloadId,
  })  : preloadId = preloadId ?? '${format.name}_${_nextPreloadSeq++}',
        super(PlacementState(bufferSize: bufferSize));

  static int _nextPreloadSeq = 1;

  final AdUnitId adUnitId;
  final PreloadableAdFormat format;
  final AdRequest request;
  final int bufferSize;
  final String preloadId;

  StreamSubscription<PreloadEvent>? _preloadSub;
  bool _started = false;
  bool _disposed = false;

  String get resolvedAdUnitId => GoogleAds.instance.resolveAdUnitId(
        adUnitId,
        format: format.adFormat,
      );

  /// Synchronous readiness check when backed by Flutter 3.50+ Direct Interop.
  bool get isReadySync {
    final SyncCapabilities? sync = GoogleAdsPlatform.instance.syncCapabilities;
    if (sync != null) {
      return sync.isPreloadedAdAvailableSync(
        format: format,
        preloadId: preloadId,
      );
    }
    return value.isReady;
  }

  /// Starts native preloading for this placement (policy-compliant backoff
  /// managed entirely by Decagon / Nonagon).
  Future<void> start() async {
    if (_disposed || _started) return;
    _started = true;
    value = value.copyWith(status: PlacementStatus.warmingUp);

    await GoogleAds.instance.ensureReadyIfStarting();
    if (_disposed) return;

    _preloadSub = GoogleAdsPlatform.instance.preloadEvents
        .where(
          (PreloadEvent e) => e.format == format && e.preloadId == preloadId,
        )
        .listen(_onPreloadEvent);

    await GoogleAdsPlatform.instance.startPreloading(
      format: format,
      preloadId: preloadId,
      adUnitId: resolvedAdUnitId,
      request: request,
      bufferSize: bufferSize,
    );
    await refreshState();
  }

  Future<void> _onPreloadEvent(PreloadEvent event) async {
    if (_disposed) return;
    switch (event) {
      case AdPreloadedEvent(:final ResponseInfo? responseInfo):
        await refreshState(overrideResponseInfo: responseInfo);
      case AdFailedToPreloadEvent(:final AdLoadException error):
        GoogleAds.instance.diagnostics.recordLoadFailure(error);
        final int count =
            await GoogleAdsPlatform.instance.getNumPreloadedAdsAvailable(
          format: format,
          preloadId: preloadId,
        );
        if (_disposed) return;
        value = value.copyWith(
          status: count > 0 ? PlacementStatus.ready : PlacementStatus.exhausted,
          availableCount: count,
          lastError: error,
        );
        _publishDiagnosticSnapshot();
      case AdsExhaustedEvent():
        value = value.copyWith(
          status: PlacementStatus.exhausted,
          availableCount: 0,
          clearResponseInfo: true,
        );
        _publishDiagnosticSnapshot();
    }
  }

  Future<void> refreshState({ResponseInfo? overrideResponseInfo}) async {
    if (_disposed) return;
    final int count =
        await GoogleAdsPlatform.instance.getNumPreloadedAdsAvailable(
      format: format,
      preloadId: preloadId,
    );
    final ResponseInfo? peeked = overrideResponseInfo ??
        await GoogleAdsPlatform.instance.peekPreloadedResponseInfo(
          format: format,
          preloadId: preloadId,
        );
    if (_disposed) return;
    value = value.copyWith(
      status: count > 0
          ? PlacementStatus.ready
          : (_started ? PlacementStatus.warmingUp : PlacementStatus.idle),
      availableCount: count,
      nextResponseInfo: peeked,
      clearResponseInfo: count == 0,
      clearLastError: count > 0,
    );
    _publishDiagnosticSnapshot();
  }

  void _publishDiagnosticSnapshot() {
    GoogleAds.instance.diagnostics.updatePreloadBuffer(
      PreloadBufferSnapshot(
        preloadId: preloadId,
        adUnitId: resolvedAdUnitId,
        format: format,
        availableCount: value.availableCount,
        bufferSize: bufferSize,
        status: value.status.name,
        nextResponseId: value.nextResponseInfo?.responseId,
        lastErrorReason: value.lastError?.reason.name,
      ),
    );
  }

  @protected
  Future<FullScreenAdHandle?> pollWithFallback(
    FallbackBehavior fallback,
    Future<AdLoadResult<FullScreenAdHandle>> Function() onDemandLoader,
  ) async {
    if (!_started) {
      await start();
    }
    FullScreenAdHandle? polled = await GoogleAdsPlatform.instance.pollPreloadedAd(
      format: format,
      preloadId: preloadId,
    );
    if (polled != null) {
      await refreshState();
      return polled;
    }

    switch (fallback) {
      case _SkipFallback():
        return null;
      case _WaitUpToFallback(:final Duration timeout):
        final Completer<void> readyCompleter = Completer<void>();
        void listener() {
          if (value.isReady && !readyCompleter.isCompleted) {
            readyCompleter.complete();
          }
        }
        addListener(listener);
        try {
          await readyCompleter.future.timeout(timeout);
        } on TimeoutException {
          return null;
        } finally {
          removeListener(listener);
        }
        polled = await GoogleAdsPlatform.instance.pollPreloadedAd(
          format: format,
          preloadId: preloadId,
        );
        await refreshState();
        return polled;
      case _LoadOnDemandFallback():
        final AdLoadResult<FullScreenAdHandle> loaded = await onDemandLoader();
        return switch (loaded) {
          AdLoaded<FullScreenAdHandle>(:final FullScreenAdHandle ad) => ad,
          AdLoadFailed<FullScreenAdHandle>(:final AdLoadException error) => () {
              GoogleAds.instance.diagnostics.recordLoadFailure(error);
              value = value.copyWith(lastError: error);
              return null;
            }(),
        };
    }
  }

  @override
  Future<void> dispose() async {
    if (_disposed) return;
    _disposed = true;
    await _preloadSub?.cancel();
    _preloadSub = null;
    if (_started) {
      await GoogleAdsPlatform.instance.destroyPreloader(
        format: format,
        preloadId: preloadId,
      );
      GoogleAds.instance.diagnostics.removePreloadBuffer(format, preloadId);
    }
    super.dispose();
  }
}

/// Preloader-first Interstitial placement.
final class InterstitialPlacement extends AdPlacement {
  InterstitialPlacement({
    required super.adUnitId,
    super.request,
    super.bufferSize = 2,
    super.preloadId,
  }) : super(format: PreloadableAdFormat.interstitial);

  Future<AdShowOutcome> show({
    FallbackBehavior fallback = const FallbackBehavior.skip(),
    void Function()? onImpression,
    void Function()? onClicked,
    void Function(AdValue value)? onPaid,
    void Function(String name, String data)? onAppEvent,
  }) async {
    final FullScreenAdHandle? handle = await pollWithFallback(
      fallback,
      () => GoogleAdsPlatform.instance.loadInterstitial(
        adUnitId: resolvedAdUnitId,
        request: request,
      ),
    );
    if (handle == null) {
      return AdNotAvailable(lastError: value.lastError);
    }
    return presentNonRewardedHandle(
      handle,
      onImpression: onImpression,
      onClicked: onClicked,
      onPaid: onPaid,
      onAppEvent: onAppEvent,
    );
  }
}

/// Preloader-first Rewarded placement exposing pre-show [PlacementState.peekReward].
final class RewardedPlacement extends AdPlacement {
  RewardedPlacement({
    required super.adUnitId,
    super.request,
    super.bufferSize = 2,
    super.preloadId,
    RewardItem? defaultRewardHint,
  }) : super(format: PreloadableAdFormat.rewarded) {
    if (defaultRewardHint != null) {
      value = value.copyWith(peekReward: defaultRewardHint);
    }
  }

  Future<RewardedShowOutcome> show({
    FallbackBehavior fallback = const FallbackBehavior.skip(),
    ServerSideVerificationOptions? serverSideVerificationOptions,
    void Function()? onImpression,
    void Function()? onClicked,
    void Function(AdValue value)? onPaid,
  }) async {
    final FullScreenAdHandle? handle = await pollWithFallback(
      fallback,
      () => GoogleAdsPlatform.instance.loadRewarded(
        adUnitId: resolvedAdUnitId,
        request: request,
      ),
    );
    if (handle == null) {
      return RewardedNotAvailable(lastError: value.lastError);
    }
    if (handle.rewardItem != null) {
      value = value.copyWith(peekReward: handle.rewardItem);
    }
    return presentRewardedHandle(
      handle,
      serverSideVerificationOptions: serverSideVerificationOptions,
      onImpression: onImpression,
      onClicked: onClicked,
      onPaid: onPaid,
    );
  }
}

/// Preloader-first Rewarded Interstitial placement.
final class RewardedInterstitialPlacement extends AdPlacement {
  RewardedInterstitialPlacement({
    required super.adUnitId,
    super.request,
    super.bufferSize = 2,
    super.preloadId,
    RewardItem? defaultRewardHint,
  }) : super(format: PreloadableAdFormat.rewardedInterstitial) {
    if (defaultRewardHint != null) {
      value = value.copyWith(peekReward: defaultRewardHint);
    }
  }

  Future<RewardedShowOutcome> show({
    FallbackBehavior fallback = const FallbackBehavior.skip(),
    ServerSideVerificationOptions? serverSideVerificationOptions,
    void Function()? onImpression,
    void Function()? onClicked,
    void Function(AdValue value)? onPaid,
  }) async {
    final FullScreenAdHandle? handle = await pollWithFallback(
      fallback,
      () => GoogleAdsPlatform.instance.loadRewardedInterstitial(
        adUnitId: resolvedAdUnitId,
        request: request,
      ),
    );
    if (handle == null) {
      return RewardedNotAvailable(lastError: value.lastError);
    }
    if (handle.rewardItem != null) {
      value = value.copyWith(peekReward: handle.rewardItem);
    }
    return presentRewardedHandle(
      handle,
      serverSideVerificationOptions: serverSideVerificationOptions,
      onImpression: onImpression,
      onClicked: onClicked,
      onPaid: onPaid,
    );
  }
}

/// Preloader-first App Open placement with optional automatic foreground
/// presentation and built-in re-entrancy protection via [FullScreenPresentationGuard].
final class AppOpenPlacement extends AdPlacement {
  AppOpenPlacement({
    required super.adUnitId,
    super.request,
    super.bufferSize = 1,
    super.preloadId,
    this.showOnAppForeground = false,
    this.minimumBackgroundDuration = const Duration(seconds: 30),
    this.onAutoShowOutcome,
    DateTime Function()? clock,
  })  : _clock = clock ?? DateTime.now,
        super(format: PreloadableAdFormat.appOpen);

  final bool showOnAppForeground;
  final Duration minimumBackgroundDuration;
  final void Function(AdShowOutcome outcome)? onAutoShowOutcome;
  final DateTime Function() _clock;

  StreamSubscription<AppState>? _appStateSub;
  DateTime? _backgroundedAt;

  @override
  Future<void> start() async {
    await super.start();
    if (showOnAppForeground && _appStateSub == null) {
      _appStateSub = GoogleAdsPlatform.instance.appStateStream.listen(
        _handleAppState,
      );
    }
  }

  void _handleAppState(AppState state) {
    if (state == AppState.background) {
      _backgroundedAt = _clock();
      return;
    }
    if (state == AppState.foreground) {
      final DateTime? bgAt = _backgroundedAt;
      _backgroundedAt = null;
      if (bgAt == null) return;
      if (_clock().difference(bgAt) < minimumBackgroundDuration) return;
      if (FullScreenPresentationGuard.instance.isPresenting) return;
      unawaited(
        show().then((AdShowOutcome outcome) {
          onAutoShowOutcome?.call(outcome);
        }),
      );
    }
  }

  Future<AdShowOutcome> show({
    FallbackBehavior fallback = const FallbackBehavior.skip(),
    void Function()? onImpression,
    void Function()? onClicked,
    void Function(AdValue value)? onPaid,
  }) async {
    if (FullScreenPresentationGuard.instance.isPresenting) {
      return const AdNotAvailable();
    }
    final FullScreenAdHandle? handle = await pollWithFallback(
      fallback,
      () => GoogleAdsPlatform.instance.loadAppOpen(
        adUnitId: resolvedAdUnitId,
        request: request,
      ),
    );
    if (handle == null) {
      return AdNotAvailable(lastError: value.lastError);
    }
    return presentNonRewardedHandle(
      handle,
      onImpression: onImpression,
      onClicked: onClicked,
      onPaid: onPaid,
    );
  }

  @override
  Future<void> dispose() async {
    await _appStateSub?.cancel();
    _appStateSub = null;
    await super.dispose();
  }
}
