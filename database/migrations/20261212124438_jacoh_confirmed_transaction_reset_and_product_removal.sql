DELETE FROM public.product_order_reviews;
DELETE FROM public.product_reviews
WHERE product_id IN ('jac-item-01', 'product-9559109349c5e7632ec4');

DELETE FROM public.order_items;
DELETE FROM public.order_receipt_details;
DELETE FROM public.orders;

DELETE FROM public.walk_in_sale_items;
DELETE FROM public.walk_in_sales;

DELETE FROM public.stock_order_items;
DELETE FROM public.stock_orders;
DELETE FROM public.stock_receipts;
DELETE FROM public.stock_movements;

DELETE FROM public.daily_sales_sync_log;
DELETE FROM public.daily_sales_summary;

DELETE FROM public.olap_fact_sales;

DELETE FROM public.product_variants
WHERE product_id IN ('jac-item-01', 'product-9559109349c5e7632ec4');

DELETE FROM public.product_images
WHERE id IN ('73b864b0aedcf8a1015b65826eb62fd5', 'c65272175c3ec0dda329c65a1210fbbb');

DELETE FROM public.products
WHERE id IN ('jac-item-01', 'product-9559109349c5e7632ec4')
  AND name IN ('Straight Raised Hoodie', 'NightFire Pants');
