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

import Flutter
import GoogleMobileAds
import UIKit

protocol AdPlatformViewProviding: AnyObject {
  var platformAdView: UIView? { get }
}

/// GC-tracked iOS Nonagon banner host supporting unified AdMob + GAM banners.
final class BannerAdHost: NSObject, AdPlatformViewProviding, BannerViewDelegate, AppEventDelegate {
  var bannerView: BannerView?
  var pigeonApi: PigeonApiBannerAdProxy?
  private var loadCompletion: ((Result<[String: Any?], Error>) -> Void)?

  var platformAdView: UIView? { bannerView }

  func load(
    adUnitId: String,
    sizes: [[String: Any?]],
    requestMap: [String: Any?],
    completion: @escaping (Result<[String: Any?], Error>) -> Void
  ) {
    DispatchQueue.main.async {
      let resolvedSizes = sizes.isEmpty ? [AdSizeBanner] : sizes.map(NonagonWireMappers.toAdSize)
      let primarySize = resolvedSizes[0]
      let isGam = NonagonWireMappers.isAdManagerRequest(requestMap) || resolvedSizes.count > 1

      let view: BannerView
      if isGam {
        let gamView = AdManagerBannerView(adSize: primarySize)
        gamView.validAdSizes = resolvedSizes.map { nsValue(for: $0) }
        gamView.appEventDelegate = self
        view = gamView
      } else {
        view = BannerView(adSize: primarySize)
      }

      view.adUnitID = adUnitId
      view.rootViewController = NonagonWireMappers.rootViewController()
      view.delegate = self
      view.paidEventHandler = { [weak self] adValue in
        guard let self = self, let api = self.pigeonApi else { return }
        api.onPaid(
          pigeonInstance: self,
          valueMicros: NonagonWireMappers.toAdValueMicros(adValue),
          precision: NonagonWireMappers.toPrecision(adValue.precision),
          currencyCode: adValue.currencyCode
        ) { _ in }
      }

      self.bannerView = view
      self.loadCompletion = completion
      view.load(NonagonWireMappers.toRequest(requestMap))
    }
  }

  func dispose() {
    DispatchQueue.main.async {
      self.bannerView?.delegate = nil
      self.bannerView = nil
      self.loadCompletion = nil
    }
  }

  func bannerViewDidReceiveAd(_ bannerView: BannerView) {
    let payload: [String: Any?] = [
      "responseInfo": NonagonWireMappers.toResponseInfoMap(bannerView.responseInfo),
      "resolvedSize": NonagonWireMappers.toAdSizeMap(bannerView.adSize),
      "isCollapsible": bannerView.isCollapsible,
    ]
    loadCompletion?(.success(payload))
    loadCompletion = nil
  }

  func bannerView(_ bannerView: BannerView, didFailToReceiveAdWithError error: Error) {
    loadCompletion?(.success(["error": NonagonWireMappers.mapLoadError(error as NSError)]))
    loadCompletion = nil
  }

  func bannerViewDidRecordImpression(_ bannerView: BannerView) {
    pigeonApi?.onImpression(pigeonInstance: self) { _ in }
  }

  func bannerViewDidRecordClick(_ bannerView: BannerView) {
    pigeonApi?.onClicked(pigeonInstance: self) { _ in }
  }

  func adView(_ banner: BannerView, didReceiveAppEvent name: String, with info: String?) {
    pigeonApi?.onAppEvent(pigeonInstance: self, name: name, data: info ?? "") { _ in }
  }
}

/// GC-tracked iOS Nonagon native ad host backed by genuine `NativeAdView`.
final class NativeAdHost: NSObject, AdPlatformViewProviding, NativeAdLoaderDelegate, NativeAdDelegate {
  var nativeAd: NativeAd?
  var nativeAdView: NativeAdView?
  var adLoader: AdLoader?
  var pigeonApi: PigeonApiNativeAdProxy?
  var nativeFactoryProvider: ((String) -> NativeAdFactory?)?

  private var template: WireNativeTemplate?
  private var styleMap: [String: Any?]?
  private var factoryId: String?
  private var customOptions: [String: Any?]?
  private var initialWidth: Double?
  private var loadCompletion: ((Result<[String: Any?], Error>) -> Void)?

  var platformAdView: UIView? { nativeAdView }

