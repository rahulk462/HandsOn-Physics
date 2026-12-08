const { chromium } = require('playwright');
exports.open = async (opts = {}) => {
  const b = await chromium.launch({ args: ['--use-fake-ui-for-media-stream', '--use-fake-device-for-media-stream', '--use-file-for-fake-video-capture=' + require('path').resolve(__dirname, 'drop.y4m')] });
  const ctx = await b.newContext({ viewport: { width: 1280, height: 800 }, permissions: ['camera', 'microphone'], ...opts });
  const p = await ctx.newPage();
  p.on('console', m => { if (/rror|warn/i.test(m.type()+m.text())) console.log('console:', m.text().slice(0,300)); });
  await p.goto('http://localhost:8080/');
  await p.waitForTimeout(5000);
  await p.evaluate(() => document.querySelector('flt-semantics-placeholder')?.click());
  await p.waitForTimeout(800);
  return { b, ctx, p };
};
exports.labels = async p => (await p.$$eval('flt-semantics', es => es.map(e => { const r = e.getBoundingClientRect(); const l = (e.getAttribute('aria-label')||'').trim() || (e.childElementCount===0 ? e.textContent.trim() : ''); return l ? `${l.slice(0,70)} @${Math.round(r.x+r.width/2)},${Math.round(r.y+r.height/2)} ${e.getAttribute('role')||''}` : ''; }).filter(Boolean))).join('\n');
exports.box = async (p, text) => {
  const r = await p.evaluate(t => { const es = [...document.querySelectorAll('flt-semantics')].filter(e => ((e.getAttribute('aria-label')||'') + ' ' + (e.childElementCount===0?e.textContent:'')).includes(t)); const e = es[es.length-1]; if (!e) return null; const b = e.getBoundingClientRect(); return { x: b.x + b.width/2, y: b.y + b.height/2 }; }, text);
  if (!r) throw new Error('not found: ' + text);
  return r;
};
exports.click = async (p, text) => { const r = await exports.box(p, text); await p.mouse.click(r.x, r.y); await p.waitForTimeout(900); };
