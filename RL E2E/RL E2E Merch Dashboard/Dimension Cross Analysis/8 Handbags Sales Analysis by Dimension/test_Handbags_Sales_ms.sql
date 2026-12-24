-- ======================================================================
-- 测试 SQL: Handbags Sales_ms（四段：总计 / spu_model / spu_model+ax_sub_class
--           / 五维明细，分别对齐字段参数切换的四种行维度状态）
-- 所属模块: RL E2E Merch Dashboard - Dimension Cross Analysis - Handbags
--           Sales Analysis by Dimension【字段参数动态行维度矩阵】
-- 关联方案: Handbags_Sales_ms.md
-- 语法: MySQL 8.0+（CTE / 窗口函数 / NULL 安全等于 <=>）
-- 结构: 四段独立执行，对齐 PBI 矩阵的四种行维度状态：
--       SQL 1/4 总计行（无分组——ISINSCOPE 全 FALSE，分子分母同范围）
--       SQL 2/4 字段参数单选 Model（spu_model 分组）
--       SQL 3/4 字段参数多选 Model + Subclass（spu_model + ax_sub_class 分组）
--       SQL 4/4 字段参数全选五维（spu_model + ax_sub_class + product_type +
--              ax_class + sku_size 分组，明细级组合）
--
-- ★参数区★（当前为字面量直嵌，修改参数时对四段全文替换对应日期 / 维度值）
-- 渠道 Button_Store_Name: 'TTL'（六店铺实际值 IN：TM / JD / RLE_CN / DY_Family /
--                        DY_W / DY_M；单渠道对数时将 IN (...) 替换为
--                        shop_name = '对应实际值'，四段同步替换）；
--                        例外：ST% 分子（v1.1 全渠道）不替换——各段 st_this
--                        不带 shop_name 条件，单渠道时保持原样
-- This Period:     dt ∈ ['2026-03-29', '2026-07-25']（区间汇总）
-- Last Period:     dt ∈ ['2025-03-30', '2025-07-26']（区间汇总，vs LP 基线）
-- Inventory This 快照日: dt = '2026-07-25'（This Period 区间最后一天，单日快照）
-- Inventory LP 快照日:   dt = '2025-07-26'（Last Period 区间最后一天，单日快照）
-- product_type 切片器: 当期 / This 侧聚合 product_type IN ('FA26', 'FA25', 'BSR', 'PF26')；
--                      LP 基线聚合（含 LP 快照日库存）改用同一组值的上年同季：
--                      product_type_prev IN ('FA26', 'FA25', 'BSR', 'PF26')。
--                      两组条件分别位于不同 CTE，不可合并；改切片器选择时同步替换两组
-- 其余商品维度切片器:    全选（等价不筛选，不附加条件；如需单项筛选，在
--                        trade / inv 两侧 WHERE 按已建关系字段同步附加）
--
-- 口径还原说明:
--   1. 两张 s02 表日期字段为 dt（非 data_date）；trade 表 net_sales_amt 为
--      PBI 模型内 Power Query 行级列（ROUND(product_qty × sales_price, 6)），
--      数据库无此列，SQL 按行级乘积还原后聚合；product_qty 直接聚合
--   2. 行值域 = trade WHERE ax_class = 'Handbags' 的分组列 DISTINCT（全期，
--      不受时间 / 渠道 / product_type 切片器限制——dt、渠道与 product_type
--      均在度量值 CALCULATE 内显式施加，不参与行值域生成）；inv 侧纯库存
--      组合（trade 无记录）不在行值域，PBI 页面无对应行，SQL 经值域 LEFT JOIN
--      天然排除；若模型加载层含其他过滤（渠道 / 日期），值域子查询与聚合
--      WHERE 需同步附加。选中外的季度 / 组合在页面被切片器与 IsEmpty 隐藏，
--      对数时忽略
--   3. 维度列含 NULL 时归为一组（对应 PBI 行显示 (Blank)）；值域与聚合
--      JOIN 使用 NULL 安全等于 <=> 保证 NULL 组合正确关联
--   4. 占比分母：This 侧 = 当前期 CTE 的窗口 SUM() OVER ()（对应 DAX
--      ALLSELECTED(trade 五个动态维度列) 整体移除行区域分组——分母恒为
--      Handbags + 当前渠道 + 所选期间 + 切片器选中 product_type 的全量，
--      与分组粒度 / 字段参数选择无关）；LP 侧取无分组的 trade_total_lp
--      （Last Period + prev 选中值全量），对应 DAX 用切片器外部选中值构造的
--      prev 过滤器，不受行值域影响
--   5. EOH 库存侧不附加渠道条件（inv 表无 shop_name 字段）；ST% 销售侧自
--      v1.1 起亦为全渠道（独立 st_this CTE，不带 shop_name 条件；DAX 侧
--      整表 REMOVEFILTERS 两张渠道维度表），两侧口径已对齐；ST% 结果
--      不随渠道按钮 / 全局渠道切片器变化
--   6. 期末时点只取快照日单日（不可区间求和）；快照当日缺数时 PBI 度量值
--      取该日为空，不回退，SQL 对比时如发现快照日无数据需相应调整日期
--   7. SLS Amt% vs LP（度量值名称沿用旧名）自 v1.4 起为金额同比变化率：
--      t.sls_amt_this / l.sls_amt_lp - 1（PBI Display 为 #,##0%）；EOH Unit vs LP
--      为 this / last - 1 变化率（PBI Display 为 #,##0%）；两者空值规则一致
--   8. 空值行为对齐 DAX：分子 NULL 时占比输出 NULL（DIVIDE 分子 BLANK →
--      BLANK，Display 显示 0%）；vs LP 在 LP 侧为 0 或 NULL 时输出 NULL
--      （Display 显示 0%），this 侧为 0 或 NULL 且 LP 有值时输出 -1
--      （Display 显示 -100%）；ST% 分母加法任一侧 NULL 按 0 处理（DAX 算术
--      BLANK 当 0），双侧均 NULL 时输出 NULL；SQL 的 NULL 对应页面的 0 文本
--   9. IsEmpty 行可见性：SQL 输出值域全部行，七个指标全为 NULL 的行在
--      PBI 页面被视觉级筛选器隐藏（IsEmpty = 0），对数时忽略
--  10. 金额输出 RMB 原始值（PBI Value 层 ÷ Currency_ExchangeRate，RMB
--      汇率 = 1 时直接对比；Display 层拼接币种符号 #,##0）
--  11. LP 基线商品维度 = 上年同季：This 侧 CTE 用 product_type IN 选中值；
--      LP 侧 CTE 用 product_type_prev IN 同一组值（prev 仅作 WHERE 条件，
--      不进分组）。五维明细段的 LP CTE 以 product_type_prev AS product_type
--      分组，按「行 = prev」关联（行 FA26 取去年 FA25 的销售 / 库存）
--  12. EOH Unit / EOH Unit vs LP 库存数量字段为 inv_qty（This / LP 两侧一致）
-- ======================================================================