  func load(
    adUnitId: String,
    requestMap: [String: Any?],
    optionsMap: [String: Any?],
    template: WireNativeTemplate?,
    style: [String: Any?]?,
    factoryId: String?,
    customOptions: [String: Any?]?,
    initialWidth: Double?,
    completion: @escaping (Result<[String: Any?], Error>) -> Void
  ) {
    DispatchQueue.main.async {
      self.template = template
      self.styleMap = style
      self.factoryId = factoryId
      self.customOptions = customOptions
      self.initialWidth = initialWidth
      self.loadCompletion = completion

      var loaderOptions: [AdLoaderOptions] = []

      let viewOptions = NativeAdViewAdOptions()
      switch optionsMap["adChoicesPlacement"] as? String {
      case "topLeft": viewOptions.preferredAdChoicesPosition = .topLeftCorner
      case "bottomRight": viewOptions.preferredAdChoicesPosition = .bottomRightCorner
      case "bottomLeft": viewOptions.preferredAdChoicesPosition = .bottomLeftCorner
      default: viewOptions.preferredAdChoicesPosition = .topRightCorner
      }
      loaderOptions.append(viewOptions)

      let mediaOptions = NativeAdMediaAdLoaderOptions()
      switch optionsMap["mediaAspectRatio"] as? String {
      case "landscape": mediaOptions.mediaAspectRatio = .landscape
      case "portrait": mediaOptions.mediaAspectRatio = .portrait
      case "square": mediaOptions.mediaAspectRatio = .square
      default: mediaOptions.mediaAspectRatio = .any
      }
      loaderOptions.append(mediaOptions)

      if (optionsMap["disableImageDownloading"] as? Bool) == true {
        let imageOptions = NativeAdImageAdLoaderOptions()
        imageOptions.isImageLoadingDisabled = true
        loaderOptions.append(imageOptions)
      }

      if let videoMap = optionsMap["videoOptions"] as? [String: Any?] {
        let videoOptions = VideoOptions()
        videoOptions.shouldStartMuted = (videoMap["startMuted"] as? Bool) ?? true
        videoOptions.areCustomControlsRequested = (videoMap["customControlsRequested"] as? Bool) ?? false
        videoOptions.isClickToExpandRequested = (videoMap["clickToExpandRequested"] as? Bool) ?? false
        loaderOptions.append(videoOptions)
      }

      let loader = AdLoader(
        adUnitID: adUnitId,
        rootViewController: NonagonWireMappers.rootViewController(),
        adTypes: [.native],
        options: loaderOptions
      )
      loader.delegate = self
      self.adLoader = loader
      loader.load(NonagonWireMappers.toRequest(requestMap))
    }
  }

  func measureHeight(width: Double) -> Double? {
    guard let view = nativeAdView else { return nil }
    return NativeTemplateViewFactory.measureIntrinsicHeight(view: view, width: width)
  }

  func dispose() {
    DispatchQueue.main.async {
      self.nativeAd?.delegate = nil
      self.nativeAd = nil
      self.nativeAdView = nil
      self.adLoader = nil
      self.loadCompletion = nil
    }
  }

  func adLoader(_ adLoader: AdLoader, didReceive nativeAd: NativeAd) {
    let view: NativeAdView?
    if let fid = factoryId {
      view = nativeFactoryProvider?(fid)?.createNativeAd(nativeAd, customOptions: customOptions)
    } else {
      view = NativeTemplateViewFactory.create(
        nativeAd: nativeAd,
        template: template ?? .cardMediaTop,
        styleMap: styleMap
      )
    }

    guard let adView = view else {
      loadCompletion?(.success([
        "error": [
          "code": 0,
          "domain": NonagonConstants.gadErrorDomain,
          "message": "No NativeAdFactory registered for factoryId=\"\(factoryId ?? "")\".",
        ]
      ]))
      loadCompletion = nil
      return
    }

    nativeAd.delegate = self
    nativeAd.paidEventHandler = { [weak self] adValue in
      guard let self = self, let api = self.pigeonApi else { return }
      api.onPaid(
        pigeonInstance: self,
        valueMicros: NonagonWireMappers.toAdValueMicros(adValue),
        precision: NonagonWireMappers.toPrecision(adValue.precision),
        currencyCode: adValue.currencyCode
      ) { _ in }
    }

    self.nativeAd = nativeAd
    self.nativeAdView = adView
    let measured = initialWidth.flatMap { NativeTemplateViewFactory.measureIntrinsicHeight(view: adView, width: $0) }
    loadCompletion?(.success([
      "responseInfo": NonagonWireMappers.toResponseInfoMap(nativeAd.responseInfo),
      "intrinsicHeight": measured,
    ]))
    loadCompletion = nil
  }

