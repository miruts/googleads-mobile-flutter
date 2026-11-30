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

import Foundation
import GoogleMobileAds
import UIKit
import UserMessagingPlatform

enum NonagonConstants {
  static let pluginVersion = "10.0.0"
  static let requestAgent = "Flutter-GMA-\(pluginVersion)"
  static let platformViewType = "plugins.flutter.io/google_mobile_ads_v10/ad_view"
  static let gadErrorDomain = "com.google.admob"
  static let umpErrorDomain = "com.google.ump"
}

/// Optional escape hatch for custom native ad views registered in `AppDelegate`.
public protocol NativeAdFactory: AnyObject {
  func createNativeAd(
    _ nativeAd: NativeAd,
    customOptions: [String: Any?]?
  ) -> NativeAdView?
}

/// Maps Nonagon iOS error codes and response metadata to wire payloads.
enum NonagonWireMappers {
  static func mapLoadError(_ error: NSError) -> [String: Any?] {
    let responseInfo = error.userInfo[GADErrorUserInfoKeyResponseInfo] as? ResponseInfo
    return [
      "code": error.code,
      "domain": error.domain,
      "message": error.localizedDescription,
      "responseInfo": toResponseInfoMap(responseInfo),
    ]
  }

  static func toAdValueMicros(_ adValue: AdValue) -> Int64 {
    return adValue.value.multiplying(byPowerOf10: 6).int64Value
  }

  static func toPrecision(_ precision: AdValuePrecision) -> WireValuePrecision {
    switch precision {
    case .estimated:
      return .estimated
    case .publisherProvided:
      return .publisherProvided
    case .precise:
      return .precise
    case .unknown:
      return .unknown
    @unknown default:
      return .unknown
    }
  }

  static func toRewardItemMap(_ reward: AdReward?) -> [String: Any?]? {
    guard let reward = reward else { return nil }
    return [
      "amount": reward.amount.intValue,
      "type": reward.type,
    ]
  }

  static func toResponseInfoMap(_ info: ResponseInfo?) -> [String: Any?]? {
    guard let info = info else { return nil }
    var extrasMap: [String: String] = [:]
    for (k, v) in info.extrasDictionary {
      extrasMap[k] = "\(v)"
    }
    return [
      "responseId": info.responseIdentifier,
      "mediationAdapterClassName": info.loadedAdNetworkResponseInfo?.adNetworkClassName,
      "adapterResponses": info.adNetworkInfoArray.map(toAdapterResponseMap),
      "loadedAdapterResponseInfo": info.loadedAdNetworkResponseInfo.map(toAdapterResponseMap),
      "responseExtras": extrasMap,
    ]
  }

  private static func toAdapterResponseMap(_ adapter: AdNetworkResponseInfo) -> [String: Any?] {
    var creds: [String: String] = [:]
    for (k, v) in adapter.credentials {
      creds[k] = "\(v)"
    }
    var errMap: [String: Any?]? = nil
    if let err = adapter.error as NSError? {
      errMap = [
        "code": err.code,
        "domain": err.domain,
        "message": err.localizedDescription,
      ]
    }
    // Normalize iOS TimeInterval seconds to integer milliseconds for 1:1 Android parity.
    let latencyMs = Int64((adapter.latency * 1000.0).rounded())
    return [
      "adapterClassName": adapter.adNetworkClassName,
      "latencyMillis": latencyMs,
      "adSourceName": adapter.adSourceName ?? "",
      "adSourceId": adapter.adSourceID ?? "",
      "adSourceInstanceName": adapter.adSourceInstanceName ?? "",
      "adSourceInstanceId": adapter.adSourceInstanceID ?? "",
      "credentials": creds,
      "error": errMap,
    ]
  }

  static func toWireInitializationStatus(_ status: InitializationStatus) -> WireInitializationStatus {
    var mapped: [String: WireAdapterInitStatus] = [:]
    for (key, adapter) in status.adapterStatusesByClassName {
      let isReady = adapter.state == .ready
      mapped[key] = WireAdapterInitStatus(
        state: isReady ? .ready : .notReady,
        statusDescription: adapter.description,
        latencyMillis: Int64((adapter.latency * 1000.0).rounded())
      )
    }
    return WireInitializationStatus(adapterStatuses: mapped)
  }

