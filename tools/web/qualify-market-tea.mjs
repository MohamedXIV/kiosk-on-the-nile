// A real release-canvas route, calibrated against native Main at 1280x720.
// No QA probe, injected game state, generated save, accelerated clock, or fixture scene.
import assert from 'node:assert/strict';

// Locate the unmounted stove's neutral-metal rectangle in the rendered counter
// strip. Restrict this to the calibrated desktop scene and fail on ambiguity.
// The camera follows the player; screen-space feedback avoids assuming that a
// fixed keyboard hold advances the same distance on native and slow WebGL.
export function stoveCenter(pixels, width, height, left) {
  const candidates = [];
  let start = -1;
  for (let x = 0; x <= width; x++) {
    let count = 0;
    if (x < width) for (let y = 0; y < height; y++) {
      const i = (y * width + x) * 4;
      const rgb = [pixels[i], pixels[i + 1], pixels[i + 2]];
      const lo = Math.min(...rgb), hi = Math.max(...rgb);
      if (lo >= 85 && hi <= 200 && hi - lo <= 18) count++;
    }
    if (count >= 7) {
      if (start < 0) start = x;
    } else if (start >= 0) {
      const span = x - start;
      if (span >= 35 && span <= 65) candidates.push(left + (start + x - 1) / 2);
      start = -1;
    }
  }
  assert.equal(candidates.length, 1, `Expected one visible stove, found ${candidates.length}`);
  return candidates[0];
}

async function visibleStoveCenter(page) {
  const bounds = { x: 420, y: 391, width: 441, height: 27 };
  const png = (await page.screenshot()).toString('base64');
  const pixels = await page.evaluate(async ({ png, bounds }) => {
    const bytes = Uint8Array.from(atob(png), c => c.charCodeAt(0));
    const bitmap = await createImageBitmap(new Blob([bytes], { type: 'image/png' }));
    const canvas = new OffscreenCanvas(bounds.width, bounds.height);
    const ctx = canvas.getContext('2d');
    ctx.drawImage(bitmap, bounds.x, bounds.y, bounds.width, bounds.height,
      0, 0, bounds.width, bounds.height);
    bitmap.close();
    return Array.from(ctx.getImageData(0, 0, bounds.width, bounds.height).data);
  }, { png, bounds });
  return stoveCenter(pixels, bounds.width, bounds.height, bounds.x);
}

async function approachStove(page, record) {
  await page.mouse.click(640, 355);
  for (let attempt = 0; attempt < 12; attempt++) {
    // Allow the smoothing camera to settle before deciding the next movement.
    await page.waitForTimeout(1200);
    const x = await visibleStoveCenter(page);
    record('WEB_STOVE_APPROACH', { attempt, x });
    if (x >= 605 && x <= 655) return;
    const key = x > 655 ? 'd' : 'a';
    await page.keyboard.down(key);
    try { await page.waitForTimeout(100); }
    finally { await page.keyboard.up(key); }
  }
  throw new Error('Could not align with stove through keyboard movement');
}

// Godot's JSON round-trip can differ by a few ULPs for world-minute
// timestamps. Receipt IDs, money, items and every other field remain exact.
export function assertPurchaseReceipts(actual, expected) {
  assert.deepEqual(Object.keys(actual).sort(), Object.keys(expected).sort());
  for (const key of Object.keys(expected)) {
    const { at: actualAt, ...actualRest } = actual[key];
    const { at: expectedAt, ...expectedRest } = expected[key];
    assert.ok(Number.isFinite(actualAt) && Number.isFinite(expectedAt), `Receipt ${key} timestamp`);
    const tolerance = 4 * Number.EPSILON * Math.max(1, Math.abs(actualAt), Math.abs(expectedAt));
    assert.ok(Math.abs(actualAt - expectedAt) <= tolerance, `Receipt ${key} timestamp changed`);
    assert.deepEqual(actualRest, expectedRest);
  }
}

