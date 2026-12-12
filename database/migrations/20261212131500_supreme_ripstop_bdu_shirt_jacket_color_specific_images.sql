UPDATE public.products
SET image = 'https://images.stockx.com/images/Supreme-Ripstop-BDU-Shirt-Jacket-Black-Product.jpg?bg=FFFFFF&dpr=1&fit=fill&h=384&q=60&trim=color&updated_at=1790867287&w=576',
    color_images = coalesce(color_images, '{}'::jsonb) || jsonb_build_object(
      'Black',
      'https://images.stockx.com/images/Supreme-Ripstop-BDU-Shirt-Jacket-Black-Product.jpg?bg=FFFFFF&dpr=1&fit=fill&h=384&q=60&trim=color&updated_at=1790867287&w=576'
    ),
    updated_at = now()
WHERE name = 'Supreme — Ripstop BDU Shirt Jacket'
  AND image LIKE '%group-shots%';