  func adLoader(_ adLoader: AdLoader, didFailToReceiveAdWithError error: Error) {
    loadCompletion?(.success(["error": NonagonWireMappers.mapLoadError(error as NSError)]))
    loadCompletion = nil
  }

  func nativeAdDidRecordImpression(_ nativeAd: NativeAd) {
    pigeonApi?.onImpression(pigeonInstance: self) { _ in }
  }

  func nativeAdDidRecordClick(_ nativeAd: NativeAd) {
    pigeonApi?.onClicked(pigeonInstance: self) { _ in }
  }

  func nativeAdWillPresentScreen(_ nativeAd: NativeAd) {
    pigeonApi?.onOpened(pigeonInstance: self) { _ in }
  }

  func nativeAdDidDismissScreen(_ nativeAd: NativeAd) {
    pigeonApi?.onClosed(pigeonInstance: self) { _ in }
  }
}

/// GC-tracked full-screen iOS Nonagon ad host using Swift async/await.
final class FullScreenAdHost: NSObject, FullScreenContentDelegate {
  var interstitialAd: InterstitialAd?
  var rewardedAd: RewardedAd?
  var rewardedInterstitialAd: RewardedInterstitialAd?
  var appOpenAd: AppOpenAd?
  var pigeonApi: PigeonApiFullScreenAdProxy?

  func load(
    format: WireAdFormat,
    adUnitId: String,
    requestMap: [String: Any?],
    completion: @escaping (Result<[String: Any?], Error>) -> Void
  ) {
    let request = NonagonWireMappers.toRequest(requestMap)
    Task { @MainActor in
      do {
        switch format {
        case .interstitial:
          let ad = try await InterstitialAd.load(with: adUnitId, request: request)
          self.interstitialAd = ad
          completion(.success(["responseInfo": NonagonWireMappers.toResponseInfoMap(ad.responseInfo)]))
        case .rewarded:
          let ad = try await RewardedAd.load(with: adUnitId, request: request)
          self.rewardedAd = ad
          completion(.success([
            "responseInfo": NonagonWireMappers.toResponseInfoMap(ad.responseInfo),
            "rewardItem": NonagonWireMappers.toRewardItemMap(ad.adReward),
          ]))
        case .rewardedInterstitial:
          let ad = try await RewardedInterstitialAd.load(with: adUnitId, request: request)
          self.rewardedInterstitialAd = ad
          completion(.success([
            "responseInfo": NonagonWireMappers.toResponseInfoMap(ad.responseInfo),
            "rewardItem": NonagonWireMappers.toRewardItemMap(ad.adReward),
          ]))
        case .appOpen:
          let ad = try await AppOpenAd.load(with: adUnitId, request: request)
          self.appOpenAd = ad
          completion(.success(["responseInfo": NonagonWireMappers.toResponseInfoMap(ad.responseInfo)]))
        default:
          completion(.success([
            "error": [
              "code": 0,
              "domain": NonagonConstants.gadErrorDomain,
              "message": "Unsupported full-screen format.",
            ]
          ]))
        }
      } catch let error as NSError {
        completion(.success(["error": NonagonWireMappers.mapLoadError(error)]))
      }
    }
  }

  func rewardItemMap() -> [String: Any?]? {
    if let r = rewardedAd?.adReward { return NonagonWireMappers.toRewardItemMap(r) }
    if let r = rewardedInterstitialAd?.adReward { return NonagonWireMappers.toRewardItemMap(r) }
    return nil
  }

  func responseInfoMap() -> [String: Any?]? {
    let info = interstitialAd?.responseInfo
      ?? rewardedAd?.responseInfo
      ?? rewardedInterstitialAd?.responseInfo
      ?? appOpenAd?.responseInfo
    return NonagonWireMappers.toResponseInfoMap(info)
  }

  func setServerSideVerificationOptions(userId: String?, customData: String?) {
    let options = ServerSideVerificationOptions()
    options.userIdentifier = userId
    options.customRewardString = customData
    rewardedAd?.serverSideVerificationOptions = options
    rewardedInterstitialAd?.serverSideVerificationOptions = options
  }