-- ======================================================================
-- SQL 1/4: 总计行（无分组；对齐 PBI 矩阵开启总计行时的合计口径——
--          ISINSCOPE 全 FALSE，五谓词全放行，SLS Amt% = 100%）
-- ======================================================================
WITH
trade_this AS (
    SELECT
        SUM(ROUND(product_qty * sales_price, 6))                   AS sls_amt_this,
        SUM(product_qty)                                           AS sls_unit_this
    FROM indep_rl_dw.s02_trade_sku_data_d
    WHERE ax_class = 'Handbags'
      AND shop_name IN ('TM', 'JD', 'RLE_CN', 'DY_Family', 'DY_W', 'DY_M')
      AND dt BETWEEN '2026-03-29' AND '2026-07-25'                 -- This Period
      AND product_type IN ('FA26', 'FA25', 'BSR', 'PF26')          -- 【product_type 切片器·当期】
),
trade_lp AS (
    SELECT
        SUM(ROUND(product_qty * sales_price, 6))                   AS sls_amt_lp
    FROM indep_rl_dw.s02_trade_sku_data_d
    WHERE ax_class = 'Handbags'
      AND shop_name IN ('TM', 'JD', 'RLE_CN', 'DY_Family', 'DY_W', 'DY_M')
      AND dt BETWEEN '2025-03-30' AND '2025-07-26'                 -- Last Period（vs LP 基线）
      AND product_type_prev IN ('FA26', 'FA25', 'BSR', 'PF26')     -- 【product_type 切片器·基线，上年同季】
),
inv_this AS (
    SELECT
        SUM(inv_qty)                                         AS eoh_unit_this,
        SUM(msrp_inv_amt)                                          AS inv_amt_this
    FROM indep_rl_dw.s02_inventory_stock_sales_detail_d
    WHERE ax_class = 'Handbags'
      AND dt = '2026-07-25'
      AND product_type IN ('FA26', 'FA25', 'BSR', 'PF26')          -- 【product_type 切片器·当期】
),
inv_lp AS (
    SELECT
        SUM(inv_qty)                                         AS eoh_unit_lp
    FROM indep_rl_dw.s02_inventory_stock_sales_detail_d
    WHERE ax_class = 'Handbags'
      AND dt = '2025-07-26'
      AND product_type_prev IN ('FA26', 'FA25', 'BSR', 'PF26')     -- 【product_type 切片器·基线，上年同季】
),
-- ST% 分子（v1.1 全渠道）：不带 shop_name 条件，与库存侧对齐
st_this AS (
    SELECT
        SUM(ROUND(product_qty * sales_price, 6))                   AS st_sls_amt_this
    FROM indep_rl_dw.s02_trade_sku_data_d
    WHERE ax_class = 'Handbags'
      AND dt BETWEEN '2026-03-29' AND '2026-07-25'
      AND product_type IN ('FA26', 'FA25', 'BSR', 'PF26')          -- 【product_type 切片器·当期】
)
SELECT
    'TOTAL'                                                         AS Row_Dimension,
    t.sls_amt_this                                                  AS SLS_Amt_RMB,
    t.sls_amt_this / NULLIF(t.sls_amt_this, 0)                      AS SLS_Amt_Pct,
    CASE
        WHEN l.sls_amt_lp IS NULL OR l.sls_amt_lp = 0 THEN NULL
        WHEN t.sls_amt_this IS NULL OR t.sls_amt_this = 0 THEN -1
        ELSE t.sls_amt_this / l.sls_amt_lp - 1
    END                                                             AS SLS_Amt_Pct_vs_LP,   -- 金额同比（沿用旧列名）
    t.sls_unit_this                                                 AS SLS_Unit,
    i.eoh_unit_this                                                 AS EOH_Unit,
    CASE
        WHEN il.eoh_unit_lp IS NULL OR il.eoh_unit_lp = 0 THEN NULL
        WHEN i.eoh_unit_this IS NULL OR i.eoh_unit_this = 0 THEN -1
        ELSE i.eoh_unit_this / il.eoh_unit_lp - 1
    END                                                             AS EOH_Unit_vs_LP,
    COALESCE(s.st_sls_amt_this, 0)
        / NULLIF(COALESCE(s.st_sls_amt_this, 0) + COALESCE(i.inv_amt_this, 0), 0)
                                                                    AS ST_Pct
