const { chromium } = require('playwright');
const L = require('./lib.js');
const fs = require('fs');
const OUT = require('path').resolve('frames');
fs.rmSync(OUT, { recursive: true, force: true }); fs.mkdirSync(OUT);
const cursorScript = `
window.addEventListener('DOMContentLoaded', () => {
  const c = document.createElement('div');
  c.id = 'fakecursor';
  c.style.cssText = 'position:fixed;left:0;top:0;width:22px;height:22px;margin:-11px 0 0 -11px;border-radius:50%;background:rgba(255,255,255,0.85);border:2px solid rgba(0,0,0,0.6);box-shadow:0 1px 6px rgba(0,0,0,.5);z-index:2147483647;pointer-events:none;transition:transform .12s;opacity:0';
  document.documentElement.appendChild(c);
  const mv = e => { c.style.left = e.clientX + 'px'; c.style.top = e.clientY + 'px'; c.style.opacity = 1; };
  window.addEventListener('pointermove', mv, true);
  window.addEventListener('pointerdown', e => { mv(e); c.style.transform = 'scale(0.7)'; c.style.background = 'rgba(255,190,120,0.95)'; }, true);
  window.addEventListener('pointerup', e => { c.style.transform = 'scale(1)'; c.style.background = 'rgba(255,255,255,0.85)'; }, true);
});`;
(async () => {
  const b = await chromium.launch();
  const ctx = await b.newContext({ viewport: { width: 1280, height: 800 }, deviceScaleFactor: 1 });
  await ctx.addInitScript(cursorScript);
  const p = await ctx.newPage();
  await p.goto('http://localhost:8080/');
  await p.waitForTimeout(5000);
  await p.evaluate(() => document.querySelector('flt-semantics-placeholder')?.click());
  await p.waitForTimeout(500);
  const cdp = await ctx.newCDPSession(p);
  const frames = []; let n = 0;
  cdp.on('Page.screencastFrame', async f => {
    const name = `${OUT}/f${String(n++).padStart(5, '0')}.jpg`;
    fs.writeFileSync(name, Buffer.from(f.data, 'base64'));
    frames.push({ name, t: f.metadata.timestamp });
    cdp.send('Page.screencastFrameAck', { sessionId: f.sessionId }).catch(() => {});
  });
  const marks = [];
  const mark = label => { marks.push({ label, t: Date.now() / 1000 }); console.log('mark', label); };
  const w = ms => p.waitForTimeout(ms);
  // smooth mouse glide
  let cur = [640, 400];
  const glide = async (x, y, ms = 600) => { const steps = Math.max(8, Math.round(ms / 25)); const [x0, y0] = cur; for (let i = 1; i <= steps; i++) { const k = i / steps, e = k < .5 ? 2*k*k : 1 - Math.pow(-2*k+2, 2)/2; await p.mouse.move(x0 + (x - x0) * e, y0 + (y - y0) * e); await w(ms / steps); } cur = [x, y]; };
  const tap = async (x, y, ms) => { await glide(x, y, ms); await w(150); await p.mouse.down(); await w(90); await p.mouse.up(); await w(300); };
  const tapText = async (t, ms) => { let r = await L.box(p, t); await glide(r.x, r.y, ms); r = await L.box(p, t); await tap(r.x, r.y, 120); };
  await cdp.send('Page.startScreencast', { format: 'jpeg', quality: 92, maxWidth: 1280, maxHeight: 800, everyNthFrame: 1 });
  await p.mouse.move(...cur);
  mark('home'); await w(2500);
  await tapText('Free fall.'); mark('card'); await w(3500);
  await tapText('Close experiment'); await w(600);
  mark('open');
  const r = await L.box(p, 'Analyze a recorded video instead');
  await glide(r.x, r.y); await p.screenshot({path:'dbg.png'});
  const [fc] = await Promise.all([p.waitForEvent('filechooser'), (async () => { const q = await L.box(p, 'Analyze a recorded video instead'); await p.mouse.click(q.x, q.y); })()]);
  await w(700);
  await fc.setFiles(require('path').resolve('drop.webm'));
  await w(3500);
  mark('setup');
  await tap(80, 716); mark('play'); await w(2600);  // play the clip once
  await tap(160, 716, 400); await w(600); await p.screenshot({path:'dbg.png'});
  mark('scale');
  await tap(1150, 520); await p.keyboard.press('Control+A'); await w(200);
  for (const ch of '100') { await p.keyboard.type(ch); await w(180); }
  await p.keyboard.press('Enter'); await w(800);
  const k = 280 / 720, ox = 324, oy = 193; const P = (x, y) => [ox + x * k, oy + y * k];
  const drag = async (a, bb) => { await glide(a[0], a[1]); await w(200); await p.mouse.down(); await p.mouse.move(a[0], a[1] - 25); const t = [bb[0], bb[1] - 25]; for (let i = 1; i <= 40; i++) { const e = i / 40; await p.mouse.move(a[0] + (t[0] - a[0]) * e, a[1] - 25 + (t[1] - a[1] + 25) * e); await w(22); } await w(150); await p.mouse.up(); cur = t; await w(500); };
  await drag([406, 367], P(275, 190));
  await drag([520, 367], P(275, 1090));
  await w(800);
  mark('mark');
  await tap(...P(430, 250)); await w(1200);
  await glide(1100, 500); await p.mouse.wheel(0, 400); await w(900);
  await tapText('Confirm object'); await w(1200);
  mark('start');
  await tapText('Start experiment'); await w(3000);
  mark('analyze');
  await tapText('Analyze video');
  for (let i = 0; i < 60; i++) { await w(1000); if (/Analyze again/.test(await L.labels(p))) break; }
  mark('done'); await w(2500);
  // jump to just before release, then step through the fall
  mark('scrub');
  await tap(148 + (862 - 148) * (33 / 95), 776, 800); await w(800);
  const nx = await L.box(p, 'Next frame'); await glide(nx.x, nx.y); mark('step');
  for (let i = 0; i < 27; i++) { await p.mouse.down(); await w(60); await p.mouse.up(); await w(i < 4 ? 650 : 380); }
  mark('charts'); await w(1500);
  await tapText('Chart position'); mark('pos'); await w(2800);
  await tapText('Chart acceleration'); mark('acc'); await w(2800);
  await tapText('Chart velocity'); mark('vel'); await w(2000);
  mark('theory'); await glide(1100, 220); await w(4000);
  mark('end');
  await cdp.send('Page.stopScreencast');
  await w(300);
  await p.screenshot({ path: 'final.png' });
  fs.writeFileSync('frames.json', JSON.stringify({ frames, marks }));
  console.log(frames.length, 'frames');
  await b.close();
})();
