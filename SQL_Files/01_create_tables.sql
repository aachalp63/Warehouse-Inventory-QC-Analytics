-- =====================================================================
-- 01_create_tables.sql
-- STEP 1: BUILD THE EMPTY "BOXES" (TABLES) THAT WILL HOLD OUR DATA
-- =====================================================================
-- A DATABASE is like a folder. A TABLE is like one Excel sheet inside it.
-- We make 4 tables:
--   raw_inventory   <- copy of inventory CSV exactly as received (never edited)
--   raw_movements   <- copy of movement-log CSV exactly as received (never edited)
--   clean_inventory <- tidied version of raw_inventory (built in step 4)
--   qc_issues       <- one row for every problem the QC rules find (step 5)
--
-- WARNING: this script DELETES and re-creates everything, so you can run
-- the whole project again from zero any time. Do not run it on data you want to keep.

CREATE DATABASE IF NOT EXISTS warehouse_qc;
USE warehouse_qc;

-- Remove old views and tables first (IF EXISTS = "no error if they aren't there yet")
DROP VIEW IF EXISTS qc_summary_type, qc_summary_severity, qc_summary_warehouse,
                    qc_summary_type_warehouse, qc_summary_supplier, qc_summary_month,
                    qc_top_skus, qc_data_quality, qc_issue_log,
                    qc_movement_by_wh_cat, qc_inventory_export;
DROP TABLE IF EXISTS qc_issues, clean_inventory, raw_movements, raw_inventory;

-- ---------- RAW TABLE 1: inventory (one row = one SKU / product) ----------
CREATE TABLE raw_inventory (
  item_id        INT PRIMARY KEY,        -- unique number for each row
  sku            VARCHAR(50),            -- product code like SKU-00001 (NOT forced unique, so we can DETECT duplicates)
  item_name      VARCHAR(100),           -- Keyboard, Router ...
  category       VARCHAR(50),
  warehouse      VARCHAR(10),            -- WH1..WH4
  stock_qty      INT,                    -- units on hand
  reorder_level  INT,                    -- when stock falls to this, we should reorder
  supplier       VARCHAR(100),
  unit_cost      DECIMAL(10,2),          -- 2 decimal places, exact (good for money)
  unit_price     DECIMAL(10,2),
  received_date  DATE
);

-- ---------- RAW TABLE 2: movement log (one row = one stock movement) ----------
CREATE TABLE raw_movements (
  movement_id      INT PRIMARY KEY,
  item_id          INT,
  sku              VARCHAR(50),
  warehouse        VARCHAR(10),
  movement_type    ENUM('IN','OUT'),     -- only these two values are allowed
  quantity_change  INT,                  -- how many units moved
  qty_before       INT,                  -- stock before the movement
  qty_after        INT,                  -- stock after the movement (as logged)
  movement_date    DATE,
  INDEX idx_mov_item (item_id)           -- an index = a book's index; makes lookups by item_id fast
);

-- ---------- CLEAN TABLE: same columns as raw_inventory ----------
CREATE TABLE clean_inventory LIKE raw_inventory;      -- LIKE = copy the structure
ALTER TABLE clean_inventory
  ADD load_timestamp TIMESTAMP DEFAULT CURRENT_TIMESTAMP;   -- when each row was cleaned

-- ---------- ISSUE TABLE: the heart of the project ----------
CREATE TABLE qc_issues (
  issue_id           INT AUTO_INCREMENT PRIMARY KEY,   -- 1,2,3... assigned automatically
  item_id            INT,
  sku                VARCHAR(50),
  warehouse          VARCHAR(10),
  issue_type         VARCHAR(50),       -- DUPLICATE_SKU, REORDER_BREACH ...
  issue_description  VARCHAR(255),      -- plain-English explanation
  severity           VARCHAR(10),       -- HIGH / MEDIUM / LOW
  metric_value       DECIMAL(12,3),     -- the number behind the issue (gap, z-score, variance...)
  record_date        DATE,              -- date of the record that has the problem
  source_table       VARCHAR(50),       -- where we found it
  detected_on        TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
  INDEX idx_issue_item (item_id),
  INDEX idx_issue_type (issue_type)
);

-- Check: should list 4 tables
SHOW TABLES;
