Pod::Spec.new do |s|
  s.name             = 'drivo_media_watermark'
  s.version          = '0.1.0'
  s.summary          = 'Drivo native image and video watermark plugin (AVFoundation / Media3).'
  s.description      = <<-DESC
Drivo Pigeon native plugin providing hardware-accelerated video watermark bridge (AVFoundation AVMutableVideoComposition + CATextLayer) and native image watermark hook.
                       DESC
  s.homepage         = 'https://drivo.vn'
  s.license          = { :type => 'Proprietary', :text => 'Copyright Drivo. All rights reserved.' }
  s.author           = { 'Drivo Mobile Team' => 'mobile@drivo.vn' }
  s.source           = { :path => '.' }
  s.source_files     = 'drivo_media_watermark/Sources/drivo_media_watermark/**/*'
  s.dependency 'Flutter'
  s.platform         = :ios, '15.0'
  s.frameworks       = 'AVFoundation', 'CoreGraphics', 'QuartzCore', 'UIKit', 'Foundation'
  s.pod_target_xcconfig = { 'DEFINES_MODULE' => 'YES', 'EXCLUDED_ARCHS[sdk=iphonesimulator*]' => 'i386' }
  s.swift_version    = '5.9'
  s.resource_bundles = { 'drivo_media_watermark_privacy' => ['drivo_media_watermark/Sources/drivo_media_watermark/PrivacyInfo.xcprivacy'] }
end
