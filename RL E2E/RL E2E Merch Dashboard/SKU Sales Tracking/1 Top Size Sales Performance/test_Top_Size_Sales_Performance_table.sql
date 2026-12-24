-- ======================================================================
-- 测试 SQL: Top Size Sales Performance 表格（Sales Top1~4 + Inventory Top1~4）
-- 所属模块: RL E2E Merch Dashboard - SKU Sales Tracking - Top Size Sales Performance
-- 关联方案: Top_Size_Sales Performance_table.md
-- 语法: MySQL 8.0+（CTE / 窗口函数；低于 8.0 不支持）
-- 用途: 验证 Power BI 八个表格视觉对象的数值口径
--       Sales: SLS Amt% / LP SLS Amt% / SLS Amt% vs LP（金额同比）；Inventory: EOH Amt% / LP EOH Amt% / EOH Amt% vs LP（金额同比）
--
-- ★参数区★（直接硬编码，不使用变量；切换筛选时手动修改对应值）
-- Division:              'WM'（单选，可选 WM / CW / HM / MN，每次只选一个值）
-- Platform:              'ALL'（全选，等价不筛选，SQL 中不附加条件）
-- Store Name:            'ALL'（全选，等价不筛选，SQL 中不附加条件）
-- Sales This Period:     dt ∈ ['2026-03-29', '2026-09-26']（区间汇总）
-- Sales Last Period:     dt ∈ ['2025-03-30', '2025-09-27']（区间汇总）
-- Inventory This 时点:   dt = '2026-07-25'（This Period 最后一天，单日快照）
-- Inventory Last 时点:   dt = '2025-07-26'（Last Period 最后一天，单日快照）
-- product_type 切片器:   当期 / This 侧聚合 product_type IN ('FA26', 'FA25', 'BSR', 'PF26')；
--                        Last 侧聚合（金额分母的 last_denom 与 Last 快照库存）改为同一组值的
--                        上年同季：product_type_prev IN ('FA26', 'FA25', 'BSR', 'PF26')。
--                        两组条件位于不同 WHERE 分支，不可合并；改切片器选择时同步替换两处列表
--
-- 口径还原说明:
--   1. 两表实际日期字段为 dt（非 data_date），已按数据字典核对
--   2. net_sales_amt 为 Power Query 取数新增列（数据库不存在），按行级
--      ROUND(product_qty × sales_price, 6) 等价还原后再聚合
--   3. ax_class 为 NULL / 空字符 / 纯空格时排除（对应 DAX LEN(TRIM()) > 0）
--   4. 排名用 ROW_NUMBER()（v1.2 新增 ax_class 升序决胜键，排名唯一，不再并列）；
--      金额相同时按 ax_class 升序（字母序）决胜
--   5. 占比分母 = ax_class + sku_size_category 层级（窗口 PARTITION 对应
--      DAX REMOVEFILTERS(sku_size)）
--   6. CASE 无 ELSE：行组合在对应期间无记录或金额全为 NULL 时聚合结果
--      为 NULL，对应 DAX SUM 空集返回 BLANK；当期金额为 NULL → 整行过滤
--      （对应视觉级筛选器「金额 Value 不为空」，占比 Value 空值已按 0 返回，
--      不能再作为「不为空」的筛选依据）
--   7. 占比（SLS_Amt_Pct / LP_SLS_Amt_Pct / EOH_Amt_Pct / LP_EOH_Amt_Pct）：
--      SQL 输出 NULL 对应 DAX 占比 Value 补 0 后页面显示 0.0%
--   8. vs LP = 本期金额 / LP 金额 - 1（金额同比）：LP 金额为 0 或 NULL 输出 NULL
--      （对应 DAX 返回 BLANK，Display 显示 0%）；本期金额为 0 或 NULL 且 LP 有值
--      输出 -1（Display 显示 -100.0%）；其余输出 this_amt / last_amt - 1
--   9. 行序对应 Sort Key（两级编码）：L1 分组当期金额降序，金额相同
--      按 sku_size_category 升序决胜；L2 组内 size_rank 升序——LEFT JOIN
--      indep_rl_dim.dim_t00_size_category_mapping 取 MIN(rank)（与 PBI
--      取数 SQL 同逻辑），未命中映射 COALESCE 999,999 垫底（对应 DAX 哨兵值）
--   10. product_type 切片器：This 侧聚合（cat_rank 与 row_amt 的 This 分支）加
--      product_type IN；Last 侧金额（row_amt 的 Last 分支，含窗口 last_denom）
--      与 Last 快照库存加 product_type_prev IN 同一组选中值。两组互不合并；
--      改切片器选择时同步替换两处列表
-- ======================================================================

