-- =====================================================================
-- 02_load_data.sql
-- STEP 2: COPY THE CSV FILES INTO THE RAW TABLES
-- =====================================================================
-- BEFORE RUNNING:
--  (a) Run this in Workbench to find the ONLY folder MySQL may read files from:
--          SHOW VARIABLES LIKE 'secure_file_priv';
--  (b) Copy both CSV files into that folder.
--  (c) Make the path below match it. Use FORWARD slashes (/) even on Windows.
--
-- If you see "Incorrect date value" errors, your CSV was probably saved on Windows
-- (line ends are \r\n). Change LINES TERMINATED BY '\n' to '\r\n' in both statements.

USE warehouse_qc;

TRUNCATE TABLE raw_inventory;       -- empty the tables first so re-running never duplicates rows
TRUNCATE TABLE raw_movements;

LOAD DATA INFILE 'C:/ProgramData/MySQL/MySQL Server 8.0/Uploads/inventory_full_retail_warehouse.csv'
INTO TABLE raw_inventory
FIELDS TERMINATED BY ',' OPTIONALLY ENCLOSED BY '"'
LINES TERMINATED BY '\n'
IGNORE 1 ROWS;                      -- skip the header row (column names)

LOAD DATA INFILE 'C:/ProgramData/MySQL/MySQL Server 8.0/Uploads/inventory_movement_log.csv'
INTO TABLE raw_movements
FIELDS TERMINATED BY ',' OPTIONALLY ENCLOSED BY '"'
LINES TERMINATED BY '\n'
IGNORE 1 ROWS;

-- Check: must show 25000 and 137951
SELECT 'raw_inventory' AS table_name, COUNT(*) AS rows_loaded FROM raw_inventory
UNION ALL
SELECT 'raw_movements', COUNT(*) FROM raw_movements;

-- Peek at the first rows (LIMIT 5 = only show 5, never run SELECT * on 138K rows!)
SELECT * FROM raw_inventory LIMIT 5;
SELECT * FROM raw_movements LIMIT 5;
