Pod::Spec.new do |s|
  s.name             = 'google_mobile_ads_ios'
  s.version          = '10.0.0-dev.1'
  s.summary          = 'iOS Nonagon Swift implementation of google_mobile_ads v10.'
  s.description      = 'Post-Play-Services v10 Swift + Pigeon @ProxyApi iOS plugin targeting Google-Mobile-Ads-SDK ~> 13.11 and UserMessagingPlatform.'
  s.homepage         = 'https://github.com/googleads/googleads-mobile-flutter'
  s.license          = { :file => '../LICENSE' }
  s.author           = { 'Google Mobile Ads Team' => 'googleads-mobile-flutter@google.com' }
  s.source           = { :path => '.' }
  s.source_files     = 'google_mobile_ads_ios/Sources/google_mobile_ads_ios/**/*.swift'
  s.dependency 'Flutter'
  s.dependency 'Google-Mobile-Ads-SDK', '~> 13.11'
  s.dependency 'webview_flutter_wkwebview'
  s.ios.deployment_target = '13.0'
  s.swift_version    = '5.9'
  s.static_framework = true
  s.pod_target_xcconfig = { 'DEFINES_MODULE' => 'YES' }

  s.test_spec 'Tests' do |test_spec|
    test_spec.source_files = 'Tests/**/*.swift'
  end
end
