
-- =====================================================================
-- 06_summary_views.sql
-- STEP 6: SAVED SUMMARIES ("VIEWS") FOR MANAGEMENT AND THE DASHBOARD
-- =====================================================================
-- A VIEW is a saved SELECT. It stores no data of its own; each time you read
-- it, MySQL re-runs the query. So views are always up to date.
-- Use it like a table:   SELECT * FROM qc_summary_type;
-- CREATE OR REPLACE = create it, or overwrite the old version.

USE warehouse_qc;

-- Issues per rule
CREATE OR REPLACE VIEW qc_summary_type AS
SELECT issue_type, COUNT(*) AS total_issues
FROM qc_issues GROUP BY issue_type;

-- Issues per severity
CREATE OR REPLACE VIEW qc_summary_severity AS
SELECT severity, COUNT(*) AS total_issues
FROM qc_issues GROUP BY severity;

-- Issues per warehouse and severity
CREATE OR REPLACE VIEW qc_summary_warehouse
 AS
SELECT warehouse, severity, COUNT(*) AS total_issues
FROM qc_issues GROUP BY warehouse, severity;

-- Warehouse x rule table (the "heatmap" in the dashboard)
CREATE OR REPLACE VIEW qc_summary_type_warehouse AS
SELECT warehouse, issue_type, COUNT(*) AS total_issues
FROM qc_issues GROUP BY warehouse, issue_type;

-- Issues per supplier. The supplier is not stored in qc_issues, so we JOIN
-- to clean_inventory: rows are matched where item_id is the same.
CREATE OR REPLACE VIEW qc_summary_supplier AS
SELECT c.supplier, COUNT(*) AS total_issues
FROM qc_issues q JOIN clean_inventory c ON c.item_id = q.item_id
GROUP BY c.supplier;

-- Issues per month (DATE_FORMAT turns 2024-03-17 into '2024-03')
CREATE OR REPLACE VIEW qc_summary_month AS
SELECT DATE_FORMAT(record_date, '%Y-%m') AS issue_month, issue_type, COUNT(*) AS total_issues
FROM qc_issues WHERE record_date IS NOT NULL
GROUP BY DATE_FORMAT(record_date, '%Y-%m'), issue_type;

-- The 10 SKUs with the most issues
CREATE OR REPLACE VIEW qc_top_skus AS
SELECT q.item_id, q.sku, c.item_name, c.warehouse, c.supplier,
       c.stock_qty, c.reorder_level, COUNT(*) AS issues_flagged
FROM qc_issues q JOIN clean_inventory c ON c.item_id = q.item_id
GROUP BY q.item_id, q.sku, c.item_name, c.warehouse, c.supplier, c.stock_qty, c.reorder_level
ORDER BY issues_flagged DESC, q.item_id DESC
LIMIT 10;

-- THE HEADLINE NUMBER: Data Quality Score
-- = 1 - (SKUs with at least one issue / all SKUs)
CREATE OR REPLACE VIEW qc_data_quality AS

WITH quality AS (
    SELECT
        COUNT(DISTINCT c.item_id) AS total_skus,
        COUNT(DISTINCT q.item_id) AS skus_with_issue
    FROM clean_inventory c
    LEFT JOIN qc_issues q
        ON c.item_id = q.item_id
)

SELECT
    total_skus,
    skus_with_issue,
    ROUND(
        1 - (skus_with_issue / total_skus),
        4
    ) AS data_quality_score
FROM quality;

-- The full issue list, with friendly columns (becomes the "Issue Log" sheet)
CREATE OR REPLACE VIEW qc_issue_log AS
SELECT q.issue_id, q.sku, c.item_name, c.category, q.warehouse, c.supplier,
       q.issue_type, q.severity, q.issue_description, q.metric_value, q.record_date
FROM qc_issues q LEFT JOIN clean_inventory c ON c.item_id = q.item_id
ORDER BY q.issue_id;

-- Stock movement reconciliation by warehouse and category
--   opening  = stock_qty in the inventory file (balance BEFORE the first movement)
--   in/out   = total units moved
--   closing  = last qty_after of every SKU in the log
--   variance = closing - (opening + in - out)  = units the log could not deduct
CREATE OR REPLACE VIEW qc_movement_by_wh_cat AS
SELECT o.warehouse, o.category, o.opening_units,
       f.movements, f.in_units, f.out_units,
       cl.closing_units,
       COALESCE(mm.mismatch_rows, 0)  AS mismatch_rows,
       COALESCE(mm.variance_units, 0) AS variance_units
FROM (SELECT warehouse, category, SUM(stock_qty) AS opening_units
      FROM clean_inventory GROUP BY warehouse, category) o
JOIN (SELECT c.warehouse, c.category, COUNT(*) AS movements,
             SUM(CASE WHEN m.movement_type = 'IN'  THEN m.quantity_change ELSE 0 END) AS in_units,
             SUM(CASE WHEN m.movement_type = 'OUT' THEN m.quantity_change ELSE 0 END) AS out_units
      FROM raw_movements m JOIN clean_inventory c ON c.item_id = m.item_id
      GROUP BY c.warehouse, c.category) f
  ON f.warehouse = o.warehouse AND f.category = o.category
