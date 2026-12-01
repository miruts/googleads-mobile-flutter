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
import UIKit

/// Post-Play-Services v10 iOS plugin targeting Nonagon Swift (`GoogleMobileAds` 13.11+)
/// over Pigeon `@ProxyApi`.
public final class GoogleMobileAdsIosPlugin: NSObject, FlutterPlugin {
  private static var nativeAdFactories: [String: NativeAdFactory] = [:]

  private let proxyRegistrar: GoogleAdsApiPigeonProxyApiRegistrar
  private let coreFlutterApi: GoogleAdsCoreFlutterApi

  public static func register(with registrar: FlutterPluginRegistrar) {
    let instance = GoogleMobileAdsIosPlugin(messenger: registrar.messenger())
    let coreApi = NonagonCoreHostApiImpl(coreFlutterApi: instance.coreFlutterApi)
    GoogleAdsCoreHostApiSetup.setUp(binaryMessenger: registrar.messenger(), api: coreApi)
    instance.proxyRegistrar.setUp()

    let viewFactory = AdProxyPlatformViewFactory(instanceManager: instance.proxyRegistrar.instanceManager)
    registrar.register(viewFactory, withId: NonagonConstants.platformViewType)
    registrar.publish(instance)
  }

  public static func registerNativeAdFactory(
    _ factory: NativeAdFactory,
    forId factoryId: String
  ) -> Bool {
    guard nativeAdFactories[factoryId] == nil else { return false }
    nativeAdFactories[factoryId] = factory
    return true
  }

  public static func unregisterNativeAdFactory(forId factoryId: String) -> NativeAdFactory? {
    return nativeAdFactories.removeValue(forKey: factoryId)
  }

  private init(messenger: FlutterBinaryMessenger) {
    let delegate = NonagonProxyApiDelegate(
      nativeFactoryProvider: { factoryId in GoogleMobileAdsIosPlugin.nativeAdFactories[factoryId] }
    )
    self.proxyRegistrar = GoogleAdsApiPigeonProxyApiRegistrar(
      binaryMessenger: messenger,
      apiDelegate: delegate
    )
    self.coreFlutterApi = GoogleAdsCoreFlutterApi(binaryMessenger: messenger)
    super.init()

    NotificationCenter.default.addObserver(
      self,
      selector: #selector(handleWillEnterForeground),
      name: UIApplication.willEnterForegroundNotification,
      object: nil
    )
    NotificationCenter.default.addObserver(
      self,
      selector: #selector(handleDidEnterBackground),
      name: UIApplication.didEnterBackgroundNotification,
      object: nil
    )
  }

  deinit {
    NotificationCenter.default.removeObserver(self)
  }

  @objc private func handleWillEnterForeground() {
    let flutterApi = coreFlutterApi
    Task { @MainActor in
      try? await flutterApi.onAppStateChanged(state: .foreground)
    }
  }

  @objc private func handleDidEnterBackground() {
    let flutterApi = coreFlutterApi
    Task { @MainActor in
      try? await flutterApi.onAppStateChanged(state: .background)
    }
  }
}

private final class NonagonProxyApiDelegate: GoogleAdsApiPigeonProxyApiDelegate {
  private let nativeFactoryProvider: (String) -> NativeAdFactory?

  init(nativeFactoryProvider: @escaping (String) -> NativeAdFactory?) {
    self.nativeFactoryProvider = nativeFactoryProvider
  }

  func pigeonApiBannerAdProxy(_ registrar: GoogleAdsApiPigeonProxyApiRegistrar) -> PigeonApiBannerAdProxy {
    return PigeonApiBannerAdProxy(pigeonRegistrar: registrar, delegate: BannerDelegate())
  }

  func pigeonApiNativeAdProxy(_ registrar: GoogleAdsApiPigeonProxyApiRegistrar) -> PigeonApiNativeAdProxy {
    return PigeonApiNativeAdProxy(
      pigeonRegistrar: registrar,
      delegate: NativeDelegate(factoryProvider: nativeFactoryProvider)
    )
  }

  func pigeonApiFullScreenAdProxy(_ registrar: GoogleAdsApiPigeonProxyApiRegistrar) -> PigeonApiFullScreenAdProxy {
    return PigeonApiFullScreenAdProxy(pigeonRegistrar: registrar, delegate: FullScreenDelegate())
  }

  func pigeonApiPreloaderProxy(_ registrar: GoogleAdsApiPigeonProxyApiRegistrar) -> PigeonApiPreloaderProxy {
    return PigeonApiPreloaderProxy(pigeonRegistrar: registrar, delegate: PreloaderDelegate())
  }
}