-- ======================================================================
-- SQL 1/8: Sales Top1（Category Rank = 1）
-- ======================================================================
WITH cat_rank AS (
    SELECT
        ax_class,
        SUM(ROUND(product_qty * sales_price, 6))                                AS cat_net_sales_amt,
        ROW_NUMBER() OVER (ORDER BY SUM(ROUND(product_qty * sales_price, 6)) DESC, ax_class ASC)    AS cat_rank_no
    FROM indep_rl_dw.s02_trade_sku_data_d
    WHERE dt >= '2026-03-29'
      AND dt <= '2026-09-26'
      AND division = 'WM'
      AND product_type IN ('FA26', 'FA25', 'BSR', 'PF26')       -- 【product_type 切片器·当期】
      AND ax_class IS NOT NULL
      AND TRIM(ax_class) <> ''
    GROUP BY ax_class
),
top_category AS (
    SELECT ax_class, cat_rank_no, cat_net_sales_amt
    FROM cat_rank
    WHERE cat_rank_no = 1
),
row_amt AS (
    SELECT
        t.ax_class,
        t.sku_size_category,
        t.sku_size,
        SUM(CASE WHEN t.dt >= '2026-03-29' AND t.dt <= '2026-09-26'
                 THEN ROUND(t.product_qty * t.sales_price, 6) END)              AS this_amt,
        SUM(CASE WHEN t.dt >= '2025-03-30' AND t.dt <= '2025-09-27'
                 THEN ROUND(t.product_qty * t.sales_price, 6) END)              AS last_amt
    FROM indep_rl_dw.s02_trade_sku_data_d t
    WHERE t.division = 'WM'
      AND ( (t.dt >= '2026-03-29' AND t.dt <= '2026-09-26'
             AND t.product_type IN ('FA26', 'FA25', 'BSR', 'PF26'))        -- 【product_type 切片器·当期】
         OR (t.dt >= '2025-03-30' AND t.dt <= '2025-09-27'
             AND t.product_type_prev IN ('FA26', 'FA25', 'BSR', 'PF26'))   -- 【product_type 切片器·基线，上年同季】
      )
      AND t.ax_class IN (SELECT ax_class FROM top_category)
    GROUP BY t.ax_class, t.sku_size_category, t.sku_size
),
pct AS (
    SELECT
        r.*,
        SUM(r.this_amt) OVER (PARTITION BY r.ax_class, r.sku_size_category)    AS this_denom,
        SUM(r.last_amt) OVER (PARTITION BY r.ax_class, r.sku_size_category)    AS last_denom
    FROM row_amt r
)
SELECT
    tc.cat_rank_no        AS Category_Rank,
    tc.cat_net_sales_amt  AS Category_Amt,
    p.ax_class,
    p.sku_size_category,
    p.sku_size,
    p.this_amt                                                                  AS SLS_Amt_Value,
    p.this_amt  / NULLIF(p.this_denom, 0)                                       AS SLS_Amt_Pct,
    p.last_amt  / NULLIF(p.last_denom, 0)                                       AS LP_SLS_Amt_Pct,
    CASE WHEN p.last_amt IS NULL OR p.last_amt = 0 THEN NULL              -- LP 金额为空或 0 → BLANK（Display 显示 0%）
         WHEN p.this_amt IS NULL OR p.this_amt = 0 THEN -1               -- 本期金额为空或 0 且 LP 有值 → -1（Display 显示 -100.0%）
         ELSE p.this_amt / p.last_amt - 1
    END                                                                           AS Amt_Vs_LP
FROM pct p
JOIN top_category tc
  ON p.ax_class = tc.ax_class
LEFT JOIN (
    SELECT size, size_category, MIN(rank) AS size_rank
    FROM indep_rl_dim.dim_t00_size_category_mapping
    GROUP BY size, size_category
) sr
  ON p.sku_size = sr.size
 AND p.sku_size_category = sr.size_category
WHERE p.this_amt IS NOT NULL       -- This Period 有记录且金额非全 NULL（对应 DAX SUM 空集 = BLANK）
  AND p.this_denom IS NOT NULL
  AND p.this_denom <> 0            -- 分组分母为 0 属金额正负抵消的极端情形；DAX 此时占比补 0 显示 0.0%，SQL 仍过滤该行
ORDER BY
    p.this_denom DESC,                                                        -- L1 分组当期金额降序
    p.sku_size_category ASC,                                                   -- L1 决胜：金额相同时按 sku_size_category 升序
    COALESCE(sr.size_rank, 999999) ASC;                                       -- L2 组内 size_rank 升序（空值垫底）