FROM trade_this t
CROSS JOIN trade_lp  l
CROSS JOIN inv_this  i
CROSS JOIN inv_lp    il
CROSS JOIN st_this   s;


-- ======================================================================
-- SQL 2/4: spu_model 分组（对齐字段参数切片器单选 Model 的矩阵行）
-- ======================================================================
WITH
dim_values AS (
    SELECT DISTINCT spu_model
    FROM indep_rl_dw.s02_trade_sku_data_d
    WHERE ax_class = 'Handbags'
),
trade_this AS (
    SELECT
        spu_model,
        SUM(ROUND(product_qty * sales_price, 6))                   AS sls_amt_this,
        SUM(product_qty)                                           AS sls_unit_this
    FROM indep_rl_dw.s02_trade_sku_data_d
    WHERE ax_class = 'Handbags'
      AND shop_name IN ('TM', 'JD', 'RLE_CN', 'DY_Family', 'DY_W', 'DY_M')
      AND dt BETWEEN '2026-03-29' AND '2026-07-25'
      AND product_type IN ('FA26', 'FA25', 'BSR', 'PF26')          -- 【product_type 切片器·当期】
    GROUP BY spu_model
),
trade_lp AS (
    SELECT
        spu_model,
        SUM(ROUND(product_qty * sales_price, 6))                   AS sls_amt_lp
    FROM indep_rl_dw.s02_trade_sku_data_d
    WHERE ax_class = 'Handbags'
      AND shop_name IN ('TM', 'JD', 'RLE_CN', 'DY_Family', 'DY_W', 'DY_M')
      AND dt BETWEEN '2025-03-30' AND '2025-07-26'
      AND product_type_prev IN ('FA26', 'FA25', 'BSR', 'PF26')     -- 【product_type 切片器·基线，上年同季】
    GROUP BY spu_model
),
-- LP 占比分母：prev 选中值全量（无行分组）
trade_total_lp AS (
    SELECT
        SUM(ROUND(product_qty * sales_price, 6))                   AS sls_amt_lp_total
    FROM indep_rl_dw.s02_trade_sku_data_d
    WHERE ax_class = 'Handbags'
      AND shop_name IN ('TM', 'JD', 'RLE_CN', 'DY_Family', 'DY_W', 'DY_M')
      AND dt BETWEEN '2025-03-30' AND '2025-07-26'
      AND product_type_prev IN ('FA26', 'FA25', 'BSR', 'PF26')     -- 【product_type 切片器·基线，上年同季】
),
inv_this AS (
    SELECT
        spu_model,
        SUM(inv_qty)                                         AS eoh_unit_this,
        SUM(msrp_inv_amt)                                          AS inv_amt_this
    FROM indep_rl_dw.s02_inventory_stock_sales_detail_d
    WHERE ax_class = 'Handbags'
      AND dt = '2026-07-25'
      AND product_type IN ('FA26', 'FA25', 'BSR', 'PF26')          -- 【product_type 切片器·当期】
    GROUP BY spu_model
),
inv_lp AS (
    SELECT
        spu_model,
        SUM(inv_qty)                                         AS eoh_unit_lp
    FROM indep_rl_dw.s02_inventory_stock_sales_detail_d
    WHERE ax_class = 'Handbags'
      AND dt = '2025-07-26'
      AND product_type_prev IN ('FA26', 'FA25', 'BSR', 'PF26')     -- 【product_type 切片器·基线，上年同季】
    GROUP BY spu_model
),
-- ST% 分子（v1.1 全渠道）：不带 shop_name 条件，与库存侧对齐
st_this AS (
    SELECT
        spu_model,
        SUM(ROUND(product_qty * sales_price, 6))                   AS st_sls_amt_this
    FROM indep_rl_dw.s02_trade_sku_data_d
    WHERE ax_class = 'Handbags'
      AND dt BETWEEN '2026-03-29' AND '2026-07-25'
      AND product_type IN ('FA26', 'FA25', 'BSR', 'PF26')          -- 【product_type 切片器·当期】
    GROUP BY spu_model
)
SELECT
    'spu_model'                                                     AS Row_Dimension,
    dv.spu_model                                                    AS SP_Model,
    t.sls_amt_this                                                  AS SLS_Amt_RMB,
    t.sls_amt_this
        / NULLIF(SUM(t.sls_amt_this) OVER (), 0)                    AS SLS_Amt_Pct,
    CASE
        WHEN l.sls_amt_lp IS NULL OR l.sls_amt_lp = 0 THEN NULL
        WHEN t.sls_amt_this IS NULL OR t.sls_amt_this = 0 THEN -1
        ELSE t.sls_amt_this / l.sls_amt_lp - 1
    END                                                             AS SLS_Amt_Pct_vs_LP,   -- 金额同比（沿用旧列名）
    t.sls_unit_this                                                 AS SLS_Unit,
    i.eoh_unit_this                                                 AS EOH_Unit,
    CASE
        WHEN il.eoh_unit_lp IS NULL OR il.eoh_unit_lp = 0 THEN NULL
        WHEN i.eoh_unit_this IS NULL OR i.eoh_unit_this = 0 THEN -1
        ELSE i.eoh_unit_this / il.eoh_unit_lp - 1
    END                                                             AS EOH_Unit_vs_LP,
    COALESCE(s.st_sls_amt_this, 0)
        / NULLIF(COALESCE(s.st_sls_amt_this, 0) + COALESCE(i.inv_amt_this, 0), 0)
                                                                    AS ST_Pct
