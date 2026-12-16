import test from 'node:test';
import assert from 'node:assert/strict';
import fs from 'node:fs';
import path from 'node:path';
import { fileURLToPath } from 'node:url';

const __filename = fileURLToPath(import.meta.url);
const __dirname = path.dirname(__filename);
const webRoot = path.resolve(__dirname, '..');

// Provide minimal Vite import.meta.env shim via source inspection / pure function tests
// Load pure helper functions from api.js by evaluating a clean copy with import.meta.env replaced
const apiSource = fs.readFileSync(path.join(webRoot, 'src/services/api.js'), 'utf8');
const shimmedSource = apiSource.replace(/import\.meta\.env/g, '({ VITE_API_BASE_URL: "http://127.0.0.1:8000/api/v1", VITE_USE_MOCK_API: "false" })');
const dataUrl = `data:text/javascript;base64,${Buffer.from(shimmedSource, 'utf8').toString('base64')}`;
const api = await import(dataUrl);

test('Task A: React quantity scaling matches Laravel Product::QUANTITY_SCALE = 1000', () => {
  assert.equal(api.toScaledQuantity(1), 1000);
  assert.equal(api.toScaledQuantity(2.5), 2500);
  assert.equal(api.toScaledQuantity(0.125), 125);
  assert.equal(api.toScaledQuantity(0), 0);
  assert.equal(api.toScaledQuantity(-2), 0);
  assert.equal(api.toScaledQuantity(null), 0);

  assert.equal(api.fromScaledQuantity(1000), 1);
  assert.equal(api.fromScaledQuantity(2500), 2.5);
  assert.equal(api.fromScaledQuantity(125), 0.125);
  assert.equal(api.fromScaledQuantity(null), 0);

  assert.equal(api.formatQuantity(1), '1');
  assert.equal(api.formatQuantity(2.5), '2.5');
  assert.equal(api.formatQuantity(0.125), '0.125');
});

test('Task B: ENDPOINTS remove dead /cart/checkout and formatApiOrder parses details & display_totals', () => {
  assert.equal(api.ENDPOINTS.cart.checkout, undefined);
  assert.equal(api.ENDPOINTS.cart.addItem, '/cart/items');
  assert.equal(api.ENDPOINTS.orders.create, '/reservation-orders');

  const laravelOrder = {
    reservation_order_id: 99,
    currency: 'USD',
    total_price: 5500,
    exchange_rate_usd_to_yer: 6000000, // 600.0000
    order_date: '2026-12-14 20:00:00',
    reservation_expires_at: '2026-12-16 20:00:00',
    order_status: 'pending',
    details: [
      {
        order_detail_id: 14,
        product_id: 5,
        requested_quantity: 2500,
        unit_price: 2200,
        item_status: 'pending',
        description: 'Deliver to Sanaa',
        product: {
          product_id: 5,
          product_name: 'Harazi Natural',
          price: 2200,
          currency: 'USD',
          available_quantity: 2500,
          unit_of_measure: 'kg',
          processing_method: 'Natural',
        },
      },
    ],
    display_totals: {
      original_currency: 'USD',
      original_amount_minor: 5500,
      usd_minor: 5500,
      yer_minor: 3300000, // 33,000 YER
      exchange_rate_usd_to_yer: 6000000,
    },
  };

  const formatted = api.formatApiOrder(laravelOrder);
  assert.equal(formatted.id, 'ORD-99');
  assert.equal(formatted.reservation_order_id, 99);
  assert.equal(formatted.status, 'pending');
  assert.equal(formatted.currency, 'USD');
  assert.equal(formatted.total_price, 55);
  assert.equal(formatted.total_price_usd, 55);
  assert.equal(formatted.total_price_yer, 33000);
  assert.equal(formatted.exchange_rate_usd_to_yer, 600);
  assert.equal(formatted.items.length, 1);
  assert.equal(formatted.items[0].quantity, 2.5);
  assert.equal(formatted.items[0].price, 22);
  assert.equal(formatted.items[0].name, 'Harazi Natural');
});

test('Task B: formatApiCartItem parses Laravel GET /api/v1/cart response accurately', () => {
  const laravelCartItem = {
    cart_item_id: 7,
    product_id: 5,
    quantity: 2500,
    line_total_minor: 5500,
    display_line_totals: {
      original_currency: 'USD',
      original_amount_minor: 5500,
      usd_minor: 5500,
      yer_minor: 3300000,
      exchange_rate_usd_to_yer: 6000000,
    },
    product: {
      product_id: 5,
      product_name: 'Harazi Natural',
      price: 2200,
      currency: 'USD',
      available_quantity: 10000,
      unit_of_measure: 'kg',
      processing_method: 'Natural',
    },
  };

  const mapped = api.formatApiCartItem(laravelCartItem);
  assert.equal(mapped.cart_item_id, 7);
  assert.equal(mapped.quantity, 2.5);
  assert.equal(mapped.line_total, 55);
  assert.equal(mapped.line_total_usd, 55);
  assert.equal(mapped.line_total_yer, 33000);
});

test('Task C & D: formatApiProduct uses display_prices (usd_minor/yer_minor) and never invents roasted category', () => {
  const unclassifiedProduct = api.formatApiProduct({
    product_id: 10,
    product_name: 'Unclassified Lot',
    price: 2200,
    currency: 'USD',
    available_quantity: 2500,
    unit_of_measure: 'kg',
    processing_method: null,
    display_prices: {
      original_currency: 'USD',
      original_amount_minor: 2200,
      usd_minor: 2200,
      yer_minor: 1320000, // @ 600 YER/USD
      exchange_rate_usd_to_yer: 6000000,
    },
  });

  assert.equal(unclassifiedProduct.category, null);
  assert.equal(unclassifiedProduct.available_quantity, 2.5);
  assert.equal(unclassifiedProduct.price, 22);
  assert.equal(unclassifiedProduct.price_usd, 22);
  assert.equal(unclassifiedProduct.price_yer, 13200);

  const washedProduct = api.formatApiProduct({
    product_id: 11,
    product_name: 'Matari Washed',
    price: 1500000, // 15,000 YER
    currency: 'YER',
    available_quantity: 125,
    unit_of_measure: 'kg',
    processing_method: 'Washed',
    display_prices: {
      original_currency: 'YER',
      original_amount_minor: 1500000,
      usd_minor: 2500, // $25.00 @ 600 YER/USD
      yer_minor: 1500000,
      exchange_rate_usd_to_yer: 6000000,
    },
  });

  assert.equal(washedProduct.category, 'washed');
  assert.equal(washedProduct.currency, 'YER');
  assert.equal(washedProduct.available_quantity, 0.125);
  assert.equal(washedProduct.price, 15000);
  assert.equal(washedProduct.price_usd, 25);
  assert.equal(washedProduct.price_yer, 15000);
});

test('Task D & E: Zero hardcoded * 250 exchange rate and zero unconditional mockProducts in Hero.jsx', () => {
  for (const rel of [
    'src/components/home/ProductCard.jsx',
    'src/components/modals/ProductModal.jsx',
    'src/components/modals/CartDrawer.jsx',
  ]) {
    const content = fs.readFileSync(path.join(webRoot, rel), 'utf8');
    assert.equal(/\*\s*250\b/.test(content), false, `Hardcoded * 250 found in ${rel}`);
  }

  const heroContent = fs.readFileSync(path.join(webRoot, 'src/components/home/Hero.jsx'), 'utf8');
  assert.equal(heroContent.includes('USE_MOCK_API'), true);
  assert.equal(/const\s+miniCrops\s*=\s*mockProducts/.test(heroContent), false);
});