-- ======================================================================
-- SQL 2/8: Sales Top2（Category Rank = 2）
-- ======================================================================
WITH cat_rank AS (
    SELECT
        ax_class,
        SUM(ROUND(product_qty * sales_price, 6))                                AS cat_net_sales_amt,
        ROW_NUMBER() OVER (ORDER BY SUM(ROUND(product_qty * sales_price, 6)) DESC, ax_class ASC)    AS cat_rank_no
    FROM indep_rl_dw.s02_trade_sku_data_d
    WHERE dt >= '2026-03-29'
      AND dt <= '2026-09-26'
      AND division = 'WM'
      AND product_type IN ('FA26', 'FA25', 'BSR', 'PF26')       -- 【product_type 切片器·当期】
      AND ax_class IS NOT NULL
      AND TRIM(ax_class) <> ''
    GROUP BY ax_class
),
top_category AS (
    SELECT ax_class, cat_rank_no, cat_net_sales_amt
    FROM cat_rank
    WHERE cat_rank_no = 2
),
row_amt AS (
    SELECT
        t.ax_class,
        t.sku_size_category,
        t.sku_size,
        SUM(CASE WHEN t.dt >= '2026-03-29' AND t.dt <= '2026-09-26'
                 THEN ROUND(t.product_qty * t.sales_price, 6) END)              AS this_amt,
        SUM(CASE WHEN t.dt >= '2025-03-30' AND t.dt <= '2025-09-27'
                 THEN ROUND(t.product_qty * t.sales_price, 6) END)              AS last_amt
    FROM indep_rl_dw.s02_trade_sku_data_d t
    WHERE t.division = 'WM'
      AND ( (t.dt >= '2026-03-29' AND t.dt <= '2026-09-26'
             AND t.product_type IN ('FA26', 'FA25', 'BSR', 'PF26'))        -- 【product_type 切片器·当期】
         OR (t.dt >= '2025-03-30' AND t.dt <= '2025-09-27'
             AND t.product_type_prev IN ('FA26', 'FA25', 'BSR', 'PF26'))   -- 【product_type 切片器·基线，上年同季】
      )
      AND t.ax_class IN (SELECT ax_class FROM top_category)
    GROUP BY t.ax_class, t.sku_size_category, t.sku_size
),
pct AS (
    SELECT
        r.*,
        SUM(r.this_amt) OVER (PARTITION BY r.ax_class, r.sku_size_category)    AS this_denom,
        SUM(r.last_amt) OVER (PARTITION BY r.ax_class, r.sku_size_category)    AS last_denom
    FROM row_amt r
)
SELECT
    tc.cat_rank_no        AS Category_Rank,
    tc.cat_net_sales_amt  AS Category_Amt,
    p.ax_class,
    p.sku_size_category,
    p.sku_size,
    p.this_amt                                                                  AS SLS_Amt_Value,
    p.this_amt  / NULLIF(p.this_denom, 0)                                       AS SLS_Amt_Pct,
    p.last_amt  / NULLIF(p.last_denom, 0)                                       AS LP_SLS_Amt_Pct,
    CASE WHEN p.last_amt IS NULL OR p.last_amt = 0 THEN NULL              -- LP 金额为空或 0 → BLANK（Display 显示 0%）
         WHEN p.this_amt IS NULL OR p.this_amt = 0 THEN -1               -- 本期金额为空或 0 且 LP 有值 → -1（Display 显示 -100.0%）
         ELSE p.this_amt / p.last_amt - 1
    END                                                                           AS Amt_Vs_LP
FROM pct p
JOIN top_category tc
  ON p.ax_class = tc.ax_class
LEFT JOIN (
    SELECT size, size_category, MIN(rank) AS size_rank
    FROM indep_rl_dim.dim_t00_size_category_mapping
    GROUP BY size, size_category
) sr
  ON p.sku_size = sr.size
 AND p.sku_size_category = sr.size_category
WHERE p.this_amt IS NOT NULL
  AND p.this_denom IS NOT NULL
  AND p.this_denom <> 0
ORDER BY
    p.this_denom DESC,                                                        -- L1 分组当期金额降序
    p.sku_size_category ASC,                                                   -- L1 决胜：金额相同时按 sku_size_category 升序
    COALESCE(sr.size_rank, 999999) ASC;                                       -- L2 组内 size_rank 升序（空值垫底）

