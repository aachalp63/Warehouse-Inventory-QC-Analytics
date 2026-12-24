-- =====================================================================
-- 07_export_outputs.sql
-- STEP 7: SAVE RESULTS AS CSV FILES FOR EXCEL
-- =====================================================================
-- INTO OUTFILE writes a file on the MySQL machine, only inside the
-- secure_file_priv folder (same folder as step 2).
--
-- 3 RULES YOU MUST KNOW:
--   1) MySQL will NOT overwrite a file. Delete old exports first, or the
--      script fails with "file already exists".
--   2) The "SELECT 'col1','col2' UNION ALL ..." trick adds the header row.
--   3) OPTIONALLY ENCLOSED BY '"' wraps text in quotes, so a comma inside a
--      description cannot break the columns.
--
-- EASIER ALTERNATIVE: run  SELECT * FROM qc_issue_log;  then click the
-- "Export" icon above the result grid and choose CSV. Use this if the folder
-- rules give you trouble.

USE warehouse_qc;

SELECT 'issue_id','sku','item_name','category','warehouse','supplier','issue_type',
       'severity','issue_description','metric_value','record_date'
UNION ALL
SELECT issue_id, sku, item_name, category, warehouse, supplier, issue_type,
       severity, issue_description, metric_value, record_date
FROM qc_issue_log
INTO OUTFILE 'C:/ProgramData/MySQL/MySQL Server 8.0/Uploads/export_qc_issue_log.csv'
FIELDS TERMINATED BY ',' OPTIONALLY ENCLOSED BY '"' LINES TERMINATED BY '\n';

SELECT 'item_id','sku','item_name','category','warehouse','stock_qty','reorder_level','supplier',
       'unit_cost','unit_price','received_date','stock_value','gross_margin','price_zscore',
       'issue_count','stock_status'
UNION ALL
SELECT item_id, sku, item_name, category, warehouse, stock_qty, reorder_level, supplier,
       unit_cost, unit_price, received_date, stock_value, gross_margin, price_zscore,
       issue_count, stock_status
FROM qc_inventory_export
INTO OUTFILE 'C:/ProgramData/MySQL/MySQL Server 8.0/Uploads/export_clean_inventory.csv'
FIELDS TERMINATED BY ',' OPTIONALLY ENCLOSED BY '"' LINES TERMINATED BY '\n';

SELECT 'warehouse','category','opening_units','movements','in_units','out_units',
       'closing_units','mismatch_rows','variance_units'
UNION ALL
SELECT warehouse, category, opening_units, movements, in_units, out_units,
       closing_units, mismatch_rows, variance_units
FROM qc_movement_by_wh_cat
INTO OUTFILE 'C:/ProgramData/MySQL/MySQL Server 8.0/Uploads/export_movement_summary.csv'
FIELDS TERMINATED BY ',' OPTIONALLY ENCLOSED BY '"' LINES TERMINATED BY '\n';
