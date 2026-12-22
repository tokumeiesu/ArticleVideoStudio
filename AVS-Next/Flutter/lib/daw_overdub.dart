/// Manual timing correction: positive values place the take later. Neither
/// driver input latency nor the device clock is assumed to be calibrated.
int dawOverdubPlacement(int capturedTick,int rate,double correctionMs){
  if(capturedTick<0||rate<=0||!correctionMs.isFinite||correctionMs.abs()>500)throw ArgumentError('録音位置補正');
  return (capturedTick+(correctionMs*rate/1000).round()).clamp(0,3600000000).toInt();
}

/// Estimate the input take's zero from the playback clock at the ready message.
/// The elapsed input clock removes device-open time, but IPC/driver latency is
/// not calibrated. Never move before the backing origin here.
int dawMidiOverdubOrigin(int clockTick,int origin,int rate,int elapsedUs){
  if(origin<0||clockTick<origin||rate<=0||elapsedUs<0||elapsedUs>120000000)throw ArgumentError('MIDI録音時刻');
  return (clockTick-(elapsedUs*rate/1000000).round()).clamp(origin,clockTick).toInt();
}
