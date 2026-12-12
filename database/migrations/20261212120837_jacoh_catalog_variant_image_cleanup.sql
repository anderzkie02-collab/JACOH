UPDATE public.products
SET sizes = '["S","M","L","XL"]'::jsonb,
    updated_at = now()
WHERE id = 'public-ow-09'
  AND name = 'Off-White — Bookish Scarf Cuffed Sweatpants';

UPDATE public.products
SET active = 0,
    updated_at = now()
WHERE id IN ('jac-item-01', 'product-9559109349c5e7632ec4')
  AND name IN ('Straight Raised Hoodie', 'NightFire Pants');

UPDATE public.products
SET image = 'https://supremedroplist.com/images/item-images/media/washed-box-logo-hooded-sweatshirt-black-01-437fd73b.webp?format=auto&quality=90&width=900',
    color_images = jsonb_build_object(
      'Washed Black',
      'https://supremedroplist.com/images/item-images/media/washed-box-logo-hooded-sweatshirt-black-01-437fd73b.webp?format=auto&quality=90&width=900'
    ),
    updated_at = now()
WHERE id = 'public-sup-01'
  AND name = 'Supreme — Box Logo Hooded Sweatshirt'
  AND color = 'Washed Black';

UPDATE public.products
SET image = 'https://supremedroplist.com/images/item-images/media/shearling-lined-zip-up-hooded-sweatshirt-navy-01-70d5549f.webp?format=auto&quality=90&width=900',
    color_images = jsonb_build_object(
      'Navy',
      'https://supremedroplist.com/images/item-images/media/shearling-lined-zip-up-hooded-sweatshirt-navy-01-70d5549f.webp?format=auto&quality=90&width=900'
    ),
    updated_at = now()
WHERE id = 'public-sup-02'
  AND name = 'Supreme — Shearling Lined Zip Up Hooded Sweatshirt'
  AND color = 'Navy';
