-- ======================================================================
-- 测试 SQL: Label & Division Table（两段：Division 分组 / Label 分组）
-- 所属模块: RL E2E Merch Dashboard - Dimension Cross Analysis - Product Type
--           Sales & Inventory Structure【AX_Class × Division/Label】
-- 关联方案: Label_&_Division_table.md
-- 语法: MySQL 8.0+（CTE / 窗口函数）
-- 结构: SQL 1/2 Division 分组 + SQL 2/2 Label 分组，两段独立执行
--
-- ★参数区★（当前为字面量直嵌，修改参数时对两段全文替换对应日期 / 维度值）
-- Platform:              'ALL'（全选，等价不筛选，SQL 中不附加条件）
-- Store Name:            'ALL'（全选，等价不筛选，SQL 中不附加条件）
-- This Period:     dt ∈ ['2026-03-29', '2026-07-25']（区间汇总）
-- Last Period:     dt ∈ ['2025-03-30', '2025-09-27']（区间汇总）
-- This Year:       dt ∈ ['2026-03-29', '2026-07-25']（区间汇总，与 This Period
--                  同读 Min_This / Max_This 切片器，本参数下二者相同——
--                  vs LY 的 this 侧金额即 SLS_Amt_TY 列（与 vs LP 的
--                  this 侧同源，不重复聚合）
-- Last Year:       dt ∈ ['2025-03-30', '2025-07-26']（区间汇总，_LY 字段财年
--                  同期映射，与 Last Period 切片器无关）
-- Inventory This 快照日: dt = '2026-07-25'（This Period 区间最后一天，单日快照）
-- Inventory LP 快照日:   dt = '2025-09-27'（Last Period 区间最后一天，单日快照）
-- Inventory LY 快照日:   dt = '2025-07-26'（Last Year 区间最后一天，单日快照）
-- product_type 切片器:   当期聚合 product_type IN ('FA26', 'FA25', 'BSR', 'PF26')；
--                        LP / LY 基线聚合（含快照日）改为同一组值的上年同季：
--                        product_type_prev IN ('FA26', 'FA25', 'BSR', 'PF26')。
--                        两组条件分别位于不同 CTE，不可合并到同一段
-- 其余商品维度切片器:    全选（等价不筛选，不附加条件；如需单项筛选，在
--                        trade / inv 两侧 WHERE 按已建关系字段同步附加）
-- sales 表加载过滤:      platform IN ('JD', 'TM', 'RLE', 'DY')（对齐 Power Query
--                        数据源过滤，与切片器无关；inv 表无 platform 字段不涉及）
--
-- 口径还原说明:
--   1. 两张 a02 表日期字段为 data_date（非 dt），ISO 字符串比较与日期比较等价
--   2. 占比分母 = 组内全量合计（窗口 SUM() OVER (PARTITION BY 分组键)，对应
--      DAX ALLSELECTED(Slicer_AX_Class)——整表移除 AX_Class 行筛选（含按列排序
--      隐式带入的排序列筛选；auto-existence：同表共存时只移除值列则排序列筛选
--      存活，排序键与业务值 1:1 → 占比恒 100%，必须整表移除），保留 Division /
--      Label 视觉对象筛选器（分组条件）与外部切片器筛选；
--      组内各 AX_Class 的 SLS Amt% / EOH Amt% 之和 = 100%
--   3. LP / LY 基线商品维度 = 上年同季（对齐方案 v1.3）：基线聚合在独立 CTE
--      完成（trade_agg_lp / trade_agg_ly / inv_agg_lp / inv_agg_ly），分组列
--      不含 product_type（product_type_prev 仅作 WHERE 条件），当期 CTE 用
--      product_type IN (...)，基线 CTE 用 product_type_prev IN (...)——对应
--      DAX 基线 CALCULATE 内 REMOVEFILTERS('Slicer_Product_Type') +
--      product_type_prev IN 切片器选中值；本模块行维度为 AX_Class
--      （product_type 不上行），分子与组内分母共用同一组 prev 条件
--   4. 基线行集与当期行集独立聚合后 UNION ALL 再聚合还原 FULL OUTER：基线侧
--      独有的 AX_Class 行当期列全 NULL（对齐 DAX 分子 BLANK → vs 列显示 "-"）
--   5. 对数方式：PBI 页面每个表格的视觉对象筛选器固定一个分组值
--      （Division 表单选 CW/HM/MN/WM 之一；Label 表单选一个 Label 值）——
--      SQL 结果按分组列筛选该值后，与对应 PBI 表的 AX_Class 行逐行对比
--   6. Label 在事实表中对应 brand 字段（Slicer_Label 值域 = sales 表 brand
--      distinct，别名 label）
--   7. 期末时点只取快照日单日（不可区间求和）；快照当日缺数时 PBI 度量值
--      回退到对应范围内最近一个快照日，SQL 对比时如发现快照日无数据需
--      相应调整日期
--   8. 空值行为对齐 DAX：占比分子 NULL 时占比输出 NULL（对应 DAX DIVIDE
--      分子 BLANK → BLANK，显示 "-"）；vs 列：基线金额 NULL 或 0 → NULL，
--      本期金额 NULL 或 0 且基线非 0 → -1（-100%），否则 本期/基线 - 1；
--      窗口 SUM 忽略 NULL 行（对应 DAX SUM 聚合忽略 BLANK）
--   9. vs LP / vs LY 为**金额同比比率**（本期金额 / 基线金额 - 1，
--      SQL 输出原始小数，×100 即百分比；PBI Display 层用 #,##0% 显示，
--      不再 ×10000 转 bp）
--  10. inv 表无渠道字段：EOH 系列分子分母均不受 Platform / Store 筛选影响；
--      SLS 系列受渠道筛选影响（本参数全选 = 不筛选）
--  11. 参照列：SLS_Amt_TY / LP / LY、EOH_Amt_TY / LP / LY（两期原始金额，
--      仅供核对金额同比分子分母，不参与占比）；六个主列顺序与 PBI 视觉对象
--      列序一致（SLS Amt% → vs LP → vs LY → EOH Amt% → vs LP → vs LY）
-- ======================================================================


