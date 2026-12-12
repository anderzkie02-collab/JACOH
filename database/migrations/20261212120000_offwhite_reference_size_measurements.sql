-- Replace conversion-only references with same-brand, same-category measurement guidance.
-- Preserve the previous chart in JSON so no existing reference data is lost.

UPDATE public.products
SET size_guide_chart =
      (CASE
        WHEN coalesce(size_guide_chart, '{}'::jsonb) ? 'previousSizeGuideChart'
          THEN coalesce(size_guide_chart, '{}'::jsonb)
        ELSE coalesce(size_guide_chart, '{}'::jsonb)
             || jsonb_build_object('previousSizeGuideChart', size_guide_chart)
      END)
      || $chart$
{
  "brand": "Off-White",
  "title": "Off-White outerwear body measurement reference",
  "units": "cm (body measurements)",
  "columns": ["Size", "Body chest", "Body waist", "Body hip"],
  "rows": [
    ["S", "84–88", "64–68", "90–94"],
    ["M", "88–92", "68–72", "94–98"],
    ["L", "92–96", "72–76", "98–102"],
    ["XL", "96–100", "76–80", "102–106"],
    ["XXL", "100–104", "80–84", "106–110"]
  ],
  "note": "Same-brand Off-White outerwear reference chart published with a nylon windbreaker. These are body measurements, not measurements of the garment laid flat; fit varies by style.",
  "sourceUrl": "https://www.ihanstore.com/products/bookish-nylon-windbreaker?variant=53766547374403"
}
$chart$::jsonb,
    size_guide_url = 'https://www.ihanstore.com/products/bookish-nylon-windbreaker?variant=53766547374403',
    updated_at = now()
WHERE id IN ('public-ow-07', 'public-ow-08');

UPDATE public.products
SET size_guide_chart =
      (CASE
        WHEN coalesce(size_guide_chart, '{}'::jsonb) ? 'previousSizeGuideChart'
          THEN coalesce(size_guide_chart, '{}'::jsonb)
        ELSE coalesce(size_guide_chart, '{}'::jsonb)
             || jsonb_build_object('previousSizeGuideChart', size_guide_chart)
      END)
      || $chart$
{
  "brand": "Off-White",
  "title": "Off-White sweatpants category measurement reference",
  "units": "cm (garment measurements)",
  "columns": ["Size", "Pants length", "Waist", "Hips", "Thigh circumference", "Knee circumference", "Hem"],
  "rows": [
    ["S", "101", "68", "106", "66", "51", "47"],
    ["M", "104", "73", "111", "68", "53", "49"],
    ["L", "106", "78", "116", "71", "56", "52"],
    ["XL", "109", "83", "121", "74", "59", "55"],
    ["XXL", "Not published", "Not published", "Not published", "Not published", "Not published", "Not published"]
  ],
  "note": "S–XL measurements are copied from a published Off-White wide-fit sweatpants size guide in the same brand and Bottoms category. This is a category reference, not the exact listed designs. The source does not publish XXL garment measurements, so that row is marked accordingly.",
  "sourceUrl": "https://en.buyma.com/item/131456615/"
}
$chart$::jsonb,
    size_guide_url = 'https://en.buyma.com/item/131456615/',
    updated_at = now()
WHERE id IN ('public-ow-09', 'public-ow-10');