FROM dim_values dv
CROSS JOIN trade_total_lp tl
LEFT JOIN trade_this t ON dv.spu_model <=> t.spu_model
LEFT JOIN trade_lp   l ON dv.spu_model <=> l.spu_model
LEFT JOIN inv_this   i ON dv.spu_model <=> i.spu_model
LEFT JOIN inv_lp     il ON dv.spu_model <=> il.spu_model
LEFT JOIN st_this    s ON dv.spu_model <=> s.spu_model
ORDER BY dv.spu_model IS NULL, dv.spu_model;


-- ======================================================================
-- SQL 3/4: spu_model + ax_sub_class 分组（对齐字段参数切片器多选
--          Model + Subclass 的矩阵行——两字段并列组合）
-- ======================================================================
WITH
dim_values AS (
    SELECT DISTINCT spu_model, ax_sub_class
    FROM indep_rl_dw.s02_trade_sku_data_d
    WHERE ax_class = 'Handbags'
),
trade_this AS (
    SELECT
        spu_model,
        ax_sub_class,
        SUM(ROUND(product_qty * sales_price, 6))                   AS sls_amt_this,
        SUM(product_qty)                                           AS sls_unit_this
    FROM indep_rl_dw.s02_trade_sku_data_d
    WHERE ax_class = 'Handbags'
      AND shop_name IN ('TM', 'JD', 'RLE_CN', 'DY_Family', 'DY_W', 'DY_M')
      AND dt BETWEEN '2026-03-29' AND '2026-07-25'
      AND product_type IN ('FA26', 'FA25', 'BSR', 'PF26')          -- 【product_type 切片器·当期】
    GROUP BY spu_model, ax_sub_class
),
trade_lp AS (
    SELECT
        spu_model,
        ax_sub_class,
        SUM(ROUND(product_qty * sales_price, 6))                   AS sls_amt_lp
    FROM indep_rl_dw.s02_trade_sku_data_d
    WHERE ax_class = 'Handbags'
      AND shop_name IN ('TM', 'JD', 'RLE_CN', 'DY_Family', 'DY_W', 'DY_M')
      AND dt BETWEEN '2025-03-30' AND '2025-07-26'
      AND product_type_prev IN ('FA26', 'FA25', 'BSR', 'PF26')     -- 【product_type 切片器·基线，上年同季】
    GROUP BY spu_model, ax_sub_class
),
-- LP 占比分母：prev 选中值全量（无行分组）
trade_total_lp AS (
    SELECT
        SUM(ROUND(product_qty * sales_price, 6))                   AS sls_amt_lp_total
    FROM indep_rl_dw.s02_trade_sku_data_d
    WHERE ax_class = 'Handbags'
      AND shop_name IN ('TM', 'JD', 'RLE_CN', 'DY_Family', 'DY_W', 'DY_M')
      AND dt BETWEEN '2025-03-30' AND '2025-07-26'
      AND product_type_prev IN ('FA26', 'FA25', 'BSR', 'PF26')     -- 【product_type 切片器·基线，上年同季】
),
inv_this AS (
    SELECT
        spu_model,
        ax_sub_class,
        SUM(inv_qty)                                         AS eoh_unit_this,
        SUM(msrp_inv_amt)                                          AS inv_amt_this
    FROM indep_rl_dw.s02_inventory_stock_sales_detail_d
    WHERE ax_class = 'Handbags'
      AND dt = '2026-07-25'
      AND product_type IN ('FA26', 'FA25', 'BSR', 'PF26')          -- 【product_type 切片器·当期】
    GROUP BY spu_model, ax_sub_class
),
inv_lp AS (
    SELECT
        spu_model,
        ax_sub_class,
        SUM(inv_qty)                                         AS eoh_unit_lp
    FROM indep_rl_dw.s02_inventory_stock_sales_detail_d
    WHERE ax_class = 'Handbags'
      AND dt = '2025-07-26'
      AND product_type_prev IN ('FA26', 'FA25', 'BSR', 'PF26')     -- 【product_type 切片器·基线，上年同季】
    GROUP BY spu_model, ax_sub_class
),
-- ST% 分子（v1.1 全渠道）：不带 shop_name 条件，与库存侧对齐
st_this AS (
    SELECT
        spu_model,
        ax_sub_class,
        SUM(ROUND(product_qty * sales_price, 6))                   AS st_sls_amt_this
    FROM indep_rl_dw.s02_trade_sku_data_d
    WHERE ax_class = 'Handbags'
      AND dt BETWEEN '2026-03-29' AND '2026-07-25'
      AND product_type IN ('FA26', 'FA25', 'BSR', 'PF26')          -- 【product_type 切片器·当期】
    GROUP BY spu_model, ax_sub_class
)
SELECT
    'spu_model+ax_sub_class'                                        AS Row_Dimension,
    dv.spu_model                                                    AS SP_Model,
    dv.ax_sub_class                                                 AS AX_Sub_Class,
    t.sls_amt_this                                                  AS SLS_Amt_RMB,
    t.sls_amt_this
        / NULLIF(SUM(t.sls_amt_this) OVER (), 0)                    AS SLS_Amt_Pct,
    CASE
        WHEN l.sls_amt_lp IS NULL OR l.sls_amt_lp = 0 THEN NULL
        WHEN t.sls_amt_this IS NULL OR t.sls_amt_this = 0 THEN -1
        ELSE t.sls_amt_this / l.sls_amt_lp - 1
    END                                                             AS SLS_Amt_Pct_vs_LP,   -- 金额同比（沿用旧列名）
    t.sls_unit_this                                                 AS SLS_Unit,
    i.eoh_unit_this                                                 AS EOH_Unit,
    CASE
        WHEN il.eoh_unit_lp IS NULL OR il.eoh_unit_lp = 0 THEN NULL
        WHEN i.eoh_unit_this IS NULL OR i.eoh_unit_this = 0 THEN -1
        ELSE i.eoh_unit_this / il.eoh_unit_lp - 1
    END                                                             AS EOH_Unit_vs_LP,
    COALESCE(s.st_sls_amt_this, 0)
        / NULLIF(COALESCE(s.st_sls_amt_this, 0) + COALESCE(i.inv_amt_this, 0), 0)
                                                                    AS ST_Pct
