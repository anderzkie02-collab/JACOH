-- Add per-color product photos and optional sizing references.
-- Existing product color, size, stock, and order records are preserved.
ALTER TABLE public.products
  ADD COLUMN IF NOT EXISTS color_images jsonb NOT NULL DEFAULT '{}'::jsonb;

ALTER TABLE public.products
  ADD COLUMN IF NOT EXISTS size_guide_url text;
