Pod::Spec.new do |s|
  s.name             = 'drivo_key_access'
  s.version          = '0.3.0'
  s.summary          = 'Drivo V2.0 Tier-2 BLE IoT Digital Key & V1.5 Tier-1 Smart Key-box plugin.'
  s.description      = <<-DESC
Drivo Pigeon native plugin providing V2.0 Tier-2 BLE IoT Digital Key (Secure Enclave ECDSA P-256, Challenge-Response anti-replay, offline basement handover signing) and V1.5 Tier-1 Smart Key-box RAM-only PIN sessions.
                       DESC
  s.homepage         = 'https://drivo.vn'
  s.license          = { :type => 'Proprietary', :text => 'Copyright Drivo. All rights reserved.' }
  s.author           = { 'Drivo Mobile Team' => 'mobile@drivo.vn' }
  s.source           = { :path => '.' }
  s.source_files     = 'drivo_key_access/Sources/drivo_key_access/**/*'
  s.dependency 'Flutter'
  s.platform         = :ios, '15.0'
  s.frameworks       = 'Foundation', 'Security', 'CoreBluetooth'
  s.pod_target_xcconfig = { 'DEFINES_MODULE' => 'YES', 'EXCLUDED_ARCHS[sdk=iphonesimulator*]' => 'i386' }
  s.swift_version    = '5.9'
  s.resource_bundles = { 'drivo_key_access_privacy' => ['drivo_key_access/Sources/drivo_key_access/PrivacyInfo.xcprivacy'] }
end
