/// Common producer budget. Frames are interleaved stereo at 48 kHz.
/// Reserve only one outstanding block, never queue a complete timeline.
class PcmBufferBudget {
  static const sampleRate=48000;
  static const blockFrames=1024;
  static const targetFrames=8192;
  int limitFrames=targetFrames;
  int submitted=0;
  int consumed=0;
  void observe(Duration time){
    final frames=time.inMicroseconds*sampleRate~/1000000;
    if(frames>consumed)consumed=frames.clamp(0,submitted).toInt();
  }
  int get pending=>submitted-consumed;
  // Three blocks = 64 ms at 48 kHz, above the device's 50 ms start threshold.
  // Steady state still uses the full budget to absorb scheduling jitter.
  static const startupFrames=3*blockFrames;
  bool canPullTo(int target)=>pending+blockFrames<=target.clamp(0,limitFrames);
  bool get canPull=>canPullTo(limitFrames);
  void submit(int frames){
    if(frames<0||frames>blockFrames||frames+pending>limitFrames)throw StateError('PCM buffer budget exceeded');
    submitted+=frames;
  }
  Duration get position=>Duration(microseconds:consumed*1000000~/sampleRate);
}
