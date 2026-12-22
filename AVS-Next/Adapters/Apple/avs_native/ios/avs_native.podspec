Pod::Spec.new do |s|
  s.name = 'avs_native'
  s.version = '0.1.0'
  s.summary = 'AVS Next Rust C ABI'
  s.description = 'AVS Next Rust C ABI static archive'
  s.homepage = 'https://example.invalid/avs-next'
  s.license = { :type => 'AVS project source' }
  s.author = { 'AVS' => 'avs@example.invalid' }
  s.source = { :path => '.' }
  s.platform = :ios, "15.0"
  s.dependency 'Flutter'
  s.vendored_frameworks = 'AVSNative.xcframework'
  s.static_framework = true
  s.source_files = 'Classes/*.{h,m,c}'
  s.requires_arc = true
  s.frameworks = 'IOSurface', 'Metal', 'Foundation', 'QuartzCore', 'CoreGraphics', 'CoreFoundation', 'CoreMIDI', 'AVFoundation', 'AudioToolbox', 'CoreMedia', 'ImageIO', 'CoreVideo', 'CoreImage', 'ReplayKit', 'UIKit', 'VideoToolbox', 'Network', 'Security', 'WebKit'
  s.weak_frameworks = 'ScreenCaptureKit'
  s.user_target_xcconfig = { 'OTHER_LDFLAGS' => '$(inherited) -Wl,-u,_avs_apple_web373_start -Wl,-u,_avs_apple_web373_poll -Wl,-u,_avs_apple_web373_stop -Wl,-u,_avs_apple_live372_open_stream -Wl,-u,_avs_apple_live371_start -Wl,-u,_avs_apple_live371_status -Wl,-u,_avs_apple_live371_cancel -Wl,-u,_avs_apple_live369_enable -Wl,-u,_avs_apple_live369_peek -Wl,-u,_avs_apple_live369_pop -Wl,-u,_avs_apple_live369_disable -Wl,-u,_avs_apple_live368_open_hybrid -Wl,-u,_avs_apple_live367_open_direct -Wl,-u,_avs_apple_live366_open_direct -Wl,-u,_avs_apple_live365_open -Wl,-u,_avs_apple_live382_gpu_video -Wl,-u,_avs_apple_live365_video -Wl,-u,_avs_apple_live365_audio -Wl,-u,_avs_apple_live365_finish -Wl,-u,_avs_apple_live365_state -Wl,-u,_avs_apple_live365_abort -Wl,-u,_avs_apple_capture346_available -Wl,-u,_avs_apple_capture346_start -Wl,-u,_avs_apple_capture762_available -Wl,-u,_avs_apple_capture762_start -Wl,-u,_avs_apple_capture776_audio_available -Wl,-u,_avs_apple_capture762_state -Wl,-u,_avs_apple_capture762_poll -Wl,-u,_avs_apple_capture762_stop -Wl,-u,_avs_apple_capture346_state -Wl,-u,_avs_apple_capture346_poll -Wl,-u,_avs_apple_capture346_stop -Wl,-u,_avs_next_photocraft_presets934 -Wl,-u,_avs_next_photocraft_paint934 -Wl,-u,_avs_next_photocraft_advanced935 -Wl,-u,_avs_next_abi_version -Wl,-u,_avs_next_open -Wl,-u,_avs_next_close -Wl,-u,_avs_next_call -Wl,-u,_avs_next_free -Wl,-u,_avs_next_pcm_open -Wl,-u,_avs_next_pcm_open_repeat -Wl,-u,_avs_next_pcm_pull -Wl,-u,_avs_next_pcm_prepare_lane -Wl,-u,_avs_next_pcm_stage_lane -Wl,-u,_avs_next_pcm_finish_lane -Wl,-u,_avs_next_pcm_begin_bus -Wl,-u,_avs_next_pcm_prepare_bus -Wl,-u,_avs_next_pcm_commit_bus -Wl,-u,_avs_next_pcm_finish_bus -Wl,-u,_avs_next_pcm_close -Wl,-u,_avs_next_pcm_mix -Wl,-u,_avs_next_pcm_meters -Wl,-u,_avs_next_gpu_frame -Wl,-u,_avs_next_capture_open -Wl,-u,_avs_next_capture_push -Wl,-u,_avs_next_capture_push_pcm -Wl,-u,_avs_next_capture_close -Wl,-u,_avs_next_gpu_frame_private -Wl,-u,_avs_next_puppet_raster_insert -Wl,-u,_avs_next_puppet_raster_insert_sized -Wl,-u,_avs_next_puppet_raster_release -Wl,-u,_avs_next_puppet_mesh_texture653 -Wl,-u,_avs_next_puppet_mesh_frame653 -Wl,-u,_avs_next_puppet_mesh_frame656 -Wl,-u,_avs_next_puppet_mesh_frame657 -Wl,-u,_avs_next_puppet_mesh_topology658 -Wl,-u,_avs_next_puppet_mesh_dynamic658 -Wl,-u,_avs_next_puppet_mesh_affine659 -Wl,-u,_avs_next_depth_skin672 -Wl,-u,_avs_next_puppet_mesh_release653 -Wl,-u,_avs_next_gpu_release -Wl,-u,_avs_next_apple_midi -Wl,-u,_avs_next_apple_audio_normalize -Wl,-u,_avs_next_apple_video_normalize -Wl,-u,_avs_next_apple_mp4_export -Wl,-u,_avs_next_apple_direct_open -Wl,-u,_avs_next_apple_direct_open_at -Wl,-u,_avs_next_apple_direct_read -Wl,-u,_avs_next_apple_direct_close -Wl,-u,_avs_next_apple_direct_index -Wl,-u,_avs_next_apple_direct_surface -Wl,-u,_avs_next_apple_direct_surface_release -Wl,-u,_avs_next_gpu_apple_present' }
end
