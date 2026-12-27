Pod::Spec.new do |s|
  s.name             = 'drivo_ekyc'
  s.version          = '0.2.0'
  s.summary          = 'Drivo native eKYC NFC CCCD, ICAO 9303 e-Passport, and Liveness plugin.'
  s.description      = <<-DESC
Drivo Pigeon native plugin wrapping vendor eKYC SDKs (VNPT/FPT.AI/Kalapa), CoreNFC ISO7816 (AID A0000002471001) ICAO 9303 e-Passport & CCCD chip reading, and sandbox BAC/PACE simulator.
                       DESC
  s.homepage         = 'https://drivo.vn'
  s.license          = { :type => 'Proprietary', :text => 'Copyright Drivo. All rights reserved.' }
  s.author           = { 'Drivo Mobile Team' => 'mobile@drivo.vn' }
  s.source           = { :path => '.' }
  s.source_files     = 'drivo_ekyc/Sources/drivo_ekyc/**/*'
  s.dependency 'Flutter'
  s.platform         = :ios, '15.0'
  s.frameworks       = 'CoreNFC', 'UIKit', 'Foundation'
  s.pod_target_xcconfig = { 'DEFINES_MODULE' => 'YES', 'EXCLUDED_ARCHS[sdk=iphonesimulator*]' => 'i386' }
  s.swift_version    = '5.9'
  s.resource_bundles = { 'drivo_ekyc_privacy' => ['drivo_ekyc/Sources/drivo_ekyc/PrivacyInfo.xcprivacy'] }
end