FROM dim_values dv
CROSS JOIN trade_total_lp tl
LEFT JOIN trade_this t
    ON dv.spu_model  <=> t.spu_model
   AND dv.ax_sub_class <=> t.ax_sub_class
LEFT JOIN trade_lp   l
    ON dv.spu_model  <=> l.spu_model
   AND dv.ax_sub_class <=> l.ax_sub_class
LEFT JOIN inv_this   i
    ON dv.spu_model  <=> i.spu_model
   AND dv.ax_sub_class <=> i.ax_sub_class
LEFT JOIN inv_lp     il
    ON dv.spu_model  <=> il.spu_model
   AND dv.ax_sub_class <=> il.ax_sub_class
LEFT JOIN st_this    s
    ON dv.spu_model  <=> s.spu_model
   AND dv.ax_sub_class <=> s.ax_sub_class
ORDER BY dv.spu_model IS NULL, dv.spu_model, dv.ax_sub_class IS NULL, dv.ax_sub_class;


-- ======================================================================
-- SQL 4/4: 五维明细分组（对齐字段参数切片器全选五个字段的矩阵行——
--          spu_model + ax_sub_class + product_type + ax_class + sku_size
--          组合，SKU 级明细行；ax_class 列经 Handbags 前置筛选恒为
--          'Handbags'，输出仅作对数定位）
--          LP 基线按 product_type_prev AS product_type 分组，行 FA26 取
--          去年 FA25 的销售 / 库存
-- ======================================================================
WITH
dim_values AS (
    SELECT DISTINCT spu_model, ax_sub_class, product_type, ax_class, sku_size
    FROM indep_rl_dw.s02_trade_sku_data_d
    WHERE ax_class = 'Handbags'
),
trade_this AS (
    SELECT
        spu_model,
        ax_sub_class,
        product_type,
        ax_class,
        sku_size,
        SUM(ROUND(product_qty * sales_price, 6))                   AS sls_amt_this,
        SUM(product_qty)                                           AS sls_unit_this
    FROM indep_rl_dw.s02_trade_sku_data_d
    WHERE ax_class = 'Handbags'
      AND shop_name IN ('TM', 'JD', 'RLE_CN', 'DY_Family', 'DY_W', 'DY_M')
      AND dt BETWEEN '2026-03-29' AND '2026-07-25'
      AND product_type IN ('FA26', 'FA25', 'BSR', 'PF26')          -- 【product_type 切片器·当期】
    GROUP BY spu_model, ax_sub_class, product_type, ax_class, sku_size
),
trade_lp AS (
    SELECT
        product_type_prev                                          AS product_type,
        spu_model,
        ax_sub_class,
        ax_class,
        sku_size,
        SUM(ROUND(product_qty * sales_price, 6))                   AS sls_amt_lp
    FROM indep_rl_dw.s02_trade_sku_data_d
    WHERE ax_class = 'Handbags'
      AND shop_name IN ('TM', 'JD', 'RLE_CN', 'DY_Family', 'DY_W', 'DY_M')
      AND dt BETWEEN '2025-03-30' AND '2025-07-26'
      AND product_type_prev IN ('FA26', 'FA25', 'BSR', 'PF26')     -- 【product_type 切片器·基线，上年同季】
    GROUP BY product_type_prev, spu_model, ax_sub_class, ax_class, sku_size
),
-- LP 占比分母：prev 选中值全量（无行分组）
trade_total_lp AS (
    SELECT
        SUM(ROUND(product_qty * sales_price, 6))                   AS sls_amt_lp_total
    FROM indep_rl_dw.s02_trade_sku_data_d
    WHERE ax_class = 'Handbags'
      AND shop_name IN ('TM', 'JD', 'RLE_CN', 'DY_Family', 'DY_W', 'DY_M')
      AND dt BETWEEN '2025-03-30' AND '2025-07-26'
      AND product_type_prev IN ('FA26', 'FA25', 'BSR', 'PF26')     -- 【product_type 切片器·基线，上年同季】
),
inv_this AS (
    SELECT
        spu_model,
        ax_sub_class,
        product_type,
        ax_class,
        sku_size,
        SUM(inv_qty)                                         AS eoh_unit_this,
        SUM(msrp_inv_amt)                                          AS inv_amt_this
    FROM indep_rl_dw.s02_inventory_stock_sales_detail_d
    WHERE ax_class = 'Handbags'
      AND dt = '2026-07-25'
      AND product_type IN ('FA26', 'FA25', 'BSR', 'PF26')          -- 【product_type 切片器·当期】
    GROUP BY spu_model, ax_sub_class, product_type, ax_class, sku_size
),
inv_lp AS (
    SELECT
        product_type_prev                                          AS product_type,
        spu_model,
        ax_sub_class,
        ax_class,
        sku_size,
        SUM(inv_qty)                                         AS eoh_unit_lp
    FROM indep_rl_dw.s02_inventory_stock_sales_detail_d
    WHERE ax_class = 'Handbags'
      AND dt = '2025-07-26'
      AND product_type_prev IN ('FA26', 'FA25', 'BSR', 'PF26')     -- 【product_type 切片器·基线，上年同季】
    GROUP BY product_type_prev, spu_model, ax_sub_class, ax_class, sku_size
),
-- ST% 分子（v1.1 全渠道）：不带 shop_name 条件，与库存侧对齐
st_this AS (
    SELECT
        spu_model,
        ax_sub_class,
        product_type,
        ax_class,
        sku_size,
        SUM(ROUND(product_qty * sales_price, 6))                   AS st_sls_amt_this
    FROM indep_rl_dw.s02_trade_sku_data_d
    WHERE ax_class = 'Handbags'
      AND dt BETWEEN '2026-03-29' AND '2026-07-25'
      AND product_type IN ('FA26', 'FA25', 'BSR', 'PF26')          -- 【product_type 切片器·当期】
    GROUP BY spu_model, ax_sub_class, product_type, ax_class, sku_size
)
SELECT
    'detail_5dim'                                                   AS Row_Dimension,
    dv.spu_model                                                    AS SP_Model,
    dv.ax_sub_class                                                 AS AX_Sub_Class,
    dv.product_type                                                 AS Season,
    dv.ax_class                                                     AS Category,
    dv.sku_size                                                     AS SKU_Size,
    t.sls_amt_this                                                  AS SLS_Amt_RMB,
    t.sls_amt_this
        / NULLIF(SUM(t.sls_amt_this) OVER (), 0)                    AS SLS_Amt_Pct,
    CASE
        WHEN l.sls_amt_lp IS NULL OR l.sls_amt_lp = 0 THEN NULL
        WHEN t.sls_amt_this IS NULL OR t.sls_amt_this = 0 THEN -1
        ELSE t.sls_amt_this / l.sls_amt_lp - 1
    END                                                             AS SLS_Amt_Pct_vs_LP,   -- 金额同比（沿用旧列名）
    t.sls_unit_this                                                 AS SLS_Unit,
    i.eoh_unit_this                                                 AS EOH_Unit,
    CASE
        WHEN il.eoh_unit_lp IS NULL OR il.eoh_unit_lp = 0 THEN NULL
        WHEN i.eoh_unit_this IS NULL OR i.eoh_unit_this = 0 THEN -1
        ELSE i.eoh_unit_this / il.eoh_unit_lp - 1
    END                                                             AS EOH_Unit_vs_LP,
    COALESCE(s.st_sls_amt_this, 0)
        / NULLIF(COALESCE(s.st_sls_amt_this, 0) + COALESCE(i.inv_amt_this, 0), 0)
                                                                    AS ST_Pct
