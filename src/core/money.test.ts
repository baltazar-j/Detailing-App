import { expect, test } from 'vitest';
import { formatCents } from './money.ts';

test.each([
  [0, '$0.00'],
  [5, '$0.05'],
  [123450, '$1,234.50'],
  [-2500, '-$25.00'],
])('%i cents is shown as %s', (cents, expected) => {
  expect(formatCents(cents)).toBe(expected);
});

test('a fraction of a cent is rejected', () => {
  expect(() => formatCents(10.5)).toThrow(RangeError);
});
