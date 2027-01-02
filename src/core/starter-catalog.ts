import type { Cents } from './money.ts';

export interface CatalogPackage {
  name: string;
  /** Keyed by the names in `vehicleSizes`. */
  priceBySize: Record<string, Cents>;
}

/** A condition tier or an add-on: a set amount added to the package price. */
export interface CatalogExtra {
  name: string;
  price: Cents;
}

export interface StarterCatalog {
  vehicleSizes: string[];
  packages: CatalogPackage[];
  conditionTiers: CatalogExtra[];
  addOns: CatalogExtra[];
}

/**
 * Loaded for a new business, which can then edit every size and price.
 * These are placeholder prices, not taken from a real detailer.
 */
export const STARTER_CATALOG: StarterCatalog = {
  vehicleSizes: ['Sedan', 'SUV', 'Truck'],
  packages: [
    {
      name: 'Exterior wash',
      priceBySize: { Sedan: 6000, SUV: 8000, Truck: 9000 },
    },
    {
      name: 'Interior detail',
      priceBySize: { Sedan: 15000, SUV: 18000, Truck: 20000 },
    },
    {
      name: 'Full detail',
      priceBySize: { Sedan: 20000, SUV: 25000, Truck: 27500 },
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
