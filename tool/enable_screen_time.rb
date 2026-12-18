# Run once in an iOS checkout signed by a Family Controls capable team.
require 'xcodeproj'
project = Xcodeproj::Project.open(ARGV.first || 'ios/Runner.xcodeproj')
abort 'ScreenReport already configured' if project.targets.any? { |t| t.name == 'ScreenReport' }
app = project.targets.find { |t| t.name == 'Runner' }
['ScreenReport','ScreenMonitor'].each do |name|
  ext = project.new_target(:app_extension, name, :ios, '16.0')
  group = project.main_group.new_group(name, name)
  ext.add_file_references([group.new_file(name == 'ScreenReport' ? 'Report.swift' : 'DailyMonitor.swift')])
  ext.build_configurations.each do |config|
    config.build_settings.merge!({
      'PRODUCT_NAME'=>name,
      'PRODUCT_BUNDLE_IDENTIFIER'=>"dev.glassminute.driftboard.#{name}",
      'INFOPLIST_FILE'=>"#{name}/Info.plist",
      'GENERATE_INFOPLIST_FILE'=>'YES',
      'CODE_SIGN_ENTITLEMENTS'=>(name == 'ScreenReport' ? 'ScreenReport/Report.entitlements' : 'Runner/ScreenTime.entitlements'),
      'SWIFT_VERSION'=>'5.0', 'SKIP_INSTALL'=>'YES',
      'CURRENT_PROJECT_VERSION'=>'1', 'MARKETING_VERSION'=>'1.0.0',
      'APPLICATION_EXTENSION_API_ONLY'=>'YES'
    })
  end
  app.add_dependency(ext)
  phase = app.new_copy_files_build_phase("Embed #{name}")
  phase.dst_subfolder_spec = '13'
  phase.add_file_reference(ext.product_reference)
  app.build_phases.move(phase, 0)
end
app.build_configurations.each do |config|
  config.build_settings['CODE_SIGN_ENTITLEMENTS']='Runner/ScreenTime.entitlements'
  config.build_settings['SWIFT_ACTIVE_COMPILATION_CONDITIONS']='$(inherited) SCREEN_REPORT'
end
project.save