-- ======================================================================
-- SQL 3/8: Sales Top3（Category Rank = 3）
-- ======================================================================
WITH cat_rank AS (
    SELECT
        ax_class,
        SUM(ROUND(product_qty * sales_price, 6))                                AS cat_net_sales_amt,
        ROW_NUMBER() OVER (ORDER BY SUM(ROUND(product_qty * sales_price, 6)) DESC, ax_class ASC)    AS cat_rank_no
    FROM indep_rl_dw.s02_trade_sku_data_d
    WHERE dt >= '2026-03-29'
      AND dt <= '2026-09-26'
      AND division = 'WM'
      AND product_type IN ('FA26', 'FA25', 'BSR', 'PF26')       -- 【product_type 切片器·当期】
      AND ax_class IS NOT NULL
      AND TRIM(ax_class) <> ''
    GROUP BY ax_class
),
top_category AS (
    SELECT ax_class, cat_rank_no, cat_net_sales_amt
    FROM cat_rank
    WHERE cat_rank_no = 3
),
row_amt AS (
    SELECT
        t.ax_class,
        t.sku_size_category,
        t.sku_size,
        SUM(CASE WHEN t.dt >= '2026-03-29' AND t.dt <= '2026-09-26'
                 THEN ROUND(t.product_qty * t.sales_price, 6) END)              AS this_amt,
        SUM(CASE WHEN t.dt >= '2025-03-30' AND t.dt <= '2025-09-27'
                 THEN ROUND(t.product_qty * t.sales_price, 6) END)              AS last_amt
    FROM indep_rl_dw.s02_trade_sku_data_d t
    WHERE t.division = 'WM'
      AND ( (t.dt >= '2026-03-29' AND t.dt <= '2026-09-26'
             AND t.product_type IN ('FA26', 'FA25', 'BSR', 'PF26'))        -- 【product_type 切片器·当期】
         OR (t.dt >= '2025-03-30' AND t.dt <= '2025-09-27'
             AND t.product_type_prev IN ('FA26', 'FA25', 'BSR', 'PF26'))   -- 【product_type 切片器·基线，上年同季】
      )
      AND t.ax_class IN (SELECT ax_class FROM top_category)
    GROUP BY t.ax_class, t.sku_size_category, t.sku_size
),
pct AS (
    SELECT
        r.*,
        SUM(r.this_amt) OVER (PARTITION BY r.ax_class, r.sku_size_category)    AS this_denom,
        SUM(r.last_amt) OVER (PARTITION BY r.ax_class, r.sku_size_category)    AS last_denom
    FROM row_amt r
)
SELECT
    tc.cat_rank_no        AS Category_Rank,
    tc.cat_net_sales_amt  AS Category_Amt,
    p.ax_class,
    p.sku_size_category,
    p.sku_size,
    p.this_amt                                                                  AS SLS_Amt_Value,
    p.this_amt  / NULLIF(p.this_denom, 0)                                       AS SLS_Amt_Pct,
    p.last_amt  / NULLIF(p.last_denom, 0)                                       AS LP_SLS_Amt_Pct,
    CASE WHEN p.last_amt IS NULL OR p.last_amt = 0 THEN NULL              -- LP 金额为空或 0 → BLANK（Display 显示 0%）
         WHEN p.this_amt IS NULL OR p.this_amt = 0 THEN -1               -- 本期金额为空或 0 且 LP 有值 → -1（Display 显示 -100.0%）
         ELSE p.this_amt / p.last_amt - 1
    END                                                                           AS Amt_Vs_LP
FROM pct p
JOIN top_category tc
  ON p.ax_class = tc.ax_class
LEFT JOIN (
    SELECT size, size_category, MIN(rank) AS size_rank
    FROM indep_rl_dim.dim_t00_size_category_mapping
    GROUP BY size, size_category
) sr
  ON p.sku_size = sr.size
 AND p.sku_size_category = sr.size_category
WHERE p.this_amt IS NOT NULL
  AND p.this_denom IS NOT NULL
  AND p.this_denom <> 0
ORDER BY
    p.this_denom DESC,                                                        -- L1 分组当期金额降序
    p.sku_size_category ASC,                                                   -- L1 决胜：金额相同时按 sku_size_category 升序
    COALESCE(sr.size_rank, 999999) ASC;                                       -- L2 组内 size_rank 升序（空值垫底）

