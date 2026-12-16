// node shots.js <url> <outprefix> <w> <h>
const { chromium } = require('playwright');
(async () => {
  const [url, out, w, h] = process.argv.slice(2);
  const browser = await chromium.launch({ args: ['--use-gl=angle', '--use-angle=swiftshader', '--enable-unsafe-swiftshader'] });
  const page = await browser.newPage({ viewport: { width: +w, height: +h }, deviceScaleFactor: 2, isMobile: true, hasTouch: true });
  const marks = [0, 40, 90];
  const taken = new Set();
  const t0 = Date.now();
  page.on('console', m => { if (/boot_ms/.test(m.text())) console.log('console', m.text()); });
  await page.goto(url);
  let phase = 'shell', after = 0;
  while (Date.now() - t0 < 120000) {
    const s = await page.evaluate(() => {
      const st = document.getElementById('status'), pr = document.getElementById('status-progress');
      const l = document.getElementById('tl-pct');
      return { on: !!st && st.isConnected, vis: st ? st.style.visibility : '', pos: pr ? pr.position : -2,
               pct: l ? l.textContent : null, lshow: l ? l.style.display : null };
    });
    const pct = s.on ? Math.max(0, s.pos) * 100 : 100;
    if (s.on && s.vis === 'visible') {
      for (const m of marks) {
        if (!taken.has(m) && pct >= (m === 90 ? 99.9 : m)) {
          taken.add(m);
          await page.screenshot({ path: `${out}-dl${m}.png` });
          console.log(m, JSON.stringify(s));
        }
      }
    }
    if (s.on && s.vis === 'visible' && s.pos >= 0.999 && phase === 'shell' && !taken.has('wait')) { taken.add('wait'); }
    if (!s.on && phase === 'shell') { phase = 'engine'; await page.screenshot({ path: `${out}-engine-up.png` }); console.log('engine', JSON.stringify(s)); }
    if (phase === 'engine' && s.pct === null) { phase = 'game'; after = Date.now(); await page.screenshot({ path: `${out}-handed.png` }); console.log('handed'); }
    if (phase === 'game' && Date.now() - after > 1500) { await page.touchscreen.tap(+w * 0.5, +h * 0.469); await page.screenshot({ path: `${out}-accepted.png` }); console.log('accepted'); break; }
    await page.waitForTimeout(40);
  }
  await browser.close();
})();
