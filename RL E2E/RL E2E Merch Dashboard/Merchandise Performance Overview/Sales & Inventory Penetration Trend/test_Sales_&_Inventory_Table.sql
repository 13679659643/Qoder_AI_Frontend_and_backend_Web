-- ======================================================================
-- 测试 SQL: Sales & Inventory Penetration Trend 表格（Sales 表 12 列 + Inventory 表 11 列）
-- 所属模块: RL E2E Merch Dashboard - Merchandise Performance Overview - Sales & Inventory Penetration Trend
-- 关联方案: Sales_&_Inventory_Table.md
-- 语法: ClickHouse（与方案文档 §8 验证方法一致）
-- 用途: 按页面实际选择替换参数后，与 Power BI 两张表格逐列对齐（单条语句，输出 21 列 + 行过滤标记）
--
-- ★参数区★（字面量直嵌；改参数时全文替换对应日期 / 维度值）
-- 行维度:              brand（示例；六选一时替换下方各 CTE 的 brand 字段）
-- 切片器 B 粒度:        Month（Week / Month / Year）
-- 切片器 A:            '2027-04'
-- 所选行 TY 区间:       ['2027-04-01', '2027-04-30']（Slicer_Time_Frame_Sales_Trend 行 TimeFrame_Min / Max）
-- 全局 TY 区间:         ['2027-03-28', '2027-04-04']（Slicer_Time_Frame_Min_This / Max_This）
-- 所选行 LY 区间:       ['2026-04-01', '2026-04-30']（行 TimeFrame_Min_LY / Max_LY）
-- 全局 LY 区间:         ['2026-03-29', '2026-04-04']（Min_This[TimeFrame_Min_LY] / Max_This[TimeFrame_Max_LY]）
-- product_type 切片器:  ('FA26', 'FA25', 'BSR', 'PF26')；LY 段改用 product_type_prev IN 同一组（上年同季）
-- 渠道切片器:           全选（不附加条件）；如需单选，在 __sales_ty / __sales_ly 追加
--                       platform / shop_name 条件，__sales_ty_allch / __sales_ly_allch（ST%）不加
-- 其余商品维度切片器:    按页面选择追加到各 CTE 的 WHERE
--
-- 口径说明:
--   1. TY 区间 = 所选行区间 ∩ 全局区间；LY 区间 = 所选行 LY 区间 ∩ 全局 LY 区间
--   2. 期末（TY）= least(日历 timeframe_max, 全局 Max_This)，且 data_date >= 全局 Min_This；
--      期末（LY）= least(日历 ly_timeframe_max, 全局 Max_LY)，且 data_date >= 全局 Min_LY
--   3. 占比分母 = SUM(...) OVER ()，对应 DAX 的 ALLSELECTED 六个商品维度表整表移除；
--      换行维度时窗口不变
--   4. LY 段商品维度 = product_type_prev IN 切片器选中值（上年同季）
--   5. ST%（TY）：销售侧全渠道 + 库存侧取当前交集最后一天；
--      ST%（LY）：销售侧换 LY 交集区间，库存侧仍取当前交集最后一天（口径不对称，原始口径定义）
--   6. ST% 库存侧为空时输出 NULL（对应 DAX 的空值保护）
--   7. YOY = TY / LY - 1；LY 为 NULL 或 0 → NULL
--   8. 金额为原始 CNY；Power BI 模型值 = 原始值 ÷ Currency_ExchangeRate（RMB = 1 时直接对比）
--   9. 空值显示：页面绑定数值列的 17 个 Value 空值返回 0（列格式三段式显示 0 / 0%），
--      金额 4 列 Display 空值显示 币种符号 & 0；SQL 仍输出 NULL，
--      对比时按「NULL ↔ 页面 0 / 0% / ¥0」核对
--  10. 行过滤（S&I Row IsVisible）: SLS Amt TY <> 0 OR EOH Unit TY > 0
--      OR SLS Amt LY <> 0 OR EOH Unit LY > 0（NULL 按 0 处理）
-- ======================================================================