private final class BannerDelegate: PigeonApiDelegateBannerAdProxy {
  func pigeonDefaultConstructor(pigeonApi: PigeonApiBannerAdProxy) throws -> BannerAdHost {
    let host = BannerAdHost()
    host.pigeonApi = pigeonApi
    return host
  }

  func load(
    pigeonApi: PigeonApiBannerAdProxy,
    pigeonInstance: BannerAdHost,
    adUnitId: String,
    sizes: [[String: Any?]],
    request: [String: Any?],
    completion: @escaping (Result<[String: Any?], Error>) -> Void
  ) {
    pigeonInstance.pigeonApi = pigeonApi
    pigeonInstance.load(adUnitId: adUnitId, sizes: sizes, requestMap: request, completion: completion)
  }

  func disposeAd(pigeonApi: PigeonApiBannerAdProxy, pigeonInstance: BannerAdHost) throws {
    pigeonInstance.dispose()
  }
}

private final class NativeDelegate: PigeonApiDelegateNativeAdProxy {
  private let factoryProvider: (String) -> NativeAdFactory?

  init(factoryProvider: @escaping (String) -> NativeAdFactory?) {
    self.factoryProvider = factoryProvider
  }

  func pigeonDefaultConstructor(pigeonApi: PigeonApiNativeAdProxy) throws -> NativeAdHost {
    let host = NativeAdHost()
    host.pigeonApi = pigeonApi
    host.nativeFactoryProvider = factoryProvider
    return host
  }

  func load(
    pigeonApi: PigeonApiNativeAdProxy,
    pigeonInstance: NativeAdHost,
    adUnitId: String,
    request: [String: Any?],
    options: [String: Any?],
    template: WireNativeTemplate?,
    style: [String: Any?]?,
    factoryId: String?,
    customOptions: [String: Any?]?,
    initialWidth: Double?,
    completion: @escaping (Result<[String: Any?], Error>) -> Void
  ) {
    pigeonInstance.pigeonApi = pigeonApi
    pigeonInstance.nativeFactoryProvider = factoryProvider
    pigeonInstance.load(
      adUnitId: adUnitId,
      requestMap: request,
      optionsMap: options,
      template: template,
      style: style,
      factoryId: factoryId,
      customOptions: customOptions,
      initialWidth: initialWidth,
      completion: completion
    )
  }

  func measureHeight(
    pigeonApi: PigeonApiNativeAdProxy,
    pigeonInstance: NativeAdHost,
    width: Double
  ) throws -> Double? {
    return pigeonInstance.measureHeight(width: width)
  }

  func disposeAd(pigeonApi: PigeonApiNativeAdProxy, pigeonInstance: NativeAdHost) throws {
    pigeonInstance.dispose()
  }
}

private final class FullScreenDelegate: PigeonApiDelegateFullScreenAdProxy {
  func pigeonDefaultConstructor(pigeonApi: PigeonApiFullScreenAdProxy) throws -> FullScreenAdHost {
    let host = FullScreenAdHost()
    host.pigeonApi = pigeonApi
    return host
  }

  func load(
    pigeonApi: PigeonApiFullScreenAdProxy,
    pigeonInstance: FullScreenAdHost,
    format: WireAdFormat,
    adUnitId: String,
    request: [String: Any?],
    completion: @escaping (Result<[String: Any?], Error>) -> Void
  ) {
    pigeonInstance.pigeonApi = pigeonApi
    pigeonInstance.load(format: format, adUnitId: adUnitId, requestMap: request, completion: completion)
  }

  func getRewardItem(pigeonApi: PigeonApiFullScreenAdProxy, pigeonInstance: FullScreenAdHost) throws -> [String: Any?]? {
    return pigeonInstance.rewardItemMap()
  }

  func getResponseInfo(pigeonApi: PigeonApiFullScreenAdProxy, pigeonInstance: FullScreenAdHost) throws -> [String: Any?]? {
    return pigeonInstance.responseInfoMap()
  }

  func setImmersiveMode(pigeonApi: PigeonApiFullScreenAdProxy, pigeonInstance: FullScreenAdHost, enabled: Bool) throws {
    // Android-only display flag; no-op on iOS.
  }

  func setServerSideVerificationOptions(
    pigeonApi: PigeonApiFullScreenAdProxy,
    pigeonInstance: FullScreenAdHost,
    userId: String?,
    customData: String?
  ) throws {
    pigeonInstance.setServerSideVerificationOptions(userId: userId, customData: customData)
  }

