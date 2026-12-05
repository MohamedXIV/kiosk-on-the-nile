import assert from 'node:assert/strict';
import test from 'node:test';
import { stoveCenter } from './qualify-market-tea.mjs';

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
