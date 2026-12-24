-- =====================================================================
-- 08_verify_results.sql
-- STEP 8: PROVE THE PIPELINE IS CORRECT (compare with the expected numbers)
-- =====================================================================
-- A pipeline you have not checked is just a guess. Run each query and
-- compare with the EXPECTED line above it.

USE warehouse_qc;

-- 1) Rows loaded.   EXPECTED: raw_inventory 25000, raw_movements 137951, clean_inventory 25000
SELECT (SELECT COUNT(*) FROM raw_inventory)   AS raw_inventory,
       (SELECT COUNT(*) FROM raw_movements)   AS raw_movements,
       (SELECT COUNT(*) FROM clean_inventory) AS clean_inventory;

-- 2) Issues per type.   EXPECTED: Movement Mismatch 4232, Reorder Breach 2163, Pricing Anomaly 1422
--    (Duplicate SKU, Invalid Stock Qty, Missing Date do not appear: they found 0 problems)
SELECT issue_type, total_issues FROM qc_summary_type ORDER BY total_issues DESC;

-- 3) Issues per severity.   EXPECTED: Medium 3517, High 2899, Low 1401  (total 7817)
SELECT severity, total_issues FROM qc_summary_severity ORDER BY total_issues DESC;

-- 4) Severity inside each rule.
--    EXPECTED: Movement Mismatch H1581/M1868/L783, Reorder Breach H1189/M974, Pricing Anomaly H129/M675/L618
SELECT issue_type, severity, COUNT(*) AS issues
FROM qc_issues GROUP BY issue_type, severity ORDER BY issue_type, severity;

-- 5) Data Quality Score.   EXPECTED: 25000 SKUs, 3972 with an issue, score 0.8411
SELECT * FROM qc_data_quality;

-- 6) Reconciliation totals.
--    EXPECTED: opening 5050823, in 1405173, out 1420506, closing 5108050, mismatch rows 4232, variance 72560
SELECT SUM(opening_units) AS opening, SUM(in_units) AS in_units, SUM(out_units) AS out_units,
       SUM(closing_units) AS closing, SUM(mismatch_rows) AS mismatch_rows, SUM(variance_units) AS variance
FROM qc_movement_by_wh_cat;

-- 7) The arithmetic must balance.   EXPECTED: 0
--    closing - (opening + in - out) must equal the variance
SELECT SUM(closing_units - (opening_units + in_units - out_units) - variance_units) AS should_be_zero
FROM qc_movement_by_wh_cat;

-- 8) Top-3 SKUs.   EXPECTED: SKU-08451 (9), SKU-18701 (8), SKU-17889 (8)
SELECT sku, issues_flagged FROM qc_top_skus LIMIT 3;