  static func applyRequestConfiguration(_ config: WireRequestConfiguration) {
    let rc = MobileAds.shared.requestConfiguration
    switch config.maxAdContentRating {
    case .g:
      rc.maxAdContentRating = .general
    case .pg:
      rc.maxAdContentRating = .parentalGuidance
    case .t:
      rc.maxAdContentRating = .teen
    case .ma:
      rc.maxAdContentRating = .matureAudience
    case .unspecified:
      rc.maxAdContentRating = nil
    }

    switch config.ageRestrictedTreatment {
    case .child:
      rc.tagForChildDirectedTreatment = NSNumber(value: true)
      rc.tagForUnderAgeOfConsent = NSNumber(value: true)
    case .teen:
      rc.tagForChildDirectedTreatment = NSNumber(value: false)
      rc.tagForUnderAgeOfConsent = NSNumber(value: true)
    case .unspecified:
      rc.tagForChildDirectedTreatment = nil
      rc.tagForUnderAgeOfConsent = nil
    }

    switch config.publisherPrivacyPersonalizationState {
    case .enabled:
      rc.publisherPrivacyPersonalizationState = .enabled
    case .disabled:
      rc.publisherPrivacyPersonalizationState = .disabled
    case .defaultState:
      rc.publisherPrivacyPersonalizationState = .default
    }

    rc.testDeviceIdentifiers = config.testDeviceIds
  }

  static func currentWireRequestConfiguration() -> WireRequestConfiguration {
    let rc = MobileAds.shared.requestConfiguration
    let rating: WireMaxAdContentRating
    switch rc.maxAdContentRating {
    case .general: rating = .g
    case .parentalGuidance: rating = .pg
    case .teen: rating = .t
    case .matureAudience: rating = .ma
    default: rating = .unspecified
    }

    let age: WireAgeRestrictedTreatment
    if rc.tagForChildDirectedTreatment?.boolValue == true {
      age = .child
    } else if rc.tagForUnderAgeOfConsent?.boolValue == true {
      age = .teen
    } else {
      age = .unspecified
    }

    let privacy: WirePublisherPrivacyPersonalizationState
    switch rc.publisherPrivacyPersonalizationState {
    case .enabled: privacy = .enabled
    case .disabled: privacy = .disabled
    default: privacy = .defaultState
    }

    return WireRequestConfiguration(
      maxAdContentRating: rating,
      ageRestrictedTreatment: age,
      testDeviceIds: rc.testDeviceIdentifiers ?? [],
      publisherPrivacyPersonalizationState: privacy
    )
  }

  /// Dispatches cleanly to `AdManagerRequest` (`GAMRequest`) when GAM options are present,
  /// otherwise returns a standard `Request` (`GADRequest`).
  static func toRequest(_ requestMap: [String: Any?]) -> Request {
    let adManagerMap = requestMap["adManager"] as? [String: Any?]
    let request: Request
    if let adManager = adManagerMap {
      let gam = AdManagerRequest()
      var targeting: [String: Any] = [:]
      if let singles = adManager["customTargeting"] as? [String: String] {
        for (k, v) in singles { targeting[k] = v }
      }
      if let lists = adManager["customTargetingLists"] as? [String: [String]] {
        for (k, v) in lists { targeting[k] = v }
      }
      if !targeting.isEmpty {
        gam.customTargeting = targeting
      }
      if let ppid = adManager["publisherProvidedId"] as? String {
        gam.publisherProvidedID = ppid
      }
      if let exclusions = adManager["categoryExclusions"] as? [String], !exclusions.isEmpty {
        gam.categoryExclusions = exclusions
      }
      request = gam
    } else {
      request = Request()
    }

    if let keywords = requestMap["keywords"] as? [String], !keywords.isEmpty {
      request.keywords = keywords
    }
    if let contentUrl = requestMap["contentUrl"] as? String {
      request.contentURL = contentUrl
    }
    if let neighbors = requestMap["neighboringContentUrls"] as? [String], !neighbors.isEmpty {
      request.neighboringContentURLStrings = neighbors
    }
    if let placementId = (requestMap["placementId"] as? NSNumber)?.int64Value {
      request.placementID = placementId
    }

    var googleExtras: [String: Any] = [:]
    if let extras = requestMap["adMobExtras"] as? [String: String] {
      for (k, v) in extras { googleExtras[k] = v }
    }
    if (requestMap["nonPersonalizedAds"] as? Bool) == true {
      googleExtras["npa"] = "1"
    }
    if !googleExtras.isEmpty {
      let extras = Extras()
      extras.additionalParameters = googleExtras
      request.register(extras)
    }

    request.requestAgent = NonagonConstants.requestAgent
    return request
  }