  func show(pigeonApi: PigeonApiFullScreenAdProxy, pigeonInstance: FullScreenAdHost) throws {
    pigeonInstance.pigeonApi = pigeonApi
    pigeonInstance.show()
  }

  func disposeAd(pigeonApi: PigeonApiFullScreenAdProxy, pigeonInstance: FullScreenAdHost) throws {
    pigeonInstance.dispose()
  }
}

private final class PreloaderDelegate: PigeonApiDelegatePreloaderProxy {
  func pigeonDefaultConstructor(pigeonApi: PigeonApiPreloaderProxy) throws -> PreloaderHost {
    let host = PreloaderHost()
    host.pigeonApi = pigeonApi
    return host
  }

  func startPreloading(
    pigeonApi: PigeonApiPreloaderProxy,
    pigeonInstance: PreloaderHost,
    format: WirePreloadableFormat,
    preloadId: String,
    adUnitId: String,
    request: [String: Any?],
    bufferSize: Int64
  ) throws -> Bool {
    pigeonInstance.pigeonApi = pigeonApi
    return pigeonInstance.startPreloading(
      format: format,
      preloadId: preloadId,
      adUnitId: adUnitId,
      requestMap: request,
      bufferSize: bufferSize
    )
  }

  func pollPreloadedAd(
    pigeonApi: PigeonApiPreloaderProxy,
    pigeonInstance: PreloaderHost,
    format: WirePreloadableFormat,
    preloadId: String,
    target: FullScreenAdHost
  ) throws -> [String: Any?]? {
    return pigeonInstance.pollPreloadedAd(format: format, preloadId: preloadId, target: target)
  }

  func peekPreloadedResponseInfo(
    pigeonApi: PigeonApiPreloaderProxy,
    pigeonInstance: PreloaderHost,
    format: WirePreloadableFormat,
    preloadId: String
  ) throws -> [String: Any?]? {
    return pigeonInstance.peekResponseInfo(format: format, preloadId: preloadId)
  }

  func isPreloadedAdAvailable(
    pigeonApi: PigeonApiPreloaderProxy,
    pigeonInstance: PreloaderHost,
    format: WirePreloadableFormat,
    preloadId: String
  ) throws -> Bool {
    return pigeonInstance.isAdAvailable(format: format, preloadId: preloadId)
  }

  func getNumPreloadedAdsAvailable(
    pigeonApi: PigeonApiPreloaderProxy,
    pigeonInstance: PreloaderHost,
    format: WirePreloadableFormat,
    preloadId: String
  ) throws -> Int64 {
    return pigeonInstance.numAdsAvailable(format: format, preloadId: preloadId)
  }

  func destroyPreloader(
    pigeonApi: PigeonApiPreloaderProxy,
    pigeonInstance: PreloaderHost,
    format: WirePreloadableFormat,
    preloadId: String
  ) throws {
    pigeonInstance.destroyPreloader(format: format, preloadId: preloadId)
  }

  func destroyAllPreloaders(
    pigeonApi: PigeonApiPreloaderProxy,
    pigeonInstance: PreloaderHost,
    format: WirePreloadableFormat
  ) throws {
    pigeonInstance.destroyAllPreloaders(format: format)
  }
}

private final class AdProxyPlatformViewFactory: NSObject, FlutterPlatformViewFactory {
  private let instanceManager: GoogleAdsApiPigeonInstanceManager

  init(instanceManager: GoogleAdsApiPigeonInstanceManager) {
    self.instanceManager = instanceManager
    super.init()
  }

  func createArgsCodec() -> FlutterMessageCodec & NSObjectProtocol {
    return FlutterStandardMessageCodec.sharedInstance()
  }

  func create(
    withFrame frame: CGRect,
    viewIdentifier viewId: Int64,
    arguments args: Any?
  ) -> FlutterPlatformView {
    guard let identifier = (args as? NSNumber)?.int64Value,
          let provider: AdPlatformViewProviding = instanceManager.instance(forIdentifier: identifier),
          let adView = provider.platformAdView else {
      return StaticPlatformView(view: UIView(frame: frame))
    }
    return StaticPlatformView(view: adView)
  }
}

private final class StaticPlatformView: NSObject, FlutterPlatformView {
  private let hostedView: UIView

  init(view: UIView) {
    self.hostedView = view
    super.init()
  }

  func view() -> UIView { hostedView }
}