JOIN (SELECT c.warehouse, c.category, SUM(l.qty_after) AS closing_units
      FROM (SELECT item_id, qty_after,
                   ROW_NUMBER() OVER (PARTITION BY item_id ORDER BY movement_id DESC) AS rn
            FROM raw_movements) l
      JOIN clean_inventory c ON c.item_id = l.item_id
      WHERE l.rn = 1
      GROUP BY c.warehouse, c.category) cl
  ON cl.warehouse = o.warehouse AND cl.category = o.category
LEFT JOIN (SELECT c.warehouse, c.category, COUNT(*) AS mismatch_rows, SUM(q.metric_value) AS variance_units
           FROM qc_issues q JOIN clean_inventory c ON c.item_id = q.item_id
           WHERE q.issue_type = 'Movement Mismatch'
           GROUP BY c.warehouse, c.category) mm
  ON mm.warehouse = o.warehouse AND mm.category = o.category;

-- Clean inventory + the extra columns the Excel dashboard uses
CREATE OR REPLACE VIEW qc_inventory_export AS

WITH price_check AS (
    SELECT c.*,
           (unit_price - AVG(unit_price) OVER (PARTITION BY item_name))
           / STDDEV_SAMP(unit_price) OVER (PARTITION BY item_name) AS price_zscore
    FROM clean_inventory c
),

issue_summary AS (
    SELECT item_id,
           COUNT(*) AS issue_count
    FROM qc_issues
    GROUP BY item_id
)

SELECT
    p.item_id,
    p.sku,
    p.item_name,
    p.category,
    p.warehouse,
    p.stock_qty,
    p.reorder_level,
    p.supplier,
    p.unit_cost,
    p.unit_price,
    p.received_date,

    p.stock_qty * p.unit_cost AS stock_value,

    ROUND((p.unit_price - p.unit_cost) / p.unit_price, 4) AS gross_margin,

    ROUND(p.price_zscore, 3) AS price_zscore,

    COALESCE(i.issue_count, 0) AS issue_count,

    CASE
        WHEN p.stock_qty = 0 THEN 'Stock-out'
        WHEN p.stock_qty <= p.reorder_level THEN 'Below reorder'
        ELSE 'Healthy'
    END AS stock_status

FROM price_check p
LEFT JOIN issue_summary i
    ON p.item_id = i.item_id;

-- Check: look at the most important views
SELECT * FROM qc_summary_type;
SELECT * FROM qc_data_quality;


-- adding new column
USE warehouse_qc;
SHOW CREATE VIEW qc_inventory_export;
SELECT VIEW_DEFINITION
FROM INFORMATION_SCHEMA.VIEWS
WHERE TABLE_SCHEMA = 'warehouse_qc'
AND TABLE_NAME = 'qc_inventory_export';

CREATE OR REPLACE VIEW qc_inventory_export AS

WITH price_check AS (
    SELECT
        c.item_id,
        c.sku,
        c.item_name,
        c.category,
        c.warehouse,
        c.stock_qty,
        c.reorder_level,
        c.supplier,
        c.unit_cost,
        c.unit_price,
        c.received_date,
        c.load_timestamp,

        (
            (c.unit_price - AVG(c.unit_price) OVER (PARTITION BY c.item_name))
            / STDDEV_SAMP(c.unit_price) OVER (PARTITION BY c.item_name)
        ) AS price_zscore

    FROM clean_inventory c
),

issue_summary AS (
    SELECT
        item_id,
        COUNT(*) AS issue_count
    FROM qc_issues
    GROUP BY item_id
)

SELECT
    p.item_id,
    p.sku,
    p.item_name,
    p.category,
    p.warehouse,
    p.stock_qty,
    p.reorder_level,
    p.supplier,
    p.unit_cost,
    p.unit_price,
    p.received_date,

    (p.stock_qty * p.unit_cost) AS stock_value,

    ROUND(
        (p.unit_price - p.unit_cost) / p.unit_price, 4
    ) AS gross_margin,

    ROUND(p.price_zscore, 3) AS price_zscore,

    COALESCE(i.issue_count, 0) AS issue_count,

    CASE
        WHEN p.stock_qty = 0 THEN 'Stock-out'
        WHEN p.stock_qty <= p.reorder_level THEN 'Below reorder'
        ELSE 'Healthy'
    END AS stock_status,

    GREATEST(0, p.reorder_level - p.stock_qty) AS restock_qty

FROM price_check p

LEFT JOIN issue_summary i
    ON p.item_id = i.item_id;



SELECT
    sku,
    stock_qty,
    reorder_level,
    restock_qty,
    stock_status
FROM qc_inventory_export
WHERE restock_qty > 0
LIMIT 10;

SELECT
    sku,
    stock_qty,
    reorder_level,
    restock_qty 
FROM qc_inventory_export
WHERE restock_qty > 0
ORDER BY restock_qty DESC
LIMIT 15;