  static func isAdManagerRequest(_ requestMap: [String: Any?]) -> Bool {
    return requestMap["adManager"] != nil
  }

  static func toAdSize(_ map: [String: Any?]) -> AdSize {
    let width = CGFloat((map["width"] as? NSNumber)?.doubleValue ?? 320.0)
    let height = CGFloat((map["height"] as? NSNumber)?.doubleValue ?? 50.0)
    let type = map["type"] as? String ?? "standard"
    let orientation = map["orientation"] as? String ?? "current"
    let maxHeight = (map["maxHeight"] as? NSNumber)?.doubleValue

    switch type {
    case "fluid":
      return AdSizeFluid
    case "largeAnchoredAdaptive":
      switch orientation {
      case "portrait":
        return portraitAnchoredAdaptiveBanner(width: width)
      case "landscape":
        return landscapeAnchoredAdaptiveBanner(width: width)
      default:
        return largeAnchoredAdaptiveBanner(width: width)
      }
    case "inlineAdaptive":
      if let maxH = maxHeight {
        return inlineAdaptiveBanner(width: width, maxHeight: CGFloat(maxH))
      }
      switch orientation {
      case "portrait":
        return portraitInlineAdaptiveBanner(width: width)
      case "landscape":
        return landscapeInlineAdaptiveBanner(width: width)
      default:
        return currentOrientationInlineAdaptiveBanner(width: width)
      }
    default:
      return adSizeFor(cgSize: CGSize(width: width, height: height))
    }
  }

  static func toAdSizeMap(_ size: AdSize) -> [String: Any?] {
    return [
      "width": Int(size.size.width.rounded()),
      "height": Int(size.size.height.rounded()),
      "type": isAdSizeEqualToSize(size1: size, size2: AdSizeFluid) ? "fluid" : "standard",
      "orientation": "current",
    ]
  }

  static func toWireConsentStatus(_ status: ConsentStatus) -> WireConsentStatus {
    switch status {
    case .notRequired: return .notRequired
    case .required: return .required
    case .obtained: return .obtained
    case .unknown: return .unknown
    @unknown default: return .unknown
    }
  }

  static func toWirePrivacyStatus(
    _ status: PrivacyOptionsRequirementStatus
  ) -> WirePrivacyOptionsStatus {
    switch status {
    case .notRequired: return .notRequired
    case .required: return .required
    case .unknown: return .unknown
    @unknown default: return .unknown
    }
  }

  static func rootViewController() -> UIViewController? {
    let scenes = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
    let keyWindow = scenes.flatMap { $0.windows }.first(where: { $0.isKeyWindow })
      ?? scenes.flatMap { $0.windows }.first
    var top = keyWindow?.rootViewController
    while let presented = top?.presentedViewController {
      top = presented
    }
    return top
  }

  static func buildPreflightReport(bundle: Bundle = .main) -> WirePreflightReport {
    let appId = bundle.object(forInfoDictionaryKey: "GADApplicationIdentifier") as? String
    let skItems = bundle.object(forInfoDictionaryKey: "SKAdNetworkItems") as? [[String: Any]] ?? []
    var issues: [WirePreflightIssue] = []

    if appId == nil || appId!.isEmpty {
      issues.append(
        WirePreflightIssue(
          code: "missing_ios_app_id",
          severity: .error,
          message: "Missing GADApplicationIdentifier in Info.plist.",
          remediation: "Add <key>GADApplicationIdentifier</key><string>ca-app-pub-...</string> to ios/Runner/Info.plist."
        )
      )
    } else if !appId!.hasPrefix("ca-app-pub-") || !appId!.contains("~") {
      issues.append(
        WirePreflightIssue(
          code: "malformed_ios_app_id",
          severity: .warning,
          message: "GADApplicationIdentifier \"\(appId!)\" does not match expected ca-app-pub-XXXX~YYYY format.",
          remediation: "Verify your AdMob App ID (uses '~', not '/') in Info.plist."
        )
      )
    }

    if skItems.isEmpty {
      issues.append(
        WirePreflightIssue(
          code: "missing_skadnetwork_items",
          severity: .warning,
          message: "No SKAdNetworkItems declared in Info.plist.",
          remediation: "Add Google's SKAdNetworkIdentifier entries to Info.plist for iOS attribution."
        )
      )
    }

    return WirePreflightReport(
      hasApplicationId: appId != nil && !appId!.isEmpty,
      applicationId: appId,
      skAdNetworkCount: Int64(skItems.count),
      issues: issues
    )
  }
}
