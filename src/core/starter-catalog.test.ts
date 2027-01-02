import { expect, test } from 'vitest';
import { STARTER_CATALOG } from './starter-catalog.ts';

const { vehicleSizes, packages, conditionTiers, addOns } = STARTER_CATALOG;

test('every starter price is whole cents and not negative', () => {
  const prices = [
    ...packages.flatMap((p) => Object.values(p.priceBySize)),
    ...conditionTiers.map((t) => t.price),
    ...addOns.map((a) => a.price),
  ];
  for (const price of prices) {
    expect(Number.isSafeInteger(price) && price >= 0).toBe(true);
  }
});

test('every package has a price for every starter size', () => {
  for (const item of packages) {
    expect(Object.keys(item.priceBySize)).toEqual(vehicleSizes);
  }
});

test('names are unique within each part of the catalog', () => {
  for (const items of [packages, conditionTiers, addOns]) {
    const names = items.map((item) => item.name);
    expect(new Set(names).size).toBe(names.length);
  }
});
