// Release Web Main smoke: real canvas input and read-only IndexedDB evidence.
// Desktop/compact coordinates are viewport-specific test fixtures, not game APIs.
import { chromium } from 'playwright';
import { spawn } from 'node:child_process';
import { mkdir, writeFile } from 'node:fs/promises';
import assert from 'node:assert/strict';
import { qualifyMarketTea } from './qualify-market-tea.mjs';

const build = process.argv[2] ?? 'exports/web';
const output = '.cache/build-logs/web-main';
await mkdir(output, { recursive: true });
const events = [];
const errors = [];
const record = (type, detail) => {
  events.push({ time: new Date().toISOString(), type, detail });
  console.log(type, detail);
};
const server = spawn('python3', ['tools/web/serve.py', build], { stdio: ['ignore', 'pipe', 'inherit'] });
let browser, page;
// Observe existing storage only. Never write or create a save from the test.
const stored = async (page, suffix) => page.evaluate(async (suffix) => {
  if (!(await indexedDB.databases()).some(d => d.name === '/userfs')) return null;
  return new Promise((resolve, reject) => {
    const request = indexedDB.open('/userfs');
    request.onupgradeneeded = () => { request.transaction.abort(); resolve(null); };
    request.onerror = () => reject(request.error);
    request.onsuccess = () => {
      const db = request.result;
      if (!db.objectStoreNames.contains('FILE_DATA')) { db.close(); resolve(null); return; }
      const tx = db.transaction('FILE_DATA', 'readonly');
      const store = tx.objectStore('FILE_DATA');
      const keys = store.getAllKeys();
      let value = null;
      keys.onsuccess = () => {
        const path = keys.result.find(k => typeof k === 'string' && k.endsWith(suffix));
        if (path) store.get(path).onsuccess = e => {
          if (e.target.result?.contents) value = new TextDecoder().decode(e.target.result.contents);
        };
      };
      tx.oncomplete = () => { db.close(); resolve(value); };
      tx.onerror = tx.onabort = () => { db.close(); reject(tx.error); };
    };
  });
}, suffix);
async function eventually(label, fn, timeout = 45000) {
  const end = Date.now() + timeout;
  while (Date.now() < end) {
    const result = await fn();
    if (result) return result;
    await new Promise(r => setTimeout(r, 500));
  }
  throw new Error(`Timed out: ${label}`);
}
async function screenshot(name) { await page.screenshot({ path: `${output}/${name}.png` }); }
// The HTML loading overlay vanishes before asynchronous game content is ready.
// Read the rendered pixels of the actual primary control, not a debug bridge.
async function waitForColor(label, x, y, expected) {
  await eventually(label, async () => {
    const png = (await page.screenshot()).toString('base64');
    const pixel = await page.evaluate(async ({ png, x, y }) => {
      const bytes = Uint8Array.from(atob(png), c => c.charCodeAt(0));
      const bitmap = await createImageBitmap(new Blob([bytes], { type: 'image/png' }));
      const canvas = new OffscreenCanvas(1, 1);
      const ctx = canvas.getContext('2d');
      ctx.drawImage(bitmap, x, y, 1, 1, 0, 0, 1, 1);
      bitmap.close();
      return [...ctx.getImageData(0, 0, 1, 1).data].slice(0, 3);
    }, { png, x, y });
    return pixel.every((channel, i) => Math.abs(channel - expected[i]) <= 12);
  }, 90000);
}
const primaryColor = [242, 169, 59];
const hudColor = [36, 58, 69];
const menuColor = [29, 48, 58];
async function boot(url) {
  assert.equal((await page.goto(url)).status(), 200);
  await page.locator('#status').waitFor({ state: 'detached', timeout: 90000 });
  await waitForColor('desktop title primary action', 70, 406, primaryColor);
}
async function save(previous = null, locale = 'ar') {
  const english = locale === 'en';
  await page.mouse.click(english ? 1146 : 134, 32);
  await waitForColor('daily menu rendered', english ? 1038 : 242, 77, menuColor);
  await screenshot(english ? 'en-daily-menu' : 'daily-menu');
  await page.mouse.click(english ? 928 : 352, 292);
  return eventually('durable, changed session.json', async () => {
    const text = await stored(page, '/session.json');
    if (!text) return null;
    const data = JSON.parse(text);
    if (data.checksum === previous || !(await page.evaluate(() => window.__kioskSaveAckV1?.dirty === false))) return null;
    assert.equal(data.schema_version, 4);
    assert.equal(data.schema_revision, 30);
    assert.ok(data.checksum);
    return data;
  });
}
function observe(page) {
  page.on('console', m => {
    record(`console:${m.type()}`, m.text());
    if (m.type() === 'error' || /SCRIPT ERROR:|Parse Error:|Compile Error:/.test(m.text())) errors.push(m.text());
  });
  page.on('pageerror', e => { errors.push(String(e)); record('pageerror', String(e)); });
  page.on('response', r => { if (r.status() >= 400) { errors.push(`${r.status()} ${r.url()}`); record('HTTP_FAILURE', `${r.status()} ${r.url()}`); } });
}
try {
  const port = await new Promise((resolve, reject) => {
    server.stdout.once('data', b => resolve(Number(String(b).trim())));
    server.once('error', reject);
    server.once('exit', code => reject(new Error(`HTTP server exited ${code}`)));
  });
  browser = await chromium.launch({ executablePath: process.env.KIOSK_CHROMIUM || undefined, headless: true,
    args: ['--no-sandbox', '--disable-dev-shm-usage', '--use-angle=swiftshader', '--enable-unsafe-swiftshader'] });
  const context = await browser.newContext({ viewport: { width: 1280, height: 720 }, hasTouch: true });
  page = await context.newPage();
  observe(page);
  const url = `http://127.0.0.1:${port}/index.html?profile=1`;
  await boot(url);
  await screenshot('desktop-title-ar');
  assert.equal(await stored(page, '/session.json'), null);
  await page.mouse.click(196, 406);
  await waitForColor('desktop HUD rendered', 20, 25, hudColor);
  await screenshot('desktop-new-game');
  const first = await save();
  assert.equal(first.state.player_pose.location_id, 'rooftop');
  record('FIRST_SAVE', { checksum: first.checksum, clock: first.state.clock });
  await screenshot('desktop-saved');
  await page.reload();
  await page.locator('#status').waitFor({ state: 'detached', timeout: 90000 });
  await waitForColor('desktop Continue rendered', 70, 406, primaryColor);
  await screenshot('desktop-reloaded-title');
  assert.equal(JSON.parse(await stored(page, '/session.json')).checksum, first.checksum);
  // A real touch tap on the Continue button in compact landscape.
  await page.setViewportSize({ width: 844, height: 390 });
  await waitForColor('compact Continue rendered', 60, 67, primaryColor);
  await screenshot('compact-title-ar');
  await page.touchscreen.tap(170, 67);
  await waitForColor('compact HUD rendered', 20, 25, hudColor);
  await screenshot('compact-continued-ar');
  // Return to the calibrated desktop layout before the second Save action.
  await page.setViewportSize({ width: 1280, height: 720 });
  await waitForColor('desktop HUD after resize', 20, 25, hudColor);
  const second = await save(first.checksum);
  assert.equal(second.state.player_pose.location_id, first.state.player_pose.location_id);
  assert.ok(second.state.clock.simulation_seconds > first.state.clock.simulation_seconds);
  assert.deepEqual(second.state.wallet, first.state.wallet);
  record('SECOND_SAVE', { checksum: second.checksum, clock: second.state.clock });
  await screenshot('desktop-continued-saved');
  assert.ok(events.some(e => e.type === 'console:log' && e.detail.startsWith('KIOSK_PERF ')), 'profile output missing');
  assert.deepEqual(errors, []);
  record('WEB_MAIN_PASS', 'Release boot, desktop pointer save, hard reload, compact touch Continue and second durable save.');
  await context.close();
  if (process.env.KIOSK_WEB_MARKET_TEA === '1') {
    const english = await browser.newContext({ viewport: { width: 1280, height: 720 } });
    page = await english.newPage();
    observe(page);
    await qualifyMarketTea({ page, waitForColor, screenshot, save, stored, record, url });
    assert.deepEqual(errors, []);
  }
} catch (error) {
  record('WEB_MAIN_FAILED', String(error));
  if (page) await screenshot('failure').catch(() => {});
  throw error;
} finally {
  await writeFile(`${output}/events.json`, JSON.stringify({ events, errors }, null, 2));
  await browser?.close();
  server.kill();
}
