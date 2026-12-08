// Reads the live camera frame inside the page: is the ball at its held spot?
exports.ballHeld = p => p.evaluate(() => {
  const all = [];
  const walk = root => { root.querySelectorAll('*').forEach(e => { if (e.tagName === 'VIDEO') all.push(e); if (e.shadowRoot) walk(e.shadowRoot); }); };
  walk(document);
  const v = all.find(e => e.srcObject && e.videoWidth);
  if (!v) return null;
  const c = window.__phaseCanvas || (window.__phaseCanvas = document.createElement('canvas'));
  c.width = v.videoWidth; c.height = v.videoHeight;
  const g = c.getContext('2d', { willReadFrequently: true });
  g.drawImage(v, 0, 0);
  const d = g.getImageData(Math.round(700 * c.width / 1280) - 2, Math.round(190 * c.height / 720) - 2, 4, 4).data;
  let r = 0, gg = 0; for (let i = 0; i < d.length; i += 4) { r += d[i]; gg += d[i + 1]; }
  return r / 16 > 150 && gg / 16 < 90;
});
// Resolves just after the ball reappears at the top of a new loop.
exports.waitLoopStart = async (p, timeout = 15000) => {
  const t0 = Date.now(); let seenAbsent = false;
  while (Date.now() - t0 < timeout) {
    const held = await exports.ballHeld(p);
    if (held === false) seenAbsent = true;
    if (held && seenAbsent) return true;
    await p.waitForTimeout(40);
  }
  return false;
};
