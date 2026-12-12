UPDATE public.product_variants
SET color = 'Light Washed Indigo',
    sku = 'JAC-INT-SUP-08-LWI-' || size,
    updated_at = now()
WHERE product_id = 'public-sup-08'
  AND color = 'Indigo';

WITH color_data(color, code) AS (
  VALUES
    ('Dirty Indigo', 'DI'),
    ('Black', 'BLK'),
    ('Khaki', 'KHAKI'),
    ('Burgundy', 'BURG')
),
size_data(size) AS (
  VALUES ('30'), ('32'), ('34'), ('36'), ('38')
)
INSERT INTO public.product_variants (id, product_id, sku, color, size, stock, active)
SELECT md5('public-sup-08:' || c.color || ':' || s.size),
       'public-sup-08',
       'JAC-INT-SUP-08-' || c.code || '-' || s.size,
       c.color,
       s.size,
       0,
       1
FROM color_data c
CROSS JOIN size_data s
ON CONFLICT (id) DO NOTHING;

UPDATE public.products
SET color = 'Light Washed Indigo',
    colors = '[
      {"name":"Light Washed Indigo","hex":"#8FA3B8"},
      {"name":"Dirty Indigo","hex":"#53647A"},
      {"name":"Black","hex":"#202020"},
      {"name":"Khaki","hex":"#998866"},
      {"name":"Burgundy","hex":"#713747"}
    ]'::jsonb,
    sizes = '["30","32","34","36","38"]'::jsonb,
    image = 'https://img.supdrops.com/images/us/fw26/ub_srjzeyaabuymx/P25_FW26_BaggyJean_LightWashedIndigo01.jpg',
    color_images = '{
      "Light Washed Indigo":"https://img.supdrops.com/images/us/fw26/ub_srjzeyaabuymx/P25_FW26_BaggyJean_LightWashedIndigo01.jpg",
      "Dirty Indigo":"https://img.supdrops.com/images/us/fw26/vd1kco9epqexm4sx/P25_FW26_BaggyJean_DirtyIndigo01.jpg",
      "Black":"https://img.supdrops.com/images/us/fw26/zauhwzxgv-ftwltg/P25_FW26_BaggyJean_Black01.jpg",
      "Khaki":"https://img.supdrops.com/images/us/fw26/yf-geovmi-kc5aen/P25_FW26_BaggyJean_Khaki01.jpg",
      "Burgundy":"https://img.supdrops.com/images/us/fw26/mlshhksbmy9olxwb/P25_FW26_BaggyJean_Burgundy01.jpg"
    }'::jsonb,
    stock = (select coalesce(sum(v.stock), 0) from public.product_variants v where v.product_id = 'public-sup-08' and v.active = 1),
    updated_at = now()
WHERE id = 'public-sup-08'
  AND name = 'Supreme — Baggy Jean';
