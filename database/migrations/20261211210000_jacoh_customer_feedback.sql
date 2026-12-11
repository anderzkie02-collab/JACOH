ALTER TABLE public.inquiries
  ADD COLUMN IF NOT EXISTS product_id character varying
    REFERENCES public.products(id) ON DELETE SET NULL;

ALTER TABLE public.inquiries
  ADD COLUMN IF NOT EXISTS responded_at timestamptz;

CREATE INDEX IF NOT EXISTS inquiries_product_id_created_at_idx
  ON public.inquiries (product_id, created_at DESC);
