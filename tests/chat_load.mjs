import { environment, fixture, slot, slotId, chat, message } from './client.mjs';
import { collection, onSnapshot, setDoc } from 'firebase/firestore';
import { performance } from 'node:perf_hooks';
import { mkdirSync, writeFileSync } from 'node:fs';

const env = await environment();
const rows = [];
try {
  await env.clearFirestore();
  const startMs = Date.now() + 600000;
  const id = slotId(startMs);
  const m = slot(startMs, ['a', 'b']);
  await fixture(env, ['a', 'b'], id, m);
  const a = env.authenticatedContext('a', {pinSession:true}).firestore();
  const b = env.authenticatedContext('b', {pinSession:true}).firestore();

  for (let i = 0; i < 20; i++) {
    let stop = () => {};
    let timer;
    const key = `msg-${i}`;
    let start;
    try {
      let initialResolve;
      const ready = new Promise((r) => (initialResolve = r));
      const observed = new Promise((resolve, reject) => {
        timer = setTimeout(() => reject(Error('listener timeout')), 10000);
        stop = onSnapshot(
          collection(b, 'match_slots', id, 'chatMessages'),
          (s) => {
            initialResolve();
            if (s.docs.some((d) => d.id === key) && start !== undefined) {
              resolve(performance.now() - start);
            }
          },
          reject,
        );
      });
      observed.catch(() => {});
      await Promise.race([ready, observed]);
      start = performance.now();
      const [latency] = await Promise.all([
        observed,
        setDoc(message(a, id, key), chat('a', m.endTime)),
      ]);
      rows.push({ i, latency, status: 'ok' });
    } catch (e) {
      rows.push({ i, latency: '', status: 'error' });
      console.error(e);
    } finally {
      clearTimeout(timer);
      stop();
    }
  }

  mkdirSync(new URL('./results/', import.meta.url), { recursive: true });
  writeFileSync(
    new URL('./results/chat-latency.csv', import.meta.url),
    'sample,latency_ms,status\n' +
      rows.map((r) => `${r.i},${r.latency},${r.status}`).join('\n') +
      '\n',
  );
  const ok = rows.filter((r) => r.status === 'ok');
  console.log(
    JSON.stringify(
      {
        samples: rows.length,
        meanMs: ok.length ? ok.reduce((acc, r) => acc + r.latency, 0) / ok.length : null,
        errorRate: (rows.length - ok.length) / rows.length,
      },
      null,
      2,
    ),
  );
  if (ok.length !== rows.length) process.exitCode = 1;
} finally {
  await env.cleanup();
}