-- ======================================================================
-- SQL 4/8: Sales Top4（Category Rank = 4）
-- ======================================================================
WITH cat_rank AS (
    SELECT
        ax_class,
        SUM(ROUND(product_qty * sales_price, 6))                                AS cat_net_sales_amt,
        ROW_NUMBER() OVER (ORDER BY SUM(ROUND(product_qty * sales_price, 6)) DESC, ax_class ASC)    AS cat_rank_no
    FROM indep_rl_dw.s02_trade_sku_data_d
    WHERE dt >= '2026-03-29'
      AND dt <= '2026-09-26'
      AND division = 'WM'
      AND product_type IN ('FA26', 'FA25', 'BSR', 'PF26')       -- 【product_type 切片器·当期】
      AND ax_class IS NOT NULL
      AND TRIM(ax_class) <> ''
    GROUP BY ax_class
),
top_category AS (
    SELECT ax_class, cat_rank_no, cat_net_sales_amt
    FROM cat_rank
    WHERE cat_rank_no = 4
),
row_amt AS (
    SELECT
        t.ax_class,
        t.sku_size_category,
        t.sku_size,
        SUM(CASE WHEN t.dt >= '2026-03-29' AND t.dt <= '2026-09-26'
                 THEN ROUND(t.product_qty * t.sales_price, 6) END)              AS this_amt,
        SUM(CASE WHEN t.dt >= '2025-03-30' AND t.dt <= '2025-09-27'
                 THEN ROUND(t.product_qty * t.sales_price, 6) END)              AS last_amt
    FROM indep_rl_dw.s02_trade_sku_data_d t
    WHERE t.division = 'WM'
      AND ( (t.dt >= '2026-03-29' AND t.dt <= '2026-09-26'
             AND t.product_type IN ('FA26', 'FA25', 'BSR', 'PF26'))        -- 【product_type 切片器·当期】
         OR (t.dt >= '2025-03-30' AND t.dt <= '2025-09-27'
             AND t.product_type_prev IN ('FA26', 'FA25', 'BSR', 'PF26'))   -- 【product_type 切片器·基线，上年同季】
      )
      AND t.ax_class IN (SELECT ax_class FROM top_category)
    GROUP BY t.ax_class, t.sku_size_category, t.sku_size
),
pct AS (
    SELECT
        r.*,
        SUM(r.this_amt) OVER (PARTITION BY r.ax_class, r.sku_size_category)    AS this_denom,
        SUM(r.last_amt) OVER (PARTITION BY r.ax_class, r.sku_size_category)    AS last_denom
    FROM row_amt r
)
SELECT
    tc.cat_rank_no        AS Category_Rank,
    tc.cat_net_sales_amt  AS Category_Amt,
    p.ax_class,
    p.sku_size_category,
    p.sku_size,
    p.this_amt                                                                  AS SLS_Amt_Value,
    p.this_amt  / NULLIF(p.this_denom, 0)                                       AS SLS_Amt_Pct,
    p.last_amt  / NULLIF(p.last_denom, 0)                                       AS LP_SLS_Amt_Pct,
    CASE WHEN p.last_amt IS NULL OR p.last_amt = 0 THEN NULL              -- LP 金额为空或 0 → BLANK（Display 显示 0%）
         WHEN p.this_amt IS NULL OR p.this_amt = 0 THEN -1               -- 本期金额为空或 0 且 LP 有值 → -1（Display 显示 -100.0%）
         ELSE p.this_amt / p.last_amt - 1
    END                                                                           AS Amt_Vs_LP
FROM pct p
JOIN top_category tc
  ON p.ax_class = tc.ax_class
LEFT JOIN (
    SELECT size, size_category, MIN(rank) AS size_rank
    FROM indep_rl_dim.dim_t00_size_category_mapping
    GROUP BY size, size_category
) sr
  ON p.sku_size = sr.size
 AND p.sku_size_category = sr.size_category
WHERE p.this_amt IS NOT NULL
  AND p.this_denom IS NOT NULL
  AND p.this_denom <> 0
ORDER BY
    p.this_denom DESC,                                                        -- L1 分组当期金额降序
    p.sku_size_category ASC,                                                   -- L1 决胜：金额相同时按 sku_size_category 升序
    COALESCE(sr.size_rank, 999999) ASC;                                       -- L2 组内 size_rank 升序（空值垫底）

-- ======================================================================
-- SQL 5/8: Inventory Top1（Category Rank = 1）
-- 排名与指标均为期末时点：This = dt '2026-07-25'，Last = dt '2025-07-26'
-- inv 表无 platform / shop_name 字段，筛选仅 date + Division（口径限制见方案文档注意事项 1）
-- ======================================================================
WITH cat_rank AS (
    SELECT
        ax_class,
        SUM(msrp_inv_amt)                                                       AS cat_eoh_amt,
        ROW_NUMBER() OVER (ORDER BY SUM(msrp_inv_amt) DESC, ax_class ASC)                            AS cat_rank_no
    FROM indep_rl_dw.s02_inventory_stock_sales_detail_d
    WHERE dt = '2026-07-25'
      AND division = 'WM'
      AND product_type IN ('FA26', 'FA25', 'BSR', 'PF26')       -- 【product_type 切片器·当期】
      AND ax_class IS NOT NULL
      AND TRIM(ax_class) <> ''
    GROUP BY ax_class
),
top_category AS (
    SELECT ax_class, cat_rank_no, cat_eoh_amt
    FROM cat_rank
    WHERE cat_rank_no = 1
),
row_amt AS (
    SELECT
        t.ax_class,
        t.sku_size_category,
        t.sku_size,
        SUM(CASE WHEN t.dt = '2026-07-25' THEN t.msrp_inv_amt END)               AS this_amt,
        SUM(CASE WHEN t.dt = '2025-07-26' THEN t.msrp_inv_amt END)               AS last_amt
    FROM indep_rl_dw.s02_inventory_stock_sales_detail_d t
    WHERE t.division = 'WM'
      AND ( (t.dt = '2026-07-25' AND t.product_type IN ('FA26', 'FA25', 'BSR', 'PF26'))       -- 【product_type 切片器·当期】
         OR (t.dt = '2025-07-26' AND t.product_type_prev IN ('FA26', 'FA25', 'BSR', 'PF26'))  -- 【product_type 切片器·基线，上年同季】
      )
      AND t.ax_class IN (SELECT ax_class FROM top_category)
    GROUP BY t.ax_class, t.sku_size_category, t.sku_size
),
pct AS (
    SELECT
        r.*,
        SUM(r.this_amt) OVER (PARTITION BY r.ax_class, r.sku_size_category)     AS this_denom,
        SUM(r.last_amt) OVER (PARTITION BY r.ax_class, r.sku_size_category)     AS last_denom
    FROM row_amt r
)
SELECT
    tc.cat_rank_no        AS Category_Rank,
    tc.cat_eoh_amt        AS Category_Amt,
    p.ax_class,
    p.sku_size_category,
    p.sku_size,
    p.this_amt                                                                  AS EOH_Amt_Value,
    p.this_amt  / NULLIF(p.this_denom, 0)                                       AS EOH_Amt_Pct,
    p.last_amt  / NULLIF(p.last_denom, 0)                                       AS LP_EOH_Amt_Pct,
    CASE WHEN p.last_amt IS NULL OR p.last_amt = 0 THEN NULL              -- LP 金额为空或 0 → BLANK（Display 显示 0%）
         WHEN p.this_amt IS NULL OR p.this_amt = 0 THEN -1               -- 本期金额为空或 0 且 LP 有值 → -1（Display 显示 -100.0%）
         ELSE p.this_amt / p.last_amt - 1
    END                                                                           AS Amt_Vs_LP
