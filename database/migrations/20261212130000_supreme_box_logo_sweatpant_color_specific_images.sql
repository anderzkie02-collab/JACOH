UPDATE public.products
SET image = 'https://img.supdrops.com/images/us/fw26/8-bqxgdifnkrjrke/P70_FW26_WashedBoxLogoSweatpant_BrightGold01.jpg',
    color_images = jsonb_build_object(
      'Navy', 'https://img.supdrops.com/images/us/fw26/abobz-tprksrcgci/P70_FW26_WashedBoxLogoSweatpant_Navy01.jpg',
      'Yellow', 'https://img.supdrops.com/images/us/fw26/8-bqxgdifnkrjrke/P70_FW26_WashedBoxLogoSweatpant_BrightGold01.jpg',
      'Cardinal', 'https://img.supdrops.com/images/us/fw26/h8mphux-oum-364n/P70_FW26_WashedBoxLogoSweatpant_Cardinal01.jpg',
      'Dark Brown', 'https://img.supdrops.com/images/us/fw26/l2_fukyfjmvz3sm/P70_FW26_WashedBoxLogoSweatpant_Dk.Brown01.jpg',
      'Heather Grey', 'https://img.supdrops.com/images/us/fw26/cq_i-say_qnvgyg5/P70_FW26_WashedBoxLogoSweatpant_HeatherGrey01.jpg',
      'Light Pink', 'https://img.supdrops.com/images/us/fw26/yc3eambgsetw7vmi/P70_FW26_WashedBoxLogoSweatpant_Lt.Pink01.jpg'
    ),
    updated_at = now()
WHERE name = 'Supreme — Box Logo Sweatpant'
  AND image LIKE '%group-shots%';