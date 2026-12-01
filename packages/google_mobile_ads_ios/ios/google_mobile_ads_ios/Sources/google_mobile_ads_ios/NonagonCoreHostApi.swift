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
import UserMessagingPlatform
import WebKit

/// Pure Swift async/await Nonagon iOS & UMP core host implementation.
final class NonagonCoreHostApiImpl: GoogleAdsCoreHostApi {
  private let coreFlutterApi: GoogleAdsCoreFlutterApi

  init(coreFlutterApi: GoogleAdsCoreFlutterApi) {
    self.coreFlutterApi = coreFlutterApi
  }

  @MainActor
  func initialize(
    requestConfiguration: WireRequestConfiguration?,
    disableMediationAdapterInitialization: Bool
  ) async throws {
    let preflight = NonagonWireMappers.buildPreflightReport()
    if !preflight.hasApplicationId {
      throw GoogleAdsPigeonError(
        code: "app_id_missing",
        message: "Missing GADApplicationIdentifier in Info.plist.",
        details: NonagonConstants.gadErrorDomain
      )
    }

    if let config = requestConfiguration {
      NonagonWireMappers.applyRequestConfiguration(config)
    }
    if disableMediationAdapterInitialization {
      MobileAds.shared.disableMediationInitialization()
    }

    let flutterApi = coreFlutterApi
    MobileAds.shared.start { status in
      let wireStatus = NonagonWireMappers.toWireInitializationStatus(status)
      Task { @MainActor in
        try? await flutterApi.onAdaptersInitialized(status: wireStatus)
      }
    }
  }

  func runPreflightCheck() throws -> WirePreflightReport {
    return NonagonWireMappers.buildPreflightReport()
  }

  func getVersionString() throws -> String {
    return string(for: MobileAds.shared.versionNumber)
  }

  func updateRequestConfiguration(configuration: WireRequestConfiguration) throws {
    NonagonWireMappers.applyRequestConfiguration(configuration)
  }

  func getRequestConfiguration() throws -> WireRequestConfiguration {
    return NonagonWireMappers.currentWireRequestConfiguration()
  }

  func setAppMuted(muted: Bool) throws {
    MobileAds.shared.isApplicationMuted = muted
  }

  func setAppVolume(volume: Double) throws {
    MobileAds.shared.applicationVolume = Float(volume)
  }

  func disableMediationInitialization() throws {
    MobileAds.shared.disableMediationInitialization()
  }

  @MainActor
  func openAdInspector() async throws {
    guard let root = NonagonWireMappers.rootViewController() else {
      throw GoogleAdsPigeonError(
        code: "19",
        message: "No root UIViewController available to present Ad Inspector.",
        details: NonagonConstants.gadErrorDomain
      )
    }
    try await MobileAds.shared.presentAdInspector(from: root)
  }

  func openDebugMenu(adUnitId: String) throws {
    DispatchQueue.main.async {
      guard let root = NonagonWireMappers.rootViewController() else { return }
      let controller = DebugOptionsViewController(adUnitID: adUnitId)
      root.present(controller, animated: true)
    }
  }

  func registerWebView(webViewId: Int64) throws {
    // Bridges to `webview_flutter_wkwebview` when a WKWebView instance is active.
    _ = webViewId
  }

  func resolveLargeAnchoredAdaptiveBannerSize(
    width: Int64,
    orientation: WireAdOrientation
  ) throws -> WireAdSize {
    let w = CGFloat(width)
    let size: AdSize
    switch orientation {
    case .portrait:
      size = portraitAnchoredAdaptiveBanner(width: w)
    case .landscape:
      size = landscapeAnchoredAdaptiveBanner(width: w)
    case .current:
      size = largeAnchoredAdaptiveBanner(width: w)
    }
    return WireAdSize(
      width: Int64(size.size.width.rounded()),
      height: Int64(size.size.height.rounded()),
      type: .largeAnchoredAdaptive,
      orientation: orientation,
      maxHeight: nil
    )
  }

  func resolveInlineAdaptiveBannerSize(
    width: Int64,
    orientation: WireAdOrientation,
    maxHeight: Int64?
  ) throws -> WireAdSize {
    let w = CGFloat(width)
    let size: AdSize
    if let maxH = maxHeight {
      size = inlineAdaptiveBanner(width: w, maxHeight: CGFloat(maxH))
    } else {
      switch orientation {
      case .portrait:
        size = portraitInlineAdaptiveBanner(width: w)
      case .landscape:
        size = landscapeInlineAdaptiveBanner(width: w)
      case .current:
        size = currentOrientationInlineAdaptiveBanner(width: w)
      }
    }
    return WireAdSize(
      width: Int64(size.size.width.rounded()),
      height: Int64(size.size.height.rounded()),
      type: .inlineAdaptive,
      orientation: orientation,
      maxHeight: maxHeight
    )
  }

  @MainActor
  func requestConsentInfoUpdate(options: WireConsentRequestOptions) async throws {
    let params = RequestParameters()
    params.isTaggedForUnderAgeOfConsent = options.tagForUnderAgeOfConsent
    if options.debugGeography != .disabled || !options.testDeviceHashedIds.isEmpty {
      let debug = DebugSettings()
      switch options.debugGeography {
      case .eea: debug.geography = .EEA
      case .regulatedUsState: debug.geography = .regulatedUSState
      case .other: debug.geography = .other
      case .disabled: debug.geography = .disabled
      }
      debug.testDeviceIdentifiers = options.testDeviceHashedIds
      params.debugSettings = debug
    }
    do {
      try await ConsentInformation.shared.requestConsentInfoUpdate(with: params)
    } catch let error as NSError {
      throw GoogleAdsPigeonError(
        code: "\(error.code)",
        message: error.localizedDescription,
        details: NonagonConstants.umpErrorDomain
      )
    }
  }

  @MainActor
  func loadAndShowConsentFormIfRequired() async throws {
    guard let root = NonagonWireMappers.rootViewController() else {
      throw GoogleAdsPigeonError(
        code: "7",
        message: "No root UIViewController available to present consent form.",
        details: NonagonConstants.umpErrorDomain
      )
    }
    do {
      try await ConsentForm.loadAndPresentIfRequired(from: root)
    } catch let error as NSError {
      throw GoogleAdsPigeonError(
        code: "\(error.code)",
        message: error.localizedDescription,
        details: NonagonConstants.umpErrorDomain
      )
    }
  }

  @MainActor
  func showPrivacyOptionsForm() async throws {
    guard let root = NonagonWireMappers.rootViewController() else {
      throw GoogleAdsPigeonError(
        code: "7",
        message: "No root UIViewController available to present privacy options form.",
        details: NonagonConstants.umpErrorDomain
      )
    }
    do {
      try await ConsentForm.presentPrivacyOptionsForm(from: root)
    } catch let error as NSError {
      throw GoogleAdsPigeonError(
        code: "\(error.code)",
        message: error.localizedDescription,
        details: NonagonConstants.umpErrorDomain
      )
    }
  }

  func canRequestAds() throws -> Bool {
    return ConsentInformation.shared.canRequestAds
  }

  func getConsentStatus() throws -> WireConsentStatus {
    return NonagonWireMappers.toWireConsentStatus(ConsentInformation.shared.consentStatus)
  }

  func getPrivacyOptionsRequirementStatus() throws -> WirePrivacyOptionsStatus {
    return NonagonWireMappers.toWirePrivacyStatus(
      ConsentInformation.shared.privacyOptionsRequirementStatus
    )
  }

  func resetConsent() throws {
    ConsentInformation.shared.reset()
  }
}
