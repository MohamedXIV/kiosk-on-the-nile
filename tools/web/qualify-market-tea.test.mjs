import assert from 'node:assert/strict';
import test from 'node:test';
import { stoveCenter, assertPurchaseReceipts } from './qualify-market-tea.mjs';

const width = 441, height = 27, left = 420;
function counterStrip(...centers) {
  const pixels = new Uint8Array(width * height * 4);
  for (let y = 0; y < height; y++) for (let x = 0; x < width; x++) {
    const i = (y * width + x) * 4;
    pixels.set([136, 97, 60, 255], i);
    if (centers.some(center => Math.abs(x + left - center) <= 25) && y < 12) {
      pixels.set([150, 154, 153, 255], i);
    }
  }
  return pixels;
}
for (const center of [687, 565, 607]) {
  test(`stove center at ${center}`, () => {
    assert.equal(stoveCenter(counterStrip(center), width, height, left), center);
  });
}
test('missing stove is rejected', () => {
  assert.throws(() => stoveCenter(counterStrip(), width, height, left), /found 0/);
});
test('ambiguous stove is rejected', () => {
  assert.throws(() => stoveCenter(counterStrip(565, 687), width, height, left), /found 2/);
});

const purchase = { receipt_1: { at: 965.6833333333009, total_minor: 1600, granted: [{ item_id: 'item_25', quantity: 1 }] } };
test('purchase receipt tolerates observed JSON timestamp rounding only', () => {
  const actual = structuredClone(purchase);
  actual.receipt_1.at = 965.6833333333008;
  assertPurchaseReceipts(actual, purchase);
});
for (const mutate of [
  r => { r.receipt_1.at += 0.001; },
  r => { r.receipt_1.total_minor += 1; },
  r => { r.receipt_1.granted[0].quantity += 1; },
  r => { r.receipt_2 = r.receipt_1; },
  r => { delete r.receipt_1.at; },
]) test('purchase receipt rejects a material change', () => {
  const actual = structuredClone(purchase);
  mutate(actual);
  assert.throws(() => assertPurchaseReceipts(actual, purchase));
});