  func show() {
    DispatchQueue.main.async {
      guard let root = NonagonWireMappers.rootViewController() else {
        self.pigeonApi?.onFailedToShow(
          pigeonInstance: self,
          code: 19,
          domain: NonagonConstants.gadErrorDomain,
          message: "No root UIViewController available to present full-screen ad."
        ) { _ in }
        return
      }

      let paidHandler: (AdValue) -> Void = { [weak self] adValue in
        guard let self = self, let api = self.pigeonApi else { return }
        api.onPaid(
          pigeonInstance: self,
          valueMicros: NonagonWireMappers.toAdValueMicros(adValue),
          precision: NonagonWireMappers.toPrecision(adValue.precision),
          currencyCode: adValue.currencyCode
        ) { _ in }
      }

      if let ad = self.interstitialAd {
        ad.fullScreenContentDelegate = self
        ad.paidEventHandler = paidHandler
        ad.present(from: root)
      } else if let ad = self.rewardedAd {
        ad.fullScreenContentDelegate = self
        ad.paidEventHandler = paidHandler
        ad.present(from: root) { [weak self] in
          guard let self = self else { return }
          let reward = ad.adReward
          self.pigeonApi?.onEarnedReward(
            pigeonInstance: self,
            amount: reward.amount.int64Value,
            type: reward.type
          ) { _ in }
        }
      } else if let ad = self.rewardedInterstitialAd {
        ad.fullScreenContentDelegate = self
        ad.paidEventHandler = paidHandler
        ad.present(from: root) { [weak self] in
          guard let self = self else { return }
          let reward = ad.adReward
          self.pigeonApi?.onEarnedReward(
            pigeonInstance: self,
            amount: reward.amount.int64Value,
            type: reward.type
          ) { _ in }
        }
      } else if let ad = self.appOpenAd {
        ad.fullScreenContentDelegate = self
        ad.paidEventHandler = paidHandler
        ad.present(from: root)
      } else {
        self.pigeonApi?.onFailedToShow(
          pigeonInstance: self,
          code: 15,
          domain: NonagonConstants.gadErrorDomain,
          message: "Full-screen ad is not loaded or already disposed."
        ) { _ in }
      }
    }
  }

  func dispose() {
    interstitialAd = nil
    rewardedAd = nil
    rewardedInterstitialAd = nil
    appOpenAd = nil
  }

  func adWillPresentFullScreenContent(_ ad: FullScreenPresentingAd) {
    pigeonApi?.onShowed(pigeonInstance: self) { _ in }
  }

  func adDidDismissFullScreenContent(_ ad: FullScreenPresentingAd) {
    pigeonApi?.onDismissed(pigeonInstance: self) { _ in }
  }

  func ad(_ ad: FullScreenPresentingAd, didFailToPresentFullScreenContentWithError error: Error) {
    let nsErr = error as NSError
    pigeonApi?.onFailedToShow(
      pigeonInstance: self,
      code: Int64(nsErr.code),
      domain: nsErr.domain,
      message: nsErr.localizedDescription
    ) { _ in }
  }

  func adDidRecordImpression(_ ad: FullScreenPresentingAd) {
    pigeonApi?.onImpression(pigeonInstance: self) { _ in }
  }

  func adDidRecordClick(_ ad: FullScreenPresentingAd) {
    pigeonApi?.onClicked(pigeonInstance: self) { _ in }
  }
}

/// Preloader host covering all 4 1:1 Nonagon full-screen preloaders.
final class PreloaderHost: NSObject {
  var pigeonApi: PigeonApiPreloaderProxy?
  private var adUnitsByKey: [String: String] = [:]

  private func key(_ format: WirePreloadableFormat, _ preloadId: String) -> String {
    "\(format)::\(preloadId)"
  }

  func startPreloading(
    format: WirePreloadableFormat,
    preloadId: String,
    adUnitId: String,
    requestMap: [String: Any?],
    bufferSize: Int64
  ) -> Bool {
    adUnitsByKey[key(format, preloadId)] = adUnitId
    let request = NonagonWireMappers.toRequest(requestMap)
    let config = PreloadConfiguration(adUnitID: adUnitId, request: request, bufferSize: UInt(max(1, bufferSize)))

    switch format {
    case .interstitial:
      InterstitialAdPreloader.shared.preload(with: preloadId, configuration: config)
    case .rewarded:
      RewardedAdPreloader.shared.preload(with: preloadId, configuration: config)
    case .rewardedInterstitial:
      RewardedInterstitialAdPreloader.shared.preload(with: preloadId, configuration: config)
    case .appOpen:
      AppOpenAdPreloader.shared.preload(with: preloadId, configuration: config)
    }
    return true
  }