WITH
-- ── 销售侧 TY（交集区间；渠道条件按页面选择追加，ST% 段不加）──
__sales_ty AS (
    SELECT
        brand,
        SUM(net_sales_amt)      AS sls_amt_ty,
        SUM(net_sales_qty)      AS sls_unit_ty,
        SUM(msrp_net_sales_amt) AS msrp_amt_ty
    FROM indep_rl_ads.a02_e2e_product_performance_sales_summary_d
    WHERE data_date >= '2027-04-01' AND data_date <= '2027-04-30'      -- 所选行 TY 区间
      AND data_date >= '2027-03-28' AND data_date <= '2027-04-04'      -- 全局 TY 区间（交集框定）
      AND product_type IN ('FA26', 'FA25', 'BSR', 'PF26')              -- product_type 切片器（当期）
    GROUP BY brand
),

-- ── 销售侧 LY（LY 交集区间；商品维度按上年同季）──
__sales_ly AS (
    SELECT
        brand,
        SUM(net_sales_amt)      AS sls_amt_ly,
        SUM(net_sales_qty)      AS sls_unit_ly,
        SUM(msrp_net_sales_amt) AS msrp_amt_ly
    FROM indep_rl_ads.a02_e2e_product_performance_sales_summary_d
    WHERE data_date >= '2026-04-01' AND data_date <= '2026-04-30'      -- 所选行 LY 区间
      AND data_date >= '2026-03-29' AND data_date <= '2026-04-04'      -- 全局 LY 区间（交集框定）
      AND product_type_prev IN ('FA26', 'FA25', 'BSR', 'PF26')         -- product_type 切片器（上年同季）
    GROUP BY brand
),

-- ── ST% 销售侧 TY（全渠道：不加渠道条件）──
__sales_ty_allch AS (
    SELECT brand, SUM(net_sales_amt) AS sls_amt_ty_allch
    FROM indep_rl_ads.a02_e2e_product_performance_sales_summary_d
    WHERE data_date >= '2027-04-01' AND data_date <= '2027-04-30'
      AND data_date >= '2027-03-28' AND data_date <= '2027-04-04'
      AND product_type IN ('FA26', 'FA25', 'BSR', 'PF26')
    GROUP BY brand
),

-- ── ST% 销售侧 LY（全渠道；LY 交集区间）──
__sales_ly_allch AS (
    SELECT brand, SUM(net_sales_amt) AS sls_amt_ly_allch
    FROM indep_rl_ads.a02_e2e_product_performance_sales_summary_d
    WHERE data_date >= '2026-04-01' AND data_date <= '2026-04-30'
      AND data_date >= '2026-03-29' AND data_date <= '2026-04-04'
      AND product_type_prev IN ('FA26', 'FA25', 'BSR', 'PF26')
    GROUP BY brand
),

-- ── 库存侧 TY（当前交集最后一天单日快照）──
__inv_ty AS (
    SELECT
        inv.brand,
        SUM(inv.msrp_inv_amt)       AS eoh_amt_ty,
        SUM(inv.inv_qty)            AS eoh_unit_ty,
        SUM(inv.in_trans_inv_qty)   AS intransit_unit_ty
    FROM indep_rl_ads.a02_e2e_product_performance_inv_summary_d inv
    INNER JOIN indep_rl_dim.dim_t00_bi_fiscal_calendar c
        ON inv.data_date = least(c.timeframe_max, toDate('2027-04-04'))   -- 期末 = 交集最后一天
    WHERE c.timeframe_id = 'Month' AND c.timeframe_value = '2027-04'
      AND inv.data_date >= '2027-03-28'                                  -- 期末不早于全局起点
      AND inv.product_type IN ('FA26', 'FA25', 'BSR', 'PF26')
    GROUP BY inv.brand
),