-- ======================================================================
-- SQL 1/2: Division 分组（每个 Division 对应的所有 AX_Class 指标情况，
--          对数时按视觉对象筛选器固定的 division 值筛选本段结果）
-- ======================================================================
WITH
-- ── trade 侧当期 (division, ax_class) 粒度聚合（This 区间；product_type 切片器·当期）──
trade_agg AS (
    SELECT
        division,
        ax_class,
        SUM(CASE WHEN data_date BETWEEN '2026-03-29' AND '2026-07-25'
                 THEN net_sales_amt END)                        AS sls_amt_this
    FROM indep_rl_ads.a02_e2e_product_performance_sales_summary_d
    WHERE platform IN ('JD', 'TM', 'RLE', 'DY')                 -- 对齐 PBI 数据源加载过滤（与切片器无关）
      AND data_date BETWEEN '2026-03-29' AND '2026-07-25'       -- This Period（= This Year）
      AND product_type IN ('FA26', 'FA25', 'BSR', 'PF26')       -- 【product_type 切片器·当期】
    GROUP BY division, ax_class
),

-- ── trade 侧 LP 基线（上年同季）：独立 CTE，product_type_prev 条件 ──
-- 对应 DAX：REMOVEFILTERS('Slicer_Product_Type') + product_type_prev IN 选中值
trade_agg_lp AS (
    SELECT
        division,
        ax_class,
        SUM(net_sales_amt)                                      AS sls_amt_lp
    FROM indep_rl_ads.a02_e2e_product_performance_sales_summary_d
    WHERE platform IN ('JD', 'TM', 'RLE', 'DY')                 -- 对齐 PBI 数据源加载过滤（与切片器无关）
      AND data_date BETWEEN '2025-03-30' AND '2025-09-27'       -- Last Period（vs LP 基线）
      AND product_type_prev IN ('FA26', 'FA25', 'BSR', 'PF26')  -- 【product_type 切片器·基线，上年同季】
    GROUP BY division, ax_class
),

-- ── trade 侧 LY 基线（财年同期）：独立 CTE，product_type_prev 条件 ──
trade_agg_ly AS (
    SELECT
        division,
        ax_class,
        SUM(net_sales_amt)                                      AS sls_amt_ly
    FROM indep_rl_ads.a02_e2e_product_performance_sales_summary_d
    WHERE platform IN ('JD', 'TM', 'RLE', 'DY')                 -- 对齐 PBI 数据源加载过滤（与切片器无关）
      AND data_date BETWEEN '2025-03-30' AND '2025-07-26'       -- Last Year（vs LY 基线）
      AND product_type_prev IN ('FA26', 'FA25', 'BSR', 'PF26')  -- 【product_type 切片器·基线，上年同季】
    GROUP BY division, ax_class
),

