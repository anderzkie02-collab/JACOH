
-- Reuse a same-brand, same-category size reference where product-specific data was missing.
UPDATE products AS target
SET size_guide_chart = jsonb_set(
      jsonb_set(reference.size_guide_chart, '{title}', to_jsonb('Chrome Hearts hoodie category reference'::text), true),
      '{note}', to_jsonb('Copied from the same-brand Chrome Hearts hoodie chart in this catalog. Use it as a category reference for the cashmere knit sweater; the exact sweater may fit differently.'::text), true
    ),
    size_guide_url = reference.size_guide_url
FROM products AS reference
WHERE target.id = 'public-ch-01'
  AND reference.id = 'public-ch-02';

UPDATE products
SET size_guide_chart = $chart$
{
  "brand": "Chrome Hearts",
  "title": "Chrome Hearts jacket category reference",
  "units": "cm (garment measurements)",
  "columns": ["Size", "Body length", "Chest circumference", "Shoulder width", "Sleeve length"],
  "rows": [
    ["S", "66", "128", "45.5", "64"],
    ["M", "68", "132", "47", "65.5"],
    ["L", "70", "136", "48.5", "67"],
    ["XL", "72", "140", "50", "68.5"]
  ],
  "note": "Copied from a public Chrome Hearts puffer-jacket listing in the same Outerwear category. Use as a reference for this corduroy jacket; the style and fabric differ. The source notes a 1-3 cm manual-measurement tolerance.",
  "sourceUrl": "https://www.grailsinthehood.com/products/chrome-hearts-puffer-jacket"
}
$chart$::jsonb,
    size_guide_url = 'https://www.grailsinthehood.com/products/chrome-hearts-puffer-jacket'
WHERE id = 'public-ch-09';

UPDATE products
SET size_guide_chart = $chart$
{
  "brand": "Chrome Hearts",
  "title": "Chrome Hearts sweatpants category reference",
  "units": "in (garment measurements)",
  "columns": ["Size", "Waist", "Inseam", "Outseam"],
  "rows": [
    ["XS", "29", "28 1/2", "40 3/4"],
    ["S", "31", "28 1/2", "41"],
    ["M", "33", "28 1/2", "41 1/4"],
    ["L", "35", "28 1/2", "41 1/2"],
    ["XL", "37", "28 1/2", "41 3/4"],
    ["XXL", "39", "28 1/2", "42"]
  ],
  "note": "Copied from Chrome Hearts' Black Sweatpants size guide for the same brand and category. This Miami Exclusive style may differ, so compare with the exact garment when available.",
  "sourceUrl": "https://www.chromehearts.com/black-sweatpants/190372BLKXXX01W.html"
}
$chart$::jsonb,
    size_guide_url = 'https://www.chromehearts.com/black-sweatpants/190372BLKXXX01W.html'
WHERE id = 'public-ch-10';

UPDATE products
SET size_guide_chart = $chart$
{
  "brand": "Off-White",
  "title": "Off-White tee category reference",
  "units": "cm (garment measurements)",
  "columns": ["Size", "Shoulder width", "Chest circumference", "Sleeve length", "Garment length"],
  "rows": [
    ["XS", "46.5", "103.2", "21.8", "64.9"],
    ["S", "49.0", "108.2", "22.8", "67.4"],
    ["M", "51.5", "113.2", "23.8", "69.9"],
    ["L", "54.0", "118.2", "24.8", "72.4"],
    ["XL", "56.5", "123.2", "25.8", "74.9"],
    ["XXL", "59.0", "128.2", "26.8", "77.4"]
  ],
  "note": "Copied from a public Off-White oversized short-sleeve tee listing in the same brand and Tees category. It is a category reference, not a measurement of each listed design; fit and sleeve details may differ.",
  "sourceUrl": "https://en.buyma.com/item/135379947/"
}
$chart$::jsonb,
    size_guide_url = 'https://en.buyma.com/item/135379947/'
WHERE id IN ('public-ow-01', 'public-ow-02', 'public-ow-03', 'public-ow-04');

UPDATE products
SET size_guide_chart = $chart$
{
  "brand": "Off-White",
  "title": "Off-White hoodie category reference",
  "units": "cm (garment measurements)",
  "columns": ["Size", "Body length", "Sleeve length", "Chest circumference", "Shoulder width"],
  "rows": [
    ["S", "63.6", "56.6", "117", "46.5"],
    ["M", "66.1", "57.8", "122", "49"],
    ["L", "68.6", "59.1", "127", "51.5"],
    ["XL", "71.1", "60.3", "132", "54"],
    ["XXL", "73.6", "61.6", "137", "56.5"]
  ],
  "note": "Copied from a public Off-White zip-up hoodie listing in the same brand and Hoodies category. Use as a category reference; the exact hoodie designs may fit differently.",
  "sourceUrl": "https://en.buyma.com/item/138723556/"
}
$chart$::jsonb,
    size_guide_url = 'https://en.buyma.com/item/138723556/'
WHERE id IN ('public-ow-05', 'public-ow-06');

-- Fill the missing Off-White conversion cells from the same-brand size guide source.
UPDATE products
SET size_guide_chart = jsonb_set(
      jsonb_set(size_guide_chart, '{rows,6,2}', '"54"'::jsonb, true),
      '{rows,7,3}', '"52"'::jsonb, true
    )
WHERE id LIKE 'public-ow-%'
  AND size_guide_chart->>'title' = 'Off-White international size conversions';
