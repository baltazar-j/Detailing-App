import { expect, test } from 'vitest';
import { STARTER_CATALOG } from './starter-catalog.ts';

const { packages, conditionTiers, addOns } = STARTER_CATALOG;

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

test('names are unique within each part of the catalog', () => {
  for (const items of [packages, conditionTiers, addOns]) {
    const names = items.map((item) => item.name);
    expect(new Set(names).size).toBe(names.length);
  }
});