FROM pct p
JOIN top_category tc
  ON p.ax_class = tc.ax_class
LEFT JOIN (
    SELECT size, size_category, MIN(rank) AS size_rank
    FROM indep_rl_dim.dim_t00_size_category_mapping
    GROUP BY size, size_category
) sr
  ON p.sku_size = sr.size
 AND p.sku_size_category = sr.size_category
WHERE p.this_amt IS NOT NULL       -- This 时点有快照记录且金额非全 NULL（对应 DAX SUM 空集 = BLANK）
  AND p.this_denom IS NOT NULL
  AND p.this_denom <> 0            -- 分组分母为 0 属金额正负抵消的极端情形；DAX 此时占比补 0 显示 0.0%，SQL 仍过滤该行
ORDER BY
    p.this_denom DESC,                                                        -- L1 分组当期期末库存金额降序
    p.sku_size_category ASC,                                                   -- L1 决胜：金额相同时按 sku_size_category 升序
    COALESCE(sr.size_rank, 999999) ASC;                                       -- L2 组内 size_rank 升序（空值垫底）

-- ======================================================================
-- SQL 6/8: Inventory Top2（Category Rank = 2）
-- ======================================================================
WITH cat_rank AS (
    SELECT
        ax_class,
        SUM(msrp_inv_amt)                                                       AS cat_eoh_amt,
        ROW_NUMBER() OVER (ORDER BY SUM(msrp_inv_amt) DESC, ax_class ASC)                            AS cat_rank_no
    FROM indep_rl_dw.s02_inventory_stock_sales_detail_d
    WHERE dt = '2026-07-25'
      AND division = 'WM'
      AND product_type IN ('FA26', 'FA25', 'BSR', 'PF26')       -- 【product_type 切片器·当期】
      AND ax_class IS NOT NULL
      AND TRIM(ax_class) <> ''
    GROUP BY ax_class
),
top_category AS (
    SELECT ax_class, cat_rank_no, cat_eoh_amt
    FROM cat_rank
    WHERE cat_rank_no = 2
),
row_amt AS (
    SELECT
        t.ax_class,
        t.sku_size_category,
        t.sku_size,
        SUM(CASE WHEN t.dt = '2026-07-25' THEN t.msrp_inv_amt END)               AS this_amt,
        SUM(CASE WHEN t.dt = '2025-07-26' THEN t.msrp_inv_amt END)               AS last_amt
    FROM indep_rl_dw.s02_inventory_stock_sales_detail_d t
    WHERE t.division = 'WM'
      AND ( (t.dt = '2026-07-25' AND t.product_type IN ('FA26', 'FA25', 'BSR', 'PF26'))       -- 【product_type 切片器·当期】
         OR (t.dt = '2025-07-26' AND t.product_type_prev IN ('FA26', 'FA25', 'BSR', 'PF26'))  -- 【product_type 切片器·基线，上年同季】
      )
      AND t.ax_class IN (SELECT ax_class FROM top_category)
    GROUP BY t.ax_class, t.sku_size_category, t.sku_size
),
pct AS (
    SELECT
        r.*,
        SUM(r.this_amt) OVER (PARTITION BY r.ax_class, r.sku_size_category)     AS this_denom,
        SUM(r.last_amt) OVER (PARTITION BY r.ax_class, r.sku_size_category)     AS last_denom
    FROM row_amt r
)
SELECT
    tc.cat_rank_no        AS Category_Rank,
    tc.cat_eoh_amt        AS Category_Amt,
    p.ax_class,
    p.sku_size_category,
    p.sku_size,
    p.this_amt                                                                  AS EOH_Amt_Value,
    p.this_amt  / NULLIF(p.this_denom, 0)                                       AS EOH_Amt_Pct,
    p.last_amt  / NULLIF(p.last_denom, 0)                                       AS LP_EOH_Amt_Pct,
    CASE WHEN p.last_amt IS NULL OR p.last_amt = 0 THEN NULL              -- LP 金额为空或 0 → BLANK（Display 显示 0%）
         WHEN p.this_amt IS NULL OR p.this_amt = 0 THEN -1               -- 本期金额为空或 0 且 LP 有值 → -1（Display 显示 -100.0%）
         ELSE p.this_amt / p.last_amt - 1
    END                                                                           AS Amt_Vs_LP