-- ── inv 侧当期 (division, ax_class) 粒度 This 快照日聚合 ──
inv_agg AS (
    SELECT
        division,
        ax_class,
        SUM(msrp_inv_amt)                                       AS eoh_amt_this
    FROM indep_rl_ads.a02_e2e_product_performance_inv_summary_d
    WHERE data_date = '2026-07-25'                              -- This 期末快照日（单日，不可区间求和）
      AND product_type IN ('FA26', 'FA25', 'BSR', 'PF26')       -- 【product_type 切片器·当期】
    GROUP BY division, ax_class
),

-- ── inv 侧 LP 基线（上年同季）：LP 快照日 + product_type_prev 条件 ──
inv_agg_lp AS (
    SELECT
        division,
        ax_class,
        SUM(msrp_inv_amt)                                       AS eoh_amt_lp
    FROM indep_rl_ads.a02_e2e_product_performance_inv_summary_d
    WHERE data_date = '2025-09-27'                              -- LP 期末快照日（单日）
      AND product_type_prev IN ('FA26', 'FA25', 'BSR', 'PF26')  -- 【product_type 切片器·基线，上年同季】
    GROUP BY division, ax_class
),

-- ── inv 侧 LY 基线（财年同期）：LY 快照日 + product_type_prev 条件 ──
inv_agg_ly AS (
    SELECT
        division,
        ax_class,
        SUM(msrp_inv_amt)                                       AS eoh_amt_ly
    FROM indep_rl_ads.a02_e2e_product_performance_inv_summary_d
    WHERE data_date = '2025-07-26'                              -- LY 期末快照日（单日）
      AND product_type_prev IN ('FA26', 'FA25', 'BSR', 'PF26')  -- 【product_type 切片器·基线，上年同季】
    GROUP BY division, ax_class
),

-- ── 行组合 = 当期 ∪ LP 基线 ∪ LY 基线（UNION ALL 再聚合还原 FULL OUTER；
--    单侧 NULL 保留）──
group_agg AS (
    SELECT
        division,
        ax_class,
        SUM(sls_amt_this)  AS sls_amt_this,
        SUM(sls_amt_lp)    AS sls_amt_lp,
        SUM(sls_amt_ly)    AS sls_amt_ly,
        SUM(eoh_amt_this)  AS eoh_amt_this,
        SUM(eoh_amt_lp)    AS eoh_amt_lp,
        SUM(eoh_amt_ly)    AS eoh_amt_ly
    FROM (
        SELECT division, ax_class, sls_amt_this,
               NULL AS sls_amt_lp, NULL AS sls_amt_ly,
               NULL AS eoh_amt_this, NULL AS eoh_amt_lp, NULL AS eoh_amt_ly
        FROM trade_agg
        UNION ALL
        SELECT division, ax_class, NULL, sls_amt_lp, NULL, NULL, NULL, NULL
        FROM trade_agg_lp
        UNION ALL
        SELECT division, ax_class, NULL, NULL, sls_amt_ly, NULL, NULL, NULL
        FROM trade_agg_ly
        UNION ALL
        SELECT division, ax_class, NULL, NULL, NULL, eoh_amt_this, NULL, NULL
        FROM inv_agg
        UNION ALL
        SELECT division, ax_class, NULL, NULL, NULL, NULL, eoh_amt_lp, NULL
        FROM inv_agg_lp
        UNION ALL
        SELECT division, ax_class, NULL, NULL, NULL, NULL, NULL, eoh_amt_ly
        FROM inv_agg_ly
    ) u
    GROUP BY division, ax_class
),

-- ── 组内占比（窗口分母 PARTITION BY division，对应 ALLSELECTED(AX_Class)）──
pct AS (
    SELECT
        division,
        ax_class,
        sls_amt_this,
        sls_amt_lp,
        sls_amt_ly,
        eoh_amt_this,
        eoh_amt_lp,
        eoh_amt_ly,
        sls_amt_this / NULLIF(SUM(sls_amt_this) OVER (PARTITION BY division), 0)  AS sls_pct_this,
        sls_amt_lp   / NULLIF(SUM(sls_amt_lp)   OVER (PARTITION BY division), 0)  AS sls_pct_lp,
        sls_amt_ly   / NULLIF(SUM(sls_amt_ly)   OVER (PARTITION BY division), 0)  AS sls_pct_ly,
        eoh_amt_this / NULLIF(SUM(eoh_amt_this) OVER (PARTITION BY division), 0)  AS eoh_pct_this,
        eoh_amt_lp   / NULLIF(SUM(eoh_amt_lp)   OVER (PARTITION BY division), 0)  AS eoh_pct_lp,
        eoh_amt_ly   / NULLIF(SUM(eoh_amt_ly)   OVER (PARTITION BY division), 0)  AS eoh_pct_ly
    FROM group_agg
)