  func pollPreloadedAd(
    format: WirePreloadableFormat,
    preloadId: String,
    target: FullScreenAdHost
  ) -> [String: Any?]? {
    let adUnitId = adUnitsByKey[key(format, preloadId)] ?? ""
    switch format {
    case .interstitial:
      guard let ad = InterstitialAdPreloader.shared.ad(for: preloadId) else { return nil }
      target.interstitialAd = ad
      return [
        "adUnitId": adUnitId,
        "responseInfo": NonagonWireMappers.toResponseInfoMap(ad.responseInfo),
      ]
    case .rewarded:
      guard let ad = RewardedAdPreloader.shared.ad(for: preloadId) else { return nil }
      target.rewardedAd = ad
      return [
        "adUnitId": adUnitId,
        "responseInfo": NonagonWireMappers.toResponseInfoMap(ad.responseInfo),
        "rewardItem": NonagonWireMappers.toRewardItemMap(ad.adReward),
      ]
    case .rewardedInterstitial:
      guard let ad = RewardedInterstitialAdPreloader.shared.ad(for: preloadId) else { return nil }
      target.rewardedInterstitialAd = ad
      return [
        "adUnitId": adUnitId,
        "responseInfo": NonagonWireMappers.toResponseInfoMap(ad.responseInfo),
        "rewardItem": NonagonWireMappers.toRewardItemMap(ad.adReward),
      ]
    case .appOpen:
      guard let ad = AppOpenAdPreloader.shared.ad(for: preloadId) else { return nil }
      target.appOpenAd = ad
      return [
        "adUnitId": adUnitId,
        "responseInfo": NonagonWireMappers.toResponseInfoMap(ad.responseInfo),
      ]
    }
  }

  func peekResponseInfo(format: WirePreloadableFormat, preloadId: String) -> [String: Any?]? {
    let info: ResponseInfo?
    switch format {
    case .interstitial:
      info = InterstitialAdPreloader.shared.responseInfo(for: preloadId)
    case .rewarded:
      info = RewardedAdPreloader.shared.responseInfo(for: preloadId)
    case .rewardedInterstitial:
      info = RewardedInterstitialAdPreloader.shared.responseInfo(for: preloadId)
    case .appOpen:
      info = AppOpenAdPreloader.shared.responseInfo(for: preloadId)
    }
    return NonagonWireMappers.toResponseInfoMap(info)
  }

  func isAdAvailable(format: WirePreloadableFormat, preloadId: String) -> Bool {
    switch format {
    case .interstitial: return InterstitialAdPreloader.shared.isAdAvailable(for: preloadId)
    case .rewarded: return RewardedAdPreloader.shared.isAdAvailable(for: preloadId)
    case .rewardedInterstitial:
      return RewardedInterstitialAdPreloader.shared.isAdAvailable(for: preloadId)
    case .appOpen: return AppOpenAdPreloader.shared.isAdAvailable(for: preloadId)
    }
  }

  func numAdsAvailable(format: WirePreloadableFormat, preloadId: String) -> Int64 {
    switch format {
    case .interstitial: return Int64(InterstitialAdPreloader.shared.numberOfAdsAvailable(for: preloadId))
    case .rewarded: return Int64(RewardedAdPreloader.shared.numberOfAdsAvailable(for: preloadId))
    case .rewardedInterstitial:
      return Int64(RewardedInterstitialAdPreloader.shared.numberOfAdsAvailable(for: preloadId))
    case .appOpen: return Int64(AppOpenAdPreloader.shared.numberOfAdsAvailable(for: preloadId))
    }
  }

  func destroyPreloader(format: WirePreloadableFormat, preloadId: String) {
    adUnitsByKey.removeValue(forKey: key(format, preloadId))
    switch format {
    case .interstitial: InterstitialAdPreloader.shared.stopPreloading(for: preloadId)
    case .rewarded: RewardedAdPreloader.shared.stopPreloading(for: preloadId)
    case .rewardedInterstitial:
      RewardedInterstitialAdPreloader.shared.stopPreloading(for: preloadId)
    case .appOpen: AppOpenAdPreloader.shared.stopPreloading(for: preloadId)
    }
  }

  func destroyAllPreloaders(format: WirePreloadableFormat) {
    let prefix = "\(format)::"
    adUnitsByKey = adUnitsByKey.filter { !$0.key.hasPrefix(prefix) }
    switch format {
    case .interstitial: InterstitialAdPreloader.shared.stopPreloadingAll()
    case .rewarded: RewardedAdPreloader.shared.stopPreloadingAll()
    case .rewardedInterstitial: RewardedInterstitialAdPreloader.shared.stopPreloadingAll()
    case .appOpen: AppOpenAdPreloader.shared.stopPreloadingAll()
    }
  }
}
