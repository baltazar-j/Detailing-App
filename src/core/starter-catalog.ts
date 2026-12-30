import type { Cents } from './money.ts';

export const SIZE_CLASSES = ['sedan', 'suv', 'truck'] as const;
export type SizeClass = (typeof SIZE_CLASSES)[number];

export interface CatalogPackage {
  name: string;
  priceBySize: Record<SizeClass, Cents>;
}

/** A condition tier or an add-on: a set amount added to the package price. */
export interface CatalogExtra {
  name: string;
  price: Cents;
}

export interface Catalog {
  packages: CatalogPackage[];
  conditionTiers: CatalogExtra[];
  addOns: CatalogExtra[];
}

/**
 * Loaded for a new business, which can then edit every price.
 * These are placeholder prices, not taken from a real detailer.
 */
export const STARTER_CATALOG: Catalog = {
  packages: [
    {
      name: 'Exterior wash',
      priceBySize: { sedan: 6000, suv: 8000, truck: 9000 },
    },
    {
      name: 'Interior detail',
      priceBySize: { sedan: 15000, suv: 18000, truck: 20000 },
    },
    {
      name: 'Full detail',
      priceBySize: { sedan: 20000, suv: 25000, truck: 27500 },
    },
  ],
  conditionTiers: [
    { name: 'Light', price: 0 },
    { name: 'Standard', price: 3000 },
    { name: 'Heavy', price: 8000 },
  ],
  addOns: [
    { name: 'Pet hair removal', price: 4000 },
    { name: 'Seat shampoo', price: 6000 },
    { name: 'Engine bay clean', price: 5000 },
    { name: 'Headlight restoration', price: 8000 },
    { name: 'Spray wax', price: 4000 },
  ],
};
