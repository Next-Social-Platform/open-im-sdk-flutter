#
# macOS (desktop) хувилбар. Swift код нь ios/Classes-ийн хуулбар (FlutterMacOS/Cocoa руу тохируулсан).
#
Pod::Spec.new do |s|
  s.name             = 'flutter_openim_sdk'
  s.version          = '0.0.1'
  s.summary          = 'OpenIM SDK Flutter plugin (macOS).'
  s.description      = <<-DESC
OpenIM SDK Flutter plugin (macOS).
                       DESC
  s.homepage         = 'http://example.com'
  s.license          = { :file => '../LICENSE' }
  s.author           = { 'Your Company' => 'email@example.com' }
  s.source           = { :path => '.' }
  s.source_files = 'Classes/**/*'
  s.dependency 'FlutterMacOS'
  s.platform = :osx, '12.0'

  s.static_framework = true
  s.library = 'resolv'

  # Built from openim-sdk-core with `make flutter-macos`
  s.vendored_frameworks = 'Framework/OpenIMCore.xcframework'
  s.pod_target_xcconfig = { 'DEFINES_MODULE' => 'YES' }
  s.swift_version = '5.0'
end
