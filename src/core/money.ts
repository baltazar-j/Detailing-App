/** Whole cents. $12.50 is 1250. */
export type Cents = number;

/** Shows cents as dollars, for example 123450 as "$1,234.50". */
export function formatCents(cents: Cents): string {
  if (!Number.isSafeInteger(cents)) {
    throw new RangeError(`Money must be whole cents, got ${cents}`);
  }
  return new Intl.NumberFormat('en-CA', {
    style: 'currency',
    currency: 'CAD',
  }).format(cents / 100);
}