FROM pct p
JOIN top_category tc
  ON p.ax_class = tc.ax_class
LEFT JOIN (
    SELECT size, size_category, MIN(rank) AS size_rank
    FROM indep_rl_dim.dim_t00_size_category_mapping
    GROUP BY size, size_category
) sr
  ON p.sku_size = sr.size
 AND p.sku_size_category = sr.size_category
WHERE p.this_amt IS NOT NULL
  AND p.this_denom IS NOT NULL
  AND p.this_denom <> 0
ORDER BY
    p.this_denom DESC,                                                        -- L1 分组当期金额降序
    p.sku_size_category ASC,                                                   -- L1 决胜：金额相同时按 sku_size_category 升序
    COALESCE(sr.size_rank, 999999) ASC;                                       -- L2 组内 size_rank 升序（空值垫底）

-- ======================================================================
-- SQL 7/8: Inventory Top3（Category Rank = 3）
-- ======================================================================
WITH cat_rank AS (
    SELECT
        ax_class,
        SUM(msrp_inv_amt)                                                       AS cat_eoh_amt,
        ROW_NUMBER() OVER (ORDER BY SUM(msrp_inv_amt) DESC, ax_class ASC)                            AS cat_rank_no
    FROM indep_rl_dw.s02_inventory_stock_sales_detail_d
    WHERE dt = '2026-07-25'
      AND division = 'WM'
      AND product_type IN ('FA26', 'FA25', 'BSR', 'PF26')       -- 【product_type 切片器·当期】
      AND ax_class IS NOT NULL
      AND TRIM(ax_class) <> ''
    GROUP BY ax_class
),
top_category AS (
    SELECT ax_class, cat_rank_no, cat_eoh_amt
    FROM cat_rank
    WHERE cat_rank_no = 3
),
row_amt AS (
    SELECT
        t.ax_class,
        t.sku_size_category,
        t.sku_size,
        SUM(CASE WHEN t.dt = '2026-07-25' THEN t.msrp_inv_amt END)               AS this_amt,
        SUM(CASE WHEN t.dt = '2025-07-26' THEN t.msrp_inv_amt END)               AS last_amt
    FROM indep_rl_dw.s02_inventory_stock_sales_detail_d t
    WHERE t.division = 'WM'
      AND ( (t.dt = '2026-07-25' AND t.product_type IN ('FA26', 'FA25', 'BSR', 'PF26'))       -- 【product_type 切片器·当期】
         OR (t.dt = '2025-07-26' AND t.product_type_prev IN ('FA26', 'FA25', 'BSR', 'PF26'))  -- 【product_type 切片器·基线，上年同季】
      )
      AND t.ax_class IN (SELECT ax_class FROM top_category)
    GROUP BY t.ax_class, t.sku_size_category, t.sku_size
),
pct AS (
    SELECT
        r.*,
        SUM(r.this_amt) OVER (PARTITION BY r.ax_class, r.sku_size_category)     AS this_denom,
        SUM(r.last_amt) OVER (PARTITION BY r.ax_class, r.sku_size_category)     AS last_denom
    FROM row_amt r
)
SELECT
    tc.cat_rank_no        AS Category_Rank,
    tc.cat_eoh_amt        AS Category_Amt,
    p.ax_class,
    p.sku_size_category,
    p.sku_size,
    p.this_amt                                                                  AS EOH_Amt_Value,
    p.this_amt  / NULLIF(p.this_denom, 0)                                       AS EOH_Amt_Pct,
    p.last_amt  / NULLIF(p.last_denom, 0)                                       AS LP_EOH_Amt_Pct,
    CASE WHEN p.last_amt IS NULL OR p.last_amt = 0 THEN NULL              -- LP 金额为空或 0 → BLANK（Display 显示 0%）
         WHEN p.this_amt IS NULL OR p.this_amt = 0 THEN -1               -- 本期金额为空或 0 且 LP 有值 → -1（Display 显示 -100.0%）
         ELSE p.this_amt / p.last_amt - 1
    END                                                                           AS Amt_Vs_LP