SELECT
    division                                                      AS Division,           -- 分组键（对数时筛选视觉对象筛选器固定的值）
    ax_class                                                      AS AX_Class,
    sls_pct_this                                                  AS SLS_Amt_Pct,        -- SLS Amt%（0.2634 → PBI 显示 26%）
    CASE WHEN sls_amt_lp IS NULL OR sls_amt_lp = 0 THEN NULL
         WHEN sls_amt_this IS NULL OR sls_amt_this = 0 THEN -1
         ELSE sls_amt_this / sls_amt_lp - 1 END                   AS SLS_Amt_Pct_vs_LP,  -- 金额同比（0.12 → PBI 显示 12%；基线为上年同季口径）
    CASE WHEN sls_amt_ly IS NULL OR sls_amt_ly = 0 THEN NULL
         WHEN sls_amt_this IS NULL OR sls_amt_this = 0 THEN -1
         ELSE sls_amt_this / sls_amt_ly - 1 END                   AS SLS_Amt_Pct_vs_LY,  -- 金额同比（基线为上年同季口径）
    eoh_pct_this                                                  AS EOH_Amt_Pct,        -- EOH Amt%（This 快照日时点）
    CASE WHEN eoh_amt_lp IS NULL OR eoh_amt_lp = 0 THEN NULL
         WHEN eoh_amt_this IS NULL OR eoh_amt_this = 0 THEN -1
         ELSE eoh_amt_this / eoh_amt_lp - 1 END                   AS EOH_Amt_Pct_vs_LP,  -- 金额同比（LP 快照日 '2025-09-27'；基线为上年同季口径）
    CASE WHEN eoh_amt_ly IS NULL OR eoh_amt_ly = 0 THEN NULL
         WHEN eoh_amt_this IS NULL OR eoh_amt_this = 0 THEN -1
         ELSE eoh_amt_this / eoh_amt_ly - 1 END                   AS EOH_Amt_Pct_vs_LY,  -- 金额同比（LY 快照日 '2025-07-26'；基线为上年同季口径）
    sls_amt_this                                                  AS SLS_Amt_TY,         -- 参照：两期原始金额（核对用）
    sls_amt_lp                                                    AS SLS_Amt_LP,
    sls_amt_ly                                                    AS SLS_Amt_LY,
    eoh_amt_this                                                  AS EOH_Amt_TY,
    eoh_amt_lp                                                    AS EOH_Amt_LP,
    eoh_amt_ly                                                    AS EOH_Amt_LY
FROM pct
ORDER BY
    Division ASC,
    AX_Class ASC;


-- ======================================================================
-- SQL 2/2: Label 分组（每个 Label 对应的所有 AX_Class 指标情况，
--          Label 在表中对应 brand 字段；对数时按视觉对象筛选器固定的
--          label 值筛选本段结果）
-- ======================================================================
WITH
-- ── trade 侧当期 (brand, ax_class) 粒度聚合（This 区间；product_type 切片器·当期）──
trade_agg AS (
    SELECT
        brand,
        ax_class,
        SUM(CASE WHEN data_date BETWEEN '2026-03-29' AND '2026-07-25'
                 THEN net_sales_amt END)                        AS sls_amt_this
    FROM indep_rl_ads.a02_e2e_product_performance_sales_summary_d
    WHERE platform IN ('JD', 'TM', 'RLE', 'DY')                 -- 对齐 PBI 数据源加载过滤（与切片器无关）
      AND data_date BETWEEN '2026-03-29' AND '2026-07-25'       -- This Period（= This Year）
      AND product_type IN ('FA26', 'FA25', 'BSR', 'PF26')       -- 【product_type 切片器·当期】
    GROUP BY brand, ax_class
),

