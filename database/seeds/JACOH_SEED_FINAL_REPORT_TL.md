# Ulat sa Seed Data — JACOH Apparel

**Petsa ng audit:** 12 Disyembre 2026  
**Saklaw ng petsa:** 1 Enero 2023 hanggang 12 Disyembre 2026  
**Database:** konektadong Supabase project para sa JACOH Apparel

## Resulta ng paglalagay

Nagdagdag ako ng mga synthetic transaction at contact record, pagkatapos ay random na hinati ang 120 customer record sa 60 Registered at 60 Walk-in. Walang lumang transaction, produkto, presyo, stock, user, o setting ang pinalitan o binura. Walang transaction na lampas sa 12 Disyembre 2026.

| Taon | Target at aktuwal | Online | Walk-in | Pinakamaagang petsa | Pinakahuling petsa | Completed transactions |
|---|---:|---:|---:|---|---|---:|
| 2023 | 400 | 180 | 220 | 2023-01-01 | 2023-12-31 | 340 |
| 2024 | 475 | 214 | 261 | 2024-01-01 | 2024-12-31 | 404 |
| 2025 | 525 | 236 | 289 | 2025-01-03 | 2025-12-31 | 446 |
| 2026 | 600 | 288 | 312 | 2026-01-02 | 2026-12-12 | 510 |
| **Kabuuan** | **2,000** | **918** | **1,082** | **2023-01-01** | **2026-12-12** | **1,700** |

May 300 online order na naka-cancel sa seeded history; kasama pa rin ang mga iyon sa bilang ng 2,000 transaction, pero hindi sa completed-sales revenue.

## Completed-sales figures mula sa shared Reports calculation

Galing ang mga sumusunod sa `public.jacoh_completed_sale_lines`, na pinagsasama ang completed online at walk-in sales:

| Taon | Revenue | Items sold | Completed transactions |
|---|---:|---:|---:|
| 2023 | ₱28,735,221 | 1,016 | 340 |
| 2024 | ₱33,675,969 | 1,191 | 404 |
| 2025 | ₱37,685,559 | 1,306 | 446 |
| 2026 hanggang Dec 12 | ₱43,371,679 | 1,549 | 510 |
| **Kabuuan** | **₱143,468,428** | **5,062** | **1,700** |

Iniulat ng parehong view ang **₱0 gross profit**. Sinuri ko ang 50 aktibong produkto at nakita kong ang `cost_price` nila ay kapareho ng `price`; kaya zero ang gross profit ng lahat ng 3,372 completed-sale line. Hindi ko binago ang product cost o selling price.

## Quarterly trend check

May data sa lahat ng 16 quarter. Ang Q4 2026 ay hanggang 12 Disyembre lamang.

| Taon / quarter | Completed transactions | Revenue |
|---|---:|---:|
| 2023 Q1 | 73 | ₱6,109,742 |
| 2023 Q2 | 79 | ₱5,356,573 |
| 2023 Q3 | 75 | ₱8,148,888 |
| 2023 Q4 | 113 | ₱9,120,018 |
| 2024 Q1 | 95 | ₱9,637,871 |
| 2024 Q2 | 84 | ₱8,606,791 |
| 2024 Q3 | 109 | ₱7,175,656 |
| 2024 Q4 | 116 | ₱8,255,651 |
| 2025 Q1 | 97 | ₱8,127,109 |
| 2025 Q2 | 106 | ₱9,555,416 |
| 2025 Q3 | 109 | ₱8,888,162 |
| 2025 Q4 | 134 | ₱11,114,872 |
| 2026 Q1 | 109 | ₱10,036,491 |
| 2026 Q2 | 133 | ₱11,837,763 |
| 2026 Q3 | 141 | ₱9,867,613 |
| 2026 Q4 hanggang Dec 12 | 127 | ₱11,629,812 |

## Consistency checks at limitasyon

- Naabot ang eksaktong bilang na **2,000** transaction; may **918 online** at **1,082 walk-in**.
- Ang OLAP date dimension ay tuloy-tuloy mula 2023-01-01 hanggang 2026-12-12: **1,442 araw**, kasama ang apat na taon at 16 quarter.
- Walang transaction na lampas sa cutoff date.
- Walang orphan transaction/item na nakita sa audit.
- Hindi nagbago ang kabuuang stock: **3,632** sa products at **3,632** sa variants.
- May **60 Registered** history record na may inactive `users.account_type='customer'` links, at **60 Walk-in** record na walang login user. Random ang pagkakahati. Lahat ng 120 ay may generated, unique Gmail-style address na walang `seed` o `invalid` sa string at nagtatapos sa reserved `.gmail.com.test` domain; hindi ito makakatanggap ng email. Naka-inactive at may random na hindi inilabas na password ang Registered accounts, kaya pang-admin history lamang ang mga ito.
- Ang 60 Registered contact ay nasa 30 city/province locations sa Pilipinas. Ang 60 Walk-in contact ay nasa JACOH store area sa Talisay City, Negros Occidental. Ang 918 online order receipt ay may 30 varied barangay/city/province delivery locations sa Pilipinas; walang house number na inimbento.
- Hindi ko binago ang website code. Sa kasalukuyang OLAP Analytics page, walang Year o Quarter grouping sa selector; hindi rin binabasa ng kasalukuyang OLAP summary endpoint ang walk-in sales. Kaya kumpleto ang database periods, pero hindi maipapakita o mabe-verify sa kasalukuyang UI ang yearly/quarterly trend at drill-down mula Year hanggang Day. Kakailanganin iyon sa hiwalay na app-code step.
- May rollback SQL file sa branch na ito. Ibinabalik lamang nito ang V2/V3 transaction, contact, account at dimension rows at V4 refresh marker ng history batch na ito. Hindi ito awtomatikong pinatakbo.
- Nasa Git ang baseline manifest/checkpoint; hindi ito full database backup.

## Mga file sa branch

- `database/seeds/seed_jacoh_apparel_2023_2026.sql` — repeatable, insert-only seed script.
- `database/seeds/refresh_seeded_customer_history.sql` — mag-assign ng random na 60/60 Registered/Walk-in split, addresses sa Pilipinas at non-deliverable email.
- `database/seeds/register_seeded_online_customers.sql` — deprecated; gamitin ang refresh script pagkatapos ng main seed script.
- `database/seeds/rollback_jacoh_apparel_2023_2026.sql` — rollback para lamang sa transaction, contact, account at dimension rows ng seed batch na ito.
- `database/seeds/baseline_2026-12-12.json` — baseline counts bago mag-seed.
