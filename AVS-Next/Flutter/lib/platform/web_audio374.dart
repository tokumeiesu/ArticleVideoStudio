// Runs in the top frame: private CDP world on desktop, page world in Android WebView.
// The browser remains muted at the OS output; only opt-in HTML media is captured.
const webAudio374Install=r'''
(() => {
  if (window !== top || typeof AudioContext !== 'function' || typeof HTMLMediaElement.prototype.captureStream !== 'function') return false;
  if (globalThis.__avsAudio374) return true;
  const ctx = new AudioContext({sampleRate:48000});
  if (ctx.sampleRate !== 48000) {ctx.close(); return false;}
  const bus = ctx.createGain();
  const proc = ctx.createScriptProcessor(1024,2,2);
  bus.connect(proc); proc.connect(ctx.destination);
  const active = new Map(), queue = [];
  let block = new Uint8Array(3840), view = new DataView(block.buffer), used = 0, dropped = 0;
  const detach = (el,item) => {item.source.disconnect(); item.node.disconnect(); item.track.stop(); active.delete(el);};
  function scan() {
    for (const [el,item] of active) {
      if (!el.isConnected || el.paused || el.ended || item.track.readyState !== 'live' || item.url !== el.currentSrc) detach(el,item);
    }
    for (const el of document.querySelectorAll('audio,video')) {
      if (active.size >= 8) break;
      if (active.has(el) || el.paused || el.ended || el.muted || el.volume === 0 || typeof el.captureStream !== 'function') continue;
      let track;
      try {
        const stream = el.captureStream(); track = stream.getAudioTracks()[0];
        for(const t of stream.getTracks()) if(t!==track) t.stop();
        if (!track || track.readyState !== 'live') {if(track)track.stop();continue;}
        const node = ctx.createMediaStreamSource(new MediaStream([track]));
        const gain = ctx.createGain(); gain.gain.value = el.volume;
        node.connect(gain); gain.connect(bus);
        active.set(el,{node:gain,source:node,track,url:el.currentSrc});
      } catch (_) { if(track)track.stop(); /* unsupported or cross-origin; no permission bypass */ }
    }
    for (const [el,item] of active) item.node.gain.value = el.muted ? 0 : el.volume;
    if (ctx.state === 'suspended') ctx.resume().catch(()=>{});
  }
  const sample = x => Number.isFinite(x) ? Math.max(-32768,Math.min(32767,Math.round(x*32768))) : 0;
  proc.onaudioprocess = e => {
    if (!active.size) {used=0; return;}
    const l=e.inputBuffer.getChannelData(0), r=e.inputBuffer.getChannelData(1);
    for(let i=0;i<l.length;i++) {
      view.setInt16(used,sample(l[i]),true);view.setInt16(used+2,sample(r[i]),true);used+=4;
      if(used===3840) {
        if(queue.length===6){queue.shift();dropped++;}
        queue.push(btoa(String.fromCharCode(...block)));used=0;
      }
    }
  };
  const timer=setInterval(scan,200);scan();
  globalThis.__avsAudio374={poll:()=>({blocks:queue.splice(0,6),dropped,active:active.size}),close:()=>{clearInterval(timer);for(const [el,item] of active)detach(el,item);proc.disconnect();bus.disconnect();ctx.close();queue.length=0;}};
  return true;
})()
''';
const webAudio374Poll='globalThis.__avsAudio374?.poll() ?? null';