FROM dim_values dv
CROSS JOIN trade_total_lp tl
LEFT JOIN trade_this t
    ON dv.spu_model    <=> t.spu_model
   AND dv.ax_sub_class <=> t.ax_sub_class
   AND dv.product_type <=> t.product_type
   AND dv.ax_class     <=> t.ax_class
   AND dv.sku_size     <=> t.sku_size
LEFT JOIN trade_lp   l
    ON dv.spu_model    <=> l.spu_model
   AND dv.ax_sub_class <=> l.ax_sub_class
   AND dv.product_type <=> l.product_type
   AND dv.ax_class     <=> l.ax_class
   AND dv.sku_size     <=> l.sku_size
LEFT JOIN inv_this   i
    ON dv.spu_model    <=> i.spu_model
   AND dv.ax_sub_class <=> i.ax_sub_class
   AND dv.product_type <=> i.product_type
   AND dv.ax_class     <=> i.ax_class
   AND dv.sku_size     <=> i.sku_size
LEFT JOIN inv_lp     il
    ON dv.spu_model    <=> il.spu_model
   AND dv.ax_sub_class <=> il.ax_sub_class
   AND dv.product_type <=> il.product_type
   AND dv.ax_class     <=> il.ax_class
   AND dv.sku_size     <=> il.sku_size
LEFT JOIN st_this    s
    ON dv.spu_model    <=> s.spu_model
   AND dv.ax_sub_class <=> s.ax_sub_class
   AND dv.product_type <=> s.product_type
   AND dv.ax_class     <=> s.ax_class
   AND dv.sku_size     <=> s.sku_size
ORDER BY dv.spu_model IS NULL, dv.spu_model,
         dv.ax_sub_class IS NULL, dv.ax_sub_class,
         dv.product_type IS NULL, dv.product_type,
         dv.sku_size IS NULL, dv.sku_size;