-- ── trade 侧 LP 基线（上年同季）：独立 CTE，product_type_prev 条件 ──
trade_agg_lp AS (
    SELECT
        brand,
        ax_class,
        SUM(net_sales_amt)                                      AS sls_amt_lp
    FROM indep_rl_ads.a02_e2e_product_performance_sales_summary_d
    WHERE platform IN ('JD', 'TM', 'RLE', 'DY')                 -- 对齐 PBI 数据源加载过滤（与切片器无关）
      AND data_date BETWEEN '2025-03-30' AND '2025-09-27'       -- Last Period（vs LP 基线）
      AND product_type_prev IN ('FA26', 'FA25', 'BSR', 'PF26')  -- 【product_type 切片器·基线，上年同季】
    GROUP BY brand, ax_class
),

-- ── trade 侧 LY 基线（财年同期）：独立 CTE，product_type_prev 条件 ──
trade_agg_ly AS (
    SELECT
        brand,
        ax_class,
        SUM(net_sales_amt)                                      AS sls_amt_ly
    FROM indep_rl_ads.a02_e2e_product_performance_sales_summary_d
    WHERE platform IN ('JD', 'TM', 'RLE', 'DY')                 -- 对齐 PBI 数据源加载过滤（与切片器无关）
      AND data_date BETWEEN '2025-03-30' AND '2025-07-26'       -- Last Year（vs LY 基线）
      AND product_type_prev IN ('FA26', 'FA25', 'BSR', 'PF26')  -- 【product_type 切片器·基线，上年同季】
    GROUP BY brand, ax_class
),

-- ── inv 侧当期 (brand, ax_class) 粒度 This 快照日聚合 ──
inv_agg AS (
    SELECT
        brand,
        ax_class,
        SUM(msrp_inv_amt)                                       AS eoh_amt_this
    FROM indep_rl_ads.a02_e2e_product_performance_inv_summary_d
    WHERE data_date = '2026-07-25'                              -- This 期末快照日（单日，不可区间求和）
      AND product_type IN ('FA26', 'FA25', 'BSR', 'PF26')       -- 【product_type 切片器·当期】
    GROUP BY brand, ax_class
),

-- ── inv 侧 LP 基线（上年同季）：LP 快照日 + product_type_prev 条件 ──
inv_agg_lp AS (
    SELECT
        brand,
        ax_class,
        SUM(msrp_inv_amt)                                       AS eoh_amt_lp
    FROM indep_rl_ads.a02_e2e_product_performance_inv_summary_d
    WHERE data_date = '2025-09-27'                              -- LP 期末快照日（单日）
      AND product_type_prev IN ('FA26', 'FA25', 'BSR', 'PF26')  -- 【product_type 切片器·基线，上年同季】
    GROUP BY brand, ax_class
),

-- ── inv 侧 LY 基线（财年同期）：LY 快照日 + product_type_prev 条件 ──
inv_agg_ly AS (
    SELECT
        brand,
        ax_class,
        SUM(msrp_inv_amt)                                       AS eoh_amt_ly
    FROM indep_rl_ads.a02_e2e_product_performance_inv_summary_d
    WHERE data_date = '2025-07-26'                              -- LY 期末快照日（单日）
      AND product_type_prev IN ('FA26', 'FA25', 'BSR', 'PF26')  -- 【product_type 切片器·基线，上年同季】
    GROUP BY brand, ax_class
),

-- ── 行组合 = 当期 ∪ LP 基线 ∪ LY 基线（UNION ALL 再聚合还原 FULL OUTER；
--    单侧 NULL 保留）──
group_agg AS (
    SELECT
        brand,
        ax_class,
        SUM(sls_amt_this)  AS sls_amt_this,
        SUM(sls_amt_lp)    AS sls_amt_lp,
        SUM(sls_amt_ly)    AS sls_amt_ly,
        SUM(eoh_amt_this)  AS eoh_amt_this,
        SUM(eoh_amt_lp)    AS eoh_amt_lp,
        SUM(eoh_amt_ly)    AS eoh_amt_ly
    FROM (
        SELECT brand, ax_class, sls_amt_this,
               NULL AS sls_amt_lp, NULL AS sls_amt_ly,
               NULL AS eoh_amt_this, NULL AS eoh_amt_lp, NULL AS eoh_amt_ly
        FROM trade_agg
        UNION ALL
        SELECT brand, ax_class, NULL, sls_amt_lp, NULL, NULL, NULL, NULL
        FROM trade_agg_lp
        UNION ALL
        SELECT brand, ax_class, NULL, NULL, sls_amt_ly, NULL, NULL, NULL
        FROM trade_agg_ly
        UNION ALL
        SELECT brand, ax_class, NULL, NULL, NULL, eoh_amt_this, NULL, NULL
        FROM inv_agg
        UNION ALL
        SELECT brand, ax_class, NULL, NULL, NULL, NULL, eoh_amt_lp, NULL
        FROM inv_agg_lp
        UNION ALL
        SELECT brand, ax_class, NULL, NULL, NULL, NULL, NULL, eoh_amt_ly
        FROM inv_agg_ly
    ) u
    GROUP BY brand, ax_class
),