FROM pct p
JOIN top_category tc
  ON p.ax_class = tc.ax_class
LEFT JOIN (
    SELECT size, size_category, MIN(rank) AS size_rank
    FROM indep_rl_dim.dim_t00_size_category_mapping
    GROUP BY size, size_category
) sr
  ON p.sku_size = sr.size
 AND p.sku_size_category = sr.size_category
WHERE p.this_amt IS NOT NULL
  AND p.this_denom IS NOT NULL
  AND p.this_denom <> 0
ORDER BY
    p.this_denom DESC,                                                        -- L1 分组当期金额降序
    p.sku_size_category ASC,                                                   -- L1 决胜：金额相同时按 sku_size_category 升序
    COALESCE(sr.size_rank, 999999) ASC;                                       -- L2 组内 size_rank 升序（空值垫底）

-- ======================================================================
-- SQL 8/8: Inventory Top4（Category Rank = 4）
-- ======================================================================
WITH cat_rank AS (
    SELECT
        ax_class,
        SUM(msrp_inv_amt)                                                       AS cat_eoh_amt,
        ROW_NUMBER() OVER (ORDER BY SUM(msrp_inv_amt) DESC, ax_class ASC)                            AS cat_rank_no
    FROM indep_rl_dw.s02_inventory_stock_sales_detail_d
    WHERE dt = '2026-07-25'
      AND division = 'WM'
      AND product_type IN ('FA26', 'FA25', 'BSR', 'PF26')       -- 【product_type 切片器·当期】
      AND ax_class IS NOT NULL
      AND TRIM(ax_class) <> ''
    GROUP BY ax_class
),
top_category AS (
    SELECT ax_class, cat_rank_no, cat_eoh_amt
    FROM cat_rank
    WHERE cat_rank_no = 4
),
row_amt AS (
    SELECT
        t.ax_class,
        t.sku_size_category,
        t.sku_size,
        SUM(CASE WHEN t.dt = '2026-07-25' THEN t.msrp_inv_amt END)               AS this_amt,
        SUM(CASE WHEN t.dt = '2025-07-26' THEN t.msrp_inv_amt END)               AS last_amt
    FROM indep_rl_dw.s02_inventory_stock_sales_detail_d t
    WHERE t.division = 'WM'
      AND ( (t.dt = '2026-07-25' AND t.product_type IN ('FA26', 'FA25', 'BSR', 'PF26'))       -- 【product_type 切片器·当期】
         OR (t.dt = '2025-07-26' AND t.product_type_prev IN ('FA26', 'FA25', 'BSR', 'PF26'))  -- 【product_type 切片器·基线，上年同季】
      )
      AND t.ax_class IN (SELECT ax_class FROM top_category)
    GROUP BY t.ax_class, t.sku_size_category, t.sku_size
),
pct AS (
    SELECT
        r.*,
        SUM(r.this_amt) OVER (PARTITION BY r.ax_class, r.sku_size_category)     AS this_denom,
        SUM(r.last_amt) OVER (PARTITION BY r.ax_class, r.sku_size_category)     AS last_denom
    FROM row_amt r
)
SELECT
    tc.cat_rank_no        AS Category_Rank,
    tc.cat_eoh_amt        AS Category_Amt,
    p.ax_class,
    p.sku_size_category,
    p.sku_size,
    p.this_amt                                                                  AS EOH_Amt_Value,
    p.this_amt  / NULLIF(p.this_denom, 0)                                       AS EOH_Amt_Pct,
    p.last_amt  / NULLIF(p.last_denom, 0)                                       AS LP_EOH_Amt_Pct,
    CASE WHEN p.last_amt IS NULL OR p.last_amt = 0 THEN NULL              -- LP 金额为空或 0 → BLANK（Display 显示 0%）
         WHEN p.this_amt IS NULL OR p.this_amt = 0 THEN -1               -- 本期金额为空或 0 且 LP 有值 → -1（Display 显示 -100.0%）
         ELSE p.this_amt / p.last_amt - 1
    END                                                                           AS Amt_Vs_LP
FROM pct p
JOIN top_category tc
  ON p.ax_class = tc.ax_class
LEFT JOIN (
    SELECT size, size_category, MIN(rank) AS size_rank
    FROM indep_rl_dim.dim_t00_size_category_mapping
    GROUP BY size, size_category
) sr
  ON p.sku_size = sr.size
 AND p.sku_size_category = sr.size_category
WHERE p.this_amt IS NOT NULL
  AND p.this_denom IS NOT NULL
  AND p.this_denom <> 0
ORDER BY
    p.this_denom DESC,                                                        -- L1 分组当期金额降序
    p.sku_size_category ASC,                                                   -- L1 决胜：金额相同时按 sku_size_category 升序
    COALESCE(sr.size_rank, 999999) ASC;                                       -- L2 组内 size_rank 升序（空值垫底）
