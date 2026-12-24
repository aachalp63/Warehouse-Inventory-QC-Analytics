-- =====================================================================
-- 04_clean_data.sql
-- STEP 4: BUILD clean_inventory FROM raw_inventory  (raw is NEVER edited)
-- =====================================================================
-- We make three kinds of fixes while copying:
--   1) TRIM  removes accidental spaces      ' WH1 ' -> 'WH1'
--   2) UPPER makes letters capital          'sku-00001' -> 'SKU-00001'
--   3) blank supplier -> 'UNKNOWN'
-- and we remove duplicate SKUs, keeping only the NEWEST record for each SKU.
--
-- NOTE: we do NOT overwrite bad numbers (like negative stock). Hiding bad
-- values would stop the QC rules from catching them. Bad values are
-- reported in step 5 instead.
-- Your CSV was already tidy, so this step changes nothing visible here,
-- but it protects the project when messier data arrives.

USE warehouse_qc;
TRUNCATE TABLE clean_inventory;

INSERT INTO clean_inventory
  (item_id, sku, item_name, category, warehouse, stock_qty,
   reorder_level, supplier, unit_cost, unit_price, received_date)
SELECT item_id,
       UPPER(TRIM(sku)),
       TRIM(item_name),
       TRIM(category),
       REPLACE(UPPER(TRIM(warehouse)), '-', ''),            -- 'wh-1' -> 'WH1'
       stock_qty,
       reorder_level,
       COALESCE(NULLIF(TRIM(supplier), ''), 'UNKNOWN'),     -- blank or NULL -> 'UNKNOWN'
       unit_cost,
       unit_price,
       received_date
FROM (
    -- Number the copies of each SKU: newest = 1, older = 2, 3 ...
    SELECT r.*,
           ROW_NUMBER() OVER (PARTITION BY UPPER(TRIM(r.sku))
                              ORDER BY r.received_date DESC, r.item_id DESC) AS copy_no
    FROM raw_inventory r
) numbered
WHERE copy_no = 1;                                          -- keep only the newest copy

-- Check: rows in raw vs clean (equal here, because there were no duplicates)
SELECT (SELECT COUNT(*) FROM raw_inventory)   AS raw_rows,
       (SELECT COUNT(*) FROM clean_inventory) AS clean_rows;
