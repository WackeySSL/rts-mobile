const { chromium } = require('playwright');
(async () => {
  const [url] = process.argv.slice(2);
  const browser = await chromium.launch({ args: ['--use-gl=angle', '--use-angle=swiftshader', '--enable-unsafe-swiftshader'] });
  const page = await browser.newPage({ viewport: { width: 412, height: 915 }, isMobile: true, hasTouch: true });
  await page.addInitScript(() => {
    window.__log = [];
    const t0 = performance.now();
    const log = (m) => window.__log.push(Math.round(performance.now() - t0) + ' ' + m);
    document.addEventListener('DOMContentLoaded', () => {
      const st = document.getElementById('status');
      let said = 0; new MutationObserver(() => { if (!st.isConnected && !said) { said = 1; log('status removed'); } if (!document.getElementById('tl-pct') && said < 2) { said = 2; log('page bar gone, status ' + (st.isConnected ? 'still there' : 'gone')); } }).observe(document.body, { childList: true });
      const h = () => { if (window.treadlineShellHandOver && !window.__wrapped) { const f = window.treadlineShellHandOver; window.__wrapped = 1; window.treadlineShellHandOver = function () { log('hand over'); f(); }; } else if (!window.__wrapped) setTimeout(h, 5); };
      h();
      let last = -1; const poll = () => { const p = document.getElementById('status-progress'); if (p && p.position >= 0.999 && last < 0.999) log('download done'); last = p ? p.position : last; requestAnimationFrame(poll); }; poll();
    });
  });
  page.on('console', m => { const t = m.text(); if (/boot_ms|Godot Engine/.test(t)) page.evaluate((x) => window.__log.push('console ' + x), t).catch(()=>{}); });
  await page.goto(url);
  for (let i = 0; i < 120; i++) { await page.waitForTimeout(500); const l = await page.evaluate(() => window.__log.join('\n')); if (/hand over/.test(l) && /status removed/.test(l)) { console.log(l); break; } }
  await browser.close();
})();
