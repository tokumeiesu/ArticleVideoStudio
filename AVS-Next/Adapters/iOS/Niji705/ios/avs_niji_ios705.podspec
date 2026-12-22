Pod::Spec.new do |s|
  s.name = 'avs_niji_ios705'
  s.version = '0.1.0'
  s.summary = 'AVS local face tracker'
  s.homepage = 'https://example.invalid/avs-next'
  s.license = { :type => 'AVS project source' }
  s.author = { 'AVS' => 'avs@example.invalid' }
  s.source = { :path => '.' }
  s.platform = :ios, '15.0'
  s.swift_version = '5.0'
  s.source_files = 'Classes/*.swift'
  s.static_framework = true
  s.frameworks = 'AVFoundation', 'CoreVideo', 'CoreMedia', 'UIKit', 'CryptoKit'
  s.dependency 'Flutter'
  s.dependency 'MediaPipeTasksVision', '0.10.21'
  s.dependency 'MediaPipeTasksCommon', '0.10.21'
end
