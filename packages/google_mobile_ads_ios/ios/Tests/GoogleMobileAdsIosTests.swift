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

import GoogleMobileAds
import XCTest
@testable import google_mobile_ads_ios

final class GoogleMobileAdsIosTests: XCTestCase {

  func testUnifiedRequestDispatchesToAdManagerRequestWhenOptionsPresent() {
    let adMobReq = NonagonWireMappers.toRequest([
      "keywords": ["flutter", "ads"],
      "nonPersonalizedAds": true,
    ])
    XCTAssertFalse(adMobReq is AdManagerRequest)
    XCTAssertEqual(adMobReq.requestAgent, NonagonConstants.requestAgent)

    let gamReq = NonagonWireMappers.toRequest([
      "adManager": [
        "customTargeting": ["tier": "pro"],
        "publisherProvidedId": "ppid-ios-1",
      ]
    ])
    XCTAssertTrue(gamReq is AdManagerRequest)
    XCTAssertEqual((gamReq as? AdManagerRequest)?.publisherProvidedID, "ppid-ios-1")
  }

  func testPreflightFlagsMissingApplicationIdentifier() {
    let report = NonagonWireMappers.buildPreflightReport(bundle: Bundle(for: Self.self))
    XCTAssertFalse(report.hasApplicationId)
    XCTAssertTrue(report.issues.contains(where: { $0.code == "missing_ios_app_id" }))
  }

  func testNativeStyleTokensRespectDarkModeAndCornerRadius() {
    let tokens = NativeStyleTokens.fromMap([
      "cornerRadius": 16.0,
      "ctaCornerRadius": 24.0,
      "isDarkMode": true,
    ])
    XCTAssertEqual(tokens.cornerRadius, 16.0)
    XCTAssertEqual(tokens.ctaCornerRadius, 24.0)
  }
}
