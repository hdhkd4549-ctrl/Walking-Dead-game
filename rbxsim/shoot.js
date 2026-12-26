// screenshots every HTML page of a folder at the size its #screen declares
const { chromium } = require('playwright');
const fs = require('fs');
const path = require('path');
(async () => {
  const dir = process.argv[2];
  const scale = Number(process.argv[3] || 1);
  const only = process.argv[4];
  const browser = await chromium.launch();
  const files = fs.readdirSync(dir).filter(f => f.endsWith('.html') && (!only || f.includes(only))).sort();
  for (const f of files) {
    const html = fs.readFileSync(path.join(dir, f), 'utf8');
    const m = html.match(/#screen\{position:relative;width:(\d+)px;height:(\d+)px/);
    const w = m ? Number(m[1]) : 1280, h = m ? Number(m[2]) : 720;
    const page = await browser.newPage({ viewport: { width: w, height: h }, deviceScaleFactor: scale });
    await page.goto('file://' + path.join(dir, f));
    await page.waitForTimeout(150);
    const out = path.join(dir, f.replace('.html', '.png'));
    await page.locator('#screen').screenshot({ path: out });
    await page.close();
    console.log('shot', out);
  }
  await browser.close();
})();
