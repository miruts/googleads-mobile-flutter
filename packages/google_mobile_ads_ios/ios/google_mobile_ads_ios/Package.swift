// swift-tools-version: 5.9
import PackageDescription

let package = Package(
  name: "google_mobile_ads_ios",
  platforms: [
    .iOS("13.0")
  ],
  products: [
    .library(name: "google-mobile-ads-ios", targets: ["google_mobile_ads_ios"])
  ],
  dependencies: [
    .package(
      url: "https://github.com/googleads/swift-package-manager-google-mobile-ads",
      from: "13.11.0"
    ),
    .package(name: "webview_flutter_wkwebview", path: "../webview_flutter_wkwebview"),
  ],
  targets: [
    .target(
      name: "google_mobile_ads_ios",
      dependencies: [
        .product(name: "GoogleMobileAds", package: "swift-package-manager-google-mobile-ads"),
        .product(name: "webview-flutter-wkwebview", package: "webview_flutter_wkwebview"),
      ]
    ),
    .testTarget(
      name: "google_mobile_ads_iosTests",
      dependencies: ["google_mobile_ads_ios"],
      path: "../Tests"
    ),
  ]
)
