INSERT INTO public.product_variants (id, product_id, sku, color, size, stock, active)
VALUES (
  md5('public-sup-08:Light Washed Indigo:38'),
  'public-sup-08',
  'JAC-INT-SUP-08-LWI-38',
  'Light Washed Indigo',
  '38',
  0,
  1
)
ON CONFLICT (id) DO NOTHING;

UPDATE public.products
SET stock = (
      SELECT coalesce(sum(stock), 0)
      FROM public.product_variants
      WHERE product_id = 'public-sup-08'
        AND active = 1
    ),
    updated_at = now()
WHERE id = 'public-sup-08';
