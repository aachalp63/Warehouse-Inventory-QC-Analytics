-- =====================================================================
-- 03_profile_data.sql
-- STEP 3: LOOK AT THE DATA BEFORE JUDGING IT ("DATA PROFILING")
-- =====================================================================
-- Nothing is changed here. We only ask questions. The answers tell us
-- which QC rules make sense. Run each query one at a time (Ctrl+Enter).

USE warehouse_qc;

-- Q1. Is every SKU unique? (if total_rows > unique_skus we have duplicates)
SELECT COUNT(*) AS total_rows, COUNT(DISTINCT sku) AS unique_skus FROM raw_inventory;
SELECT COUNT(*) AS total_rows, COUNT(DISTINCT sku) AS unique_skus FROM clean_inventory;

-- Q2. What values exist in the text columns? (typos show up as extra groups, e.g. 'wh1' and 'WH1')
SELECT warehouse, COUNT(*) AS skus FROM raw_inventory GROUP BY warehouse ORDER BY warehouse;
SELECT supplier,  COUNT(*) AS skus FROM raw_inventory GROUP BY supplier  ORDER BY supplier;
SELECT category,  COUNT(*) AS skus FROM raw_inventory GROUP BY category  ORDER BY category;

-- Q3. Do the numbers look sensible? (negative stock? price below cost?)
SELECT MIN(stock_qty) AS min_stock, MAX(stock_qty) AS max_stock, ROUND(AVG(stock_qty),1) AS avg_stock,
       MIN(unit_cost) AS min_cost, MAX(unit_cost) AS max_cost,
       MIN(unit_price) AS min_price, MAX(unit_price) AS max_price
FROM raw_inventory;

-- Q4. Any empty (NULL) cells? Each result should be 0 if the data is complete.
SELECT SUM(stock_qty IS NULL) AS null_stock, SUM(supplier IS NULL OR supplier = '') AS blank_supplier,
       SUM(received_date IS NULL) AS null_date
FROM raw_inventory;

-- Q5. What time period does the data cover?
SELECT MIN(received_date) AS first_received, MAX(received_date) AS last_received FROM raw_inventory;
SELECT MIN(movement_date) AS first_movement, MAX(movement_date) AS last_movement FROM raw_movements;

-- Q6. How many IN vs OUT movements?
SELECT movement_type, COUNT(*) AS movements FROM raw_movements GROUP BY movement_type;

-- Q7. Do all movements belong to a real item? (LEFT JOIN keeps unmatched rows; they show NULL on the right)
SELECT COUNT(*) AS orphan_movements
FROM raw_movements m LEFT JOIN raw_inventory i ON i.item_id = m.item_id
WHERE i.item_id IS NULL;

-- Q8. Do movement warehouses agree with the inventory warehouse? (0 = they agree)
SELECT COUNT(*) AS warehouse_disagreements
FROM raw_movements m JOIN raw_inventory i ON i.item_id = m.item_id
WHERE m.warehouse <> i.warehouse;

-- Q9. Shape of the price data in $40 buckets (a text histogram)
SELECT FLOOR(unit_price/40)*40 AS price_from, COUNT(*) AS skus
FROM raw_inventory GROUP BY price_from ORDER BY price_from;
