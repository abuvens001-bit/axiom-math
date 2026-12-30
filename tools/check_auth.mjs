// Неверный токен: сервер закрывает соединение с кодом 4001 и не шлёт кадры.
const ws = new WebSocket(process.argv[2] || 'ws://127.0.0.1:8081');
let frames = 0;
const finish = (ok, note) => { console.log(`AUTH TEST: ${ok ? 'PASS' : 'FAIL'} (${note}, frames=${frames})`); process.exit(ok ? 0 : 1); };
ws.onopen = () => ws.send('auth:wrong-token');
ws.onmessage = () => { frames++; };
ws.onclose = e => finish(e.code === 4001 && frames === 0, `code=${e.code}`);
setTimeout(() => finish(false, 'соединение не закрыто'), 10000);