-- ── 库存侧 LY（LY 交集最后一天单日快照；商品维度按上年同季）──
__inv_ly AS (
    SELECT
        inv.brand,
        SUM(inv.msrp_inv_amt)       AS eoh_amt_ly,
        SUM(inv.inv_qty)            AS eoh_unit_ly,
        SUM(inv.in_trans_inv_qty)   AS intransit_unit_ly
    FROM indep_rl_ads.a02_e2e_product_performance_inv_summary_d inv
    INNER JOIN indep_rl_dim.dim_t00_bi_fiscal_calendar c
        ON inv.data_date = least(c.ly_timeframe_max, toDate('2026-04-04'))   -- LY 期末 = LY 交集最后一天
    WHERE c.timeframe_id = 'Month' AND c.timeframe_value = '2027-04'
      AND inv.data_date >= '2026-03-29'                                      -- LY 期末不早于全局 LY 起点
      AND inv.product_type_prev IN ('FA26', 'FA25', 'BSR', 'PF26')
    GROUP BY inv.brand
),

-- ── 行维度值域（各 CTE 的 brand 并集）──
__labels AS (
    SELECT DISTINCT brand FROM (
        SELECT brand FROM __sales_ty
        UNION ALL SELECT brand FROM __sales_ly
        UNION ALL SELECT brand FROM __sales_ty_allch
        UNION ALL SELECT brand FROM __sales_ly_allch
        UNION ALL SELECT brand FROM __inv_ty
        UNION ALL SELECT brand FROM __inv_ly
    )
)

SELECT
    t.*,
    -- ═══ Sales 表整行非空过滤（对应 S&I Sales Row IsVisible = 1）═══
    CASE WHEN COALESCE(t.SLS_Amt_Pct_TY, 0) <> 0 OR COALESCE(t.SLS_Unit_TY, 0) <> 0
           OR COALESCE(t.SLS_Amt_TY_RMB, 0) <> 0 OR COALESCE(t.ST_Pct_TY, 0) <> 0
           OR COALESCE(t.SLS_Amt_Pct_LY, 0) <> 0 OR COALESCE(t.SLS_Unit_LY, 0) <> 0
           OR COALESCE(t.SLS_Amt_LY_RMB, 0) <> 0 OR COALESCE(t.ST_Pct_LY, 0) <> 0
           OR COALESCE(t.MD_TY, 0) <> 0 OR COALESCE(t.MD_LY, 0) <> 0
           OR COALESCE(t.SLS_Amt_YOY, 0) <> 0 OR COALESCE(t.SLS_Unit_YOY, 0) <> 0
         THEN 1 ELSE 0 END                                                    AS Sales_Row_IsVisible,
    -- ═══ Inventory 表整行非空过滤（对应 S&I Inventory Row IsVisible = 1）═══
    CASE WHEN COALESCE(t.EOH_Amt_Pct, 0) <> 0 OR COALESCE(t.EOH_Unit_TY, 0) <> 0
           OR COALESCE(t.EOH_Amt_TY_RMB, 0) <> 0 OR COALESCE(t.InTransit_Unit_TY, 0) <> 0
           OR COALESCE(t.ST_Pct_TY, 0) <> 0 OR COALESCE(t.EOH_Unit_LY, 0) <> 0
           OR COALESCE(t.EOH_Amt_LY_RMB, 0) <> 0 OR COALESCE(t.InTransit_Unit_LY, 0) <> 0
           OR COALESCE(t.ST_Pct_LY, 0) <> 0 OR COALESCE(t.EOH_Amt_YOY, 0) <> 0
           OR COALESCE(t.EOH_Unit_YOY, 0) <> 0
         THEN 1 ELSE 0 END                                                    AS Inventory_Row_IsVisible