export async function qualifyMarketTea({ page, waitForColor, screenshot, save, stored, record, url }) {
  const olive = [73, 97, 51];
  const sand = [233, 209, 166];
  const clay = [152, 70, 47];
  const paper = [255, 244, 220];
  const hud = [247, 238, 220];
  const menu = [245, 232, 206];
  async function click(x, y) {
    await page.mouse.click(x, y);
    await page.waitForTimeout(600);
  }
  async function seen(label, x, y, color) {
    await waitForColor(label, x, y, color);
    record('WEB_ROUTE_STAGE', label);
    await screenshot(`en-${label}`);
  }
  async function readyTitle() {
    await page.locator('#status').waitFor({ state: 'detached', timeout: 90000 });
    await waitForColor('English primary title action', 1110, 501, olive);
  }
  async function closeStation() { await click(1110, 164); }
  async function openStation() {
    await page.keyboard.press('e', { delay: 150 });
    await waitForColor('station header', 125, 165, clay);
  }
  const quantity = (s, def) => Object.values(s.items.items)
    .filter(i => i.definition_id === def).reduce((n, i) => n + i.quantity, 0);
  const teaJob = s => Object.values(s.workflow.jobs).find(j => j.recipe_id === 'tea');
  const boughtPot = s => Object.values(s.items.items).filter(i => i.definition_id === 'stovetop_tea_pot');
  assert.equal((await page.goto(url)).status(), 200);
  await page.locator('#status').waitFor({ state: 'detached', timeout: 90000 });
  await waitForColor('fresh Arabic title', 70, 530, olive);
  await click(62, 637);
  await click(112, 692);
  await readyTitle();
  await seen('title', 1110, 501, olive);
  assert.equal(await stored(page, '/saves/session.json'), null);
  await click(1090, 509);
  await seen('rooftop', 1040, 25, hud);
  const initial = await save(null, 'en');
  assert.equal(initial.state.player_pose.location_id, 'rooftop');
  assert.equal(boughtPot(initial.state).length, 0);
  // Use the actual market outing and the return-to-kiosk button; no teleport.
  await click(1150, 98);
  await seen('outings', 820, 155, menu);
  await click(930, 340);
  await seen('market', 220, 660, olive);
  await click(934, 310);
  await seen('cookware', 123, 165, olive);
  await click(330, 465);
  await click(370, 600);
  await click(1100, 165);
  await seen('basket', 660, 604, [215, 204, 186]);
  await click(370, 608);
  await seen('quote', 660, 604, olive);
  await click(905, 608);
  // A repeated confirm must not add a second receipt or charge.
  await click(905, 608);
  await screenshot('en-purchase');
  await click(177, 665);
  await seen('market-return', 220, 660, olive);
  await click(420, 671);
  // The physical kiosk has a dark bottom margin, unlike the journey ticket.
  await seen('kiosk', 100, 690, [13, 12, 11]);
  const returned = await save(initial.checksum, 'en');
  const s = returned.state;
  assert.equal(s.player_pose.location_id, 'kiosk');
  assert.equal(s.travel.journey.phase, 'completed');
  assert.equal(s.travel.journey.route_id, 'market');
  const receipts = Object.values(s.shops.receipts);
  assert.equal(receipts.length, 1);
  assert.equal(receipts[0].quote.shop_id, 'cookware');
  assert.equal(receipts[0].total_minor, 1600);
  assert.equal(s.wallet.balance, initial.state.wallet.balance - receipts[0].total_minor);
  const [pot] = boughtPot(s);
  assert.equal(boughtPot(s).length, 1);
  assert.equal(receipts[0].granted[0].item_id, pot.id);
  assert.equal(pot.quantity, 1);
  assert.equal(s.shops.delivered[s.travel.journey.id], true);
  record('WEB_PURCHASE_PASS', { receipt: receipts[0].id, item: pot.id, balance: s.wallet.balance });
  assert.equal(s.kiosk_open, false, 'The personal cooking scenario begins with the kiosk closed');
  await approachStove(page, record);
  await screenshot('en-aligned-stove');
  await openStation();
  await seen('burner', 160, 350, sand);
  await click(380, 358);
  await seen('mounted', 130, 333, paper);
  // Measure twice each, while the controls are visible. Drag the actual scroll
  // thumb to expose the start action rather than relying on wheel deltas.
  await click(290, 586); await click(290, 586);
  await click(630, 586); await click(630, 586);
  await page.mouse.move(1159, 320);
  await page.mouse.down(); await page.mouse.move(1159, 408, { steps: 12 }); await page.mouse.up();
  await seen('measured', 145, 495, olive);
  await click(890, 500); // personal preparation
  await seen('heating', 660, 235, clay);
  await waitForColor('water ready for pour', 660, 588, sand);
  await click(900, 594);
  await seen('brewing', 145, 590, sand);
  await click(380, 592); await click(380, 592);
  await closeStation();
  const active = await save(returned.checksum, 'en');
  assert.equal(active.state.kiosk_open, false, 'Stove interaction must not toggle the kiosk sign');
  const job = teaJob(active.state);
  assert.equal(job.status, 'active');
  assert.equal(job.cookware_id, pot.id);
  assert.equal(job.devices.burner, 'kebda');
  assert.equal(job.step_index, 1);
  assert.equal(job.stir_turns, 2);
  assert.deepEqual(job.definition.measured_doses, { tea: 4, sugar: 8 });
  assert.equal(quantity(active.state, 'tea_portion'), quantity(s, 'tea_portion') - 4);
  assert.equal(quantity(active.state, 'sugar'), quantity(s, 'sugar') - 8);
  assert.equal(boughtPot(active.state)[0].container_id, 'kebda:cookware');
  assert.ok(active.state.equipment.reservations[job.id]);
  record('WEB_ACTIVE_TEA_SAVE', { id: job.id, cookware: pot.id, checksum: active.checksum, step: job.step_index });
  // Real hard reload, not fixture restore. The saved checksum must persist.
  await page.reload(); await readyTitle();
  assert.equal(JSON.parse(await stored(page, '/saves/session.json')).checksum, active.checksum);
  await click(1090, 509);
  await seen('continued-kiosk', 1040, 25, hud);
  await openStation();
  await seen('restored-tea', 660, 645, sand);
  await click(890, 650);
  await screenshot('en-served'); // Completion is asserted from the subsequent acknowledged save.
  await closeStation();
  await click(1246, 97);
  await waitForColor('personal consumption menu', 1225, 155, menu);
  await click(1140, 330);
  const done = await save(active.checksum, 'en');
  const final = done.state;
  const completed = teaJob(final);
  assert.equal(completed.id, job.id);
  assert.equal(completed.status, 'completed');
  assert.equal(completed.cookware_id, pot.id);
  assert.equal(completed.result_snapshot.food_id, 'tea');
  assert.equal(completed.result_snapshot.personal_use, true);
  assert.ok(final.items.consumed[completed.result_item_id]);
  assert.ok(!final.items.items[completed.result_item_id]);
  assert.equal(boughtPot(final)[0].id, pot.id);
  assert.equal(boughtPot(final)[0].container_id, 'kebda:cookware');
  assert.ok(!final.equipment.reservations[job.id]);
  assert.equal(quantity(final, 'tea_portion'), quantity(s, 'tea_portion') - 4);
  assert.equal(quantity(final, 'sugar'), quantity(s, 'sugar') - 8);
  assert.equal(quantity(final, 'paper_cup'), quantity(s, 'paper_cup') - 1);
  assert.equal(final.wallet.balance, s.wallet.balance);
  assertPurchaseReceipts(final.shops.receipts, s.shops.receipts);
  record('WEB_TEA_LOOP_PASS', { receipt: receipts[0].id, job: completed.id, result: completed.result_item_id, pot: pot.id, checksum: done.checksum, quality: completed.result_quality });
  // Keep the real scene running without artificially increasing visitor demand.
  // This is stationary closed-kiosk/ambient pedestrian evidence, not a dialogue benchmark.
  record('WEB_KIOSK_IDLE_START', { clock: final.clock, visitors: Object.keys(final.visitors.visits ?? {}), seconds: 180 });
  await page.evaluate(() => {
    window.__qualificationLongTasks = [];
    if (PerformanceObserver.supportedEntryTypes.includes('longtask')) {
      window.__qualificationLongTaskObserver = new PerformanceObserver(list => {
        for (const e of list.getEntries()) window.__qualificationLongTasks.push({ start: e.startTime, duration: e.duration });
      });
      window.__qualificationLongTaskObserver.observe({ type: 'longtask' });
    }
  });
  for (let minute = 1; minute <= 3; minute++) {
    await page.waitForTimeout(60000);
    await screenshot(`en-idle-${minute}min`);
  }
  const longTasks = await page.evaluate(() => {
    const supported = !!window.__qualificationLongTaskObserver;
    window.__qualificationLongTaskObserver?.disconnect();
    return { supported, entries: window.__qualificationLongTasks };
  });
  record('WEB_KIOSK_IDLE_END', longTasks);
  const idle = await save(done.checksum, 'en');
  assert.equal(idle.state.player_pose.location_id, 'kiosk');
  assert.equal(idle.state.wallet.balance, final.wallet.balance);
  assert.equal(idle.state.workflow.jobs[job.id].status, 'completed');
  record('WEB_IDLE_SAVE', { clock: idle.state.clock, visitors: Object.keys(idle.state.visitors.visits ?? {}) });
}
