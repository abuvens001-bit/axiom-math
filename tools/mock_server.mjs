// Имитация игрового сервера (без Godot) для проверки протокола.
import { createServer } from 'node:http';
import { createHash } from 'node:crypto';
createServer().on('upgrade', (req, sock) => {
  const accept = createHash('sha1').update(req.headers['sec-websocket-key'] + '258EAFA5-E914-47DA-95CA-C5AB0DC85B11').digest('base64');
  sock.write(`HTTP/1.1 101 Switching Protocols\r\nUpgrade: websocket\r\nConnection: Upgrade\r\nSec-WebSocket-Accept: ${accept}\r\n\r\n`);
  let seq = 0;
  const t = setInterval(() => {
    const p = Buffer.alloc(12);
    p.writeUInt32LE(++seq, 0); p.writeUInt32LE(20, 4); p.set([0xff, 0xd8, seq & 0xff, 0xd9], 8);
    sock.write(Buffer.concat([Buffer.from([0x82, p.length]), p]));
  }, 1000 / 12);
  sock.on('data', () => {});
  sock.on('error', () => {});
  sock.on('close', () => clearInterval(t));
}).listen(8081, '127.0.0.1');