FROM (
SELECT
    l.brand                                                                   AS Row_Dim,

    -- ═══ Sales 表（12 列；金额列页面绑定 Display，其余绑定数值 Value）═══
    st.sls_amt_ty / NULLIF(SUM(st.sls_amt_ty) OVER (), 0)                     AS SLS_Amt_Pct_TY,
    st.sls_unit_ty                                                            AS SLS_Unit_TY,
    st.sls_amt_ty                                                             AS SLS_Amt_TY_RMB,
    CASE WHEN it.eoh_amt_ty IS NULL THEN NULL
         ELSE sta.sls_amt_ty_allch / NULLIF(sta.sls_amt_ty_allch + it.eoh_amt_ty, 0)
    END                                                                       AS ST_Pct_TY,
    sl.sls_amt_ly / NULLIF(SUM(sl.sls_amt_ly) OVER (), 0)                     AS SLS_Amt_Pct_LY,
    sl.sls_unit_ly                                                            AS SLS_Unit_LY,
    sl.sls_amt_ly                                                             AS SLS_Amt_LY_RMB,
    CASE WHEN it.eoh_amt_ty IS NULL THEN NULL
         ELSE sla.sls_amt_ly_allch / NULLIF(sla.sls_amt_ly_allch + it.eoh_amt_ty, 0)
    END                                                                       AS ST_Pct_LY,
    1 - st.sls_amt_ty / NULLIF(st.msrp_amt_ty, 0)                             AS MD_TY,
    1 - sl.sls_amt_ly / NULLIF(sl.msrp_amt_ly, 0)                             AS MD_LY,
    CASE WHEN sl.sls_amt_ly IS NULL OR sl.sls_amt_ly = 0 THEN NULL
         ELSE st.sls_amt_ty / sl.sls_amt_ly - 1 END                           AS SLS_Amt_YOY,
    CASE WHEN sl.sls_unit_ly IS NULL OR sl.sls_unit_ly = 0 THEN NULL
         ELSE st.sls_unit_ty / sl.sls_unit_ly - 1 END                         AS SLS_Unit_YOY,

    -- ═══ Inventory 表（11 列；金额列页面绑定 Display，其余绑定数值 Value）═══
    it.eoh_amt_ty / NULLIF(SUM(it.eoh_amt_ty) OVER (), 0)                     AS EOH_Amt_Pct,
    it.eoh_unit_ty                                                            AS EOH_Unit_TY,
    it.eoh_amt_ty                                                             AS EOH_Amt_TY_RMB,
    it.intransit_unit_ty                                                      AS InTransit_Unit_TY,
    il.eoh_unit_ly                                                            AS EOH_Unit_LY,
    il.eoh_amt_ly                                                             AS EOH_Amt_LY_RMB,
    il.intransit_unit_ly                                                      AS InTransit_Unit_LY,
    CASE WHEN il.eoh_amt_ly IS NULL OR il.eoh_amt_ly = 0 THEN NULL
         ELSE it.eoh_amt_ty / il.eoh_amt_ly - 1 END                           AS EOH_Amt_YOY,
    CASE WHEN il.eoh_unit_ly IS NULL OR il.eoh_unit_ly = 0 THEN NULL
         ELSE it.eoh_unit_ty / il.eoh_unit_ly - 1 END                         AS EOH_Unit_YOY,

    -- ═══ 行过滤标记（对应 S&I Row IsVisible = 1）═══
    CASE WHEN COALESCE(st.sls_amt_ty, 0) <> 0
           OR COALESCE(it.eoh_unit_ty, 0) > 0
           OR COALESCE(sl.sls_amt_ly, 0) <> 0
           OR COALESCE(il.eoh_unit_ly, 0) > 0
         THEN 1 ELSE 0 END                                                    AS Row_IsVisible

FROM __labels l
LEFT JOIN __sales_ty        st  ON st.brand  = l.brand
LEFT JOIN __sales_ly        sl  ON sl.brand  = l.brand
LEFT JOIN __sales_ty_allch  sta ON sta.brand = l.brand
LEFT JOIN __sales_ly_allch  sla ON sla.brand = l.brand
LEFT JOIN __inv_ty          it  ON it.brand  = l.brand
LEFT JOIN __inv_ly          il  ON il.brand  = l.brand

-- 只看页面保留的行时打开下面这行（Row_IsVisible = 1）
-- WHERE COALESCE(st.sls_amt_ty, 0) <> 0 OR COALESCE(it.eoh_unit_ty, 0) > 0
--    OR COALESCE(sl.sls_amt_ly, 0) <> 0 OR COALESCE(il.eoh_unit_ly, 0) > 0

) t
ORDER BY t.Row_Dim;
