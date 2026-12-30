// node --experimental-websocket tools/check.mjs ws://HOST:8081 [token] [seconds]
import { writeFileSync } from 'node:fs';
import { createHash } from 'node:crypto';
const hashes = new Set();
const minFps = Number(process.env.MIN_FPS || 8);
let last;
const [url = 'ws://127.0.0.1:8081', token = '', secs = '10'] = process.argv.slice(2);
const ws = new WebSocket(url);
ws.binaryType = 'arraybuffer';
let frames = 0, bad = 0, start = 0, targetListReceived = false;
const lat = [];
ws.onopen = () => {
  start = Date.now();
  ws.send('auth:' + token);
  // Exercise the same control protocol used by the mobile observer UI.
  ws.send(JSON.stringify({type:'camera',mode:'overview',yaw:0,pitch:0.62,distance:34}));
  setTimeout(done, Number(secs) * 1000);
};
ws.onmessage = e => {
  if (typeof e.data === 'string') {
    try {
      const message = JSON.parse(e.data);
      if (message.type === 'targets' && Array.isArray(message.items)) targetListReceived = true;
    } catch { bad++; }
    return;
  }
  if (!(e.data instanceof ArrayBuffer) || e.data.byteLength < 10) { bad++; return; }
  const b = new Uint8Array(e.data), v = new DataView(e.data);
  if (b[8] !== 0xff || b[9] !== 0xd8) bad++;
  frames++;
  last = b.subarray(8);
  hashes.add(createHash('sha1').update(last).digest('hex'));
  if (v.getUint32(4, true)) lat.push(v.getUint32(4, true));
  ws.send('ack:' + v.getUint32(0, true));
};
ws.onerror = () => { console.error('FAIL: no connection'); process.exit(1); };
ws.onclose = e => { console.error('FAIL: server closed connection', e.code); process.exit(1); };
function done() {
  const elapsed = (Date.now() - start) / 1000;
  const fps = frames / elapsed;
  lat.sort((a, b) => a - b);
  const p95 = lat[Math.floor(lat.length * 0.95)];
  const ok = fps >= minFps && bad === 0 && hashes.size > 1 && p95 !== undefined && p95 < 500 && targetListReceived;
  if (process.env.SAVE_FRAME && last) writeFileSync(process.env.SAVE_FRAME, last);
  console.log({lastFrameBytes:last?.length,frames,fps:+fps.toFixed(1),badPackets:bad,distinctFrames:hashes.size,
    targetsReceived:targetListReceived,latencyP95ms:p95,result:ok?'PASS':'FAIL'});
  ws.close();
  process.exit(ok ? 0 : 1);
}