-- ── 组内占比（窗口分母 PARTITION BY brand，对应 ALLSELECTED(AX_Class)）──
pct AS (
    SELECT
        brand,
        ax_class,
        sls_amt_this,
        sls_amt_lp,
        sls_amt_ly,
        eoh_amt_this,
        eoh_amt_lp,
        eoh_amt_ly,
        sls_amt_this / NULLIF(SUM(sls_amt_this) OVER (PARTITION BY brand), 0)  AS sls_pct_this,
        sls_amt_lp   / NULLIF(SUM(sls_amt_lp)   OVER (PARTITION BY brand), 0)  AS sls_pct_lp,
        sls_amt_ly   / NULLIF(SUM(sls_amt_ly)   OVER (PARTITION BY brand), 0)  AS sls_pct_ly,
        eoh_amt_this / NULLIF(SUM(eoh_amt_this) OVER (PARTITION BY brand), 0)  AS eoh_pct_this,
        eoh_amt_lp   / NULLIF(SUM(eoh_amt_lp)   OVER (PARTITION BY brand), 0)  AS eoh_pct_lp,
        eoh_amt_ly   / NULLIF(SUM(eoh_amt_ly)   OVER (PARTITION BY brand), 0)  AS eoh_pct_ly
    FROM group_agg
)

SELECT
    brand                                                         AS Label,              -- 分组键（brand 字段 = Label 维度，对数时筛选视觉对象筛选器固定的值）
    ax_class                                                      AS AX_Class,
    sls_pct_this                                                  AS SLS_Amt_Pct,        -- SLS Amt%（0.2634 → PBI 显示 26%）
    CASE WHEN sls_amt_lp IS NULL OR sls_amt_lp = 0 THEN NULL
         WHEN sls_amt_this IS NULL OR sls_amt_this = 0 THEN -1
         ELSE sls_amt_this / sls_amt_lp - 1 END                   AS SLS_Amt_Pct_vs_LP,  -- 金额同比（0.12 → PBI 显示 12%；基线为上年同季口径）
    CASE WHEN sls_amt_ly IS NULL OR sls_amt_ly = 0 THEN NULL
         WHEN sls_amt_this IS NULL OR sls_amt_this = 0 THEN -1
         ELSE sls_amt_this / sls_amt_ly - 1 END                   AS SLS_Amt_Pct_vs_LY,  -- 金额同比（基线为上年同季口径）
    eoh_pct_this                                                  AS EOH_Amt_Pct,        -- EOH Amt%（This 快照日时点）
    CASE WHEN eoh_amt_lp IS NULL OR eoh_amt_lp = 0 THEN NULL
         WHEN eoh_amt_this IS NULL OR eoh_amt_this = 0 THEN -1
         ELSE eoh_amt_this / eoh_amt_lp - 1 END                   AS EOH_Amt_Pct_vs_LP,  -- 金额同比（LP 快照日 '2025-09-27'；基线为上年同季口径）
    CASE WHEN eoh_amt_ly IS NULL OR eoh_amt_ly = 0 THEN NULL
         WHEN eoh_amt_this IS NULL OR eoh_amt_this = 0 THEN -1
         ELSE eoh_amt_this / eoh_amt_ly - 1 END                   AS EOH_Amt_Pct_vs_LY,  -- 金额同比（LY 快照日 '2025-07-26'；基线为上年同季口径）
    sls_amt_this                                                  AS SLS_Amt_TY,         -- 参照：两期原始金额（核对用）
    sls_amt_lp                                                    AS SLS_Amt_LP,
    sls_amt_ly                                                    AS SLS_Amt_LY,
    eoh_amt_this                                                  AS EOH_Amt_TY,
    eoh_amt_lp                                                    AS EOH_Amt_LP,
    eoh_amt_ly                                                    AS EOH_Amt_LY
FROM pct
ORDER BY
    Label ASC,
    AX_Class ASC;
