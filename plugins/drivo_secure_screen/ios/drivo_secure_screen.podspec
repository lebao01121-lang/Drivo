Pod::Spec.new do |s|
  s.name             = 'drivo_secure_screen'
  s.version          = '0.1.0'
  s.summary          = 'Drivo native screen security plugin (FLAG_SECURE / iOS App Switcher blur).'
  s.description      = <<-DESC
Drivo Pigeon native plugin protecting sensitive PII and payment QR screens on Android and iOS.
                       DESC
  s.homepage         = 'https://drivo.vn'
  s.license          = { :type => 'Proprietary', :text => 'Copyright Drivo. All rights reserved.' }
  s.author           = { 'Drivo Mobile Team' => 'mobile@drivo.vn' }
  s.source           = { :path => '.' }
  s.source_files     = 'drivo_secure_screen/Sources/drivo_secure_screen/**/*'
  s.dependency 'Flutter'
  s.platform         = :ios, '15.0'
  s.frameworks       = 'UIKit', 'Foundation'
  s.pod_target_xcconfig = { 'DEFINES_MODULE' => 'YES', 'EXCLUDED_ARCHS[sdk=iphonesimulator*]' => 'i386' }
  s.swift_version    = '5.9'
  s.resource_bundles = { 'drivo_secure_screen_privacy' => ['drivo_secure_screen/Sources/drivo_secure_screen/PrivacyInfo.xcprivacy'] }
end
