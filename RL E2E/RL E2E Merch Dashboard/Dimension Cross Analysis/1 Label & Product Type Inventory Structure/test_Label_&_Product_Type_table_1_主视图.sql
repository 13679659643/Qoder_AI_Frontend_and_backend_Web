-- ======================================================================
-- 测试 SQL 1/3: 主视图表格（子模块一 Label / 子模块三 Product Type 等，
--                六种行维度切换一次输出）
-- 所属模块: RL E2E Merch Dashboard - Dimension Cross Analysis - Label & Product Type Inventory Structure
-- 关联方案: Label_&_Product_Type_table.md（§4.3 / §4.8 LP 基线度量值 + §4.44~§4.49 金额同比度量值）
-- 语法: MySQL 8.0+（CTE / 窗口函数）
-- 结构: 单段独立执行；Row_Dimension 列区分六种行维度，对数时按 PBI
--       当前所切行维度筛选该列（如行切到 Label → 只看 Row_Dimension='label'）
--
-- ★参数区★（当前为字面量直嵌，修改参数时对全文替换对应日期 / 维度值）
-- Platform:              'ALL'（全选，等价不筛选，SQL 中不附加条件）
-- Store Name:            'ALL'（全选，等价不筛选，SQL 中不附加条件）
-- Sales This Period:     dt ∈ ['2026-03-29', '2026-07-25']（区间汇总）
-- Sales Last Period:     dt ∈ ['2025-03-30', '2025-07-26']（区间汇总）
-- Inventory This 时点:   dt = '2026-07-25'（This Period 最后一天，单日快照）
-- Inventory Last 时点:   dt = '2025-07-26'（Last Period 最后一天，单日快照）
-- YTD 财年第一天:        '2026-03-29'（FY27 财年第一天，与 This Period 起点
--                        重合，本参数下 YTD 区间 = This Period；起始月不同时
--                        同步调整 trade_agg 中 ytd_qty 的 CASE 条件）
-- product_type 切片器:   product_type IN ('FA26', 'FA25', 'BSR', 'PF26')（默认模拟
--                        多选，当期 / This 占比分母使用）
--                        product_type_prev IN ('FA26', 'FA25', 'BSR', 'PF26')（同一组值，
--                        LP 基线使用，上年同季口径）
--                        改切片器选择时两组 IN 列表同步全文替换，且两组条件不可合并
-- 其余商品维度切片器:    全选（等价不筛选，不附加条件；如需单项筛选，在
--                        trade / inv 两侧 WHERE 按已建关系字段同步附加）
-- sales 表加载过滤:      platform IN ('JD', 'TM', 'RLE', 'DY')（对齐 Power Query
--                        数据源过滤，与切片器无关；inv 表无 platform 字段不涉及）
--
-- 口径还原说明:
--   1. 两张 a02 表日期字段为 data_date（非 dt），ISO 字符串比较与日期比较等价
--   2. 占比分母 = 全量合计（对应 DAX ALLSELECTED 五个非 product_type 维度 +
--      product_type 外部选中值 prev 过滤器；本参数下外部筛选全选 = 全量）
--   3. 六种行维度 UNION ALL 一次输出（label / super_season / product_type /
--      ax_class / md_type / division），行维度值来自 trade 侧（= Slicer_ 维度
--      表值域，取自 sales 表 distinct），trade 无记录的维度值不出现在行上，
--      对齐 PBI 行为
--   4. 库存类指标按同一维度独立上卷后 LEFT JOIN（inv 侧同维度全量金额，
--      含 trade 侧无记录的子组合；inv 表无渠道字段，不受 Platform / Store 筛选）
--   5. 期末时点只取快照日单日（不可区间求和）；快照当日缺数时 PBI 度量值会
--      回退到 end period 范围内最近一个快照日，SQL 对比时如发现快照日无
--      数据需相应调整日期
--   6. 空值行为对齐 DAX：分子 NULL 时占比 / MD / ST% 整体输出 NULL（对应
--      DAX DIVIDE 分子 BLANK → BLANK，Display 按 0 显示）；YTD ST% 分母加法对 NULL
--      侧按 0 处理（对应 DAX 算术运算 BLANK 当 0：销售侧有值 + 库存侧空 →
--      分母 = 销售侧值）；vs LP 任一期 NULL 时差值输出 NULL（对应 DAX
--      ISBLANK 拦截，Display 显示 0bp）；MD 分母（吊牌金额）NULL 或 0 时输出 NULL（对应
--      DAX 显式拦截，避免 1 - BLANK() = 1 失真，Display 显示 0%）；MD 分子口径（对齐方案
--      v1.2）：net_sales_amt（原 md_net_sales_amt，业务确认变更）
--   7. vs LP 输出原始差值（×10000 转 bp 在 PBI Display 层实现，如 -0.0152
--      → PBI 显示 -152bp）
--   8. 输出列顺序对齐方案 §6.1 值列顺序：SLS Amt% → EOH Amt% →
--      SLS Amt% vs LP → EOH Amt% vs LP → SLS Amt vs LP → EOH Amt vs LP →
--      SLS Amt → EOH Amt → SLS Unit → EOH Unit → YTD ST% → MD
--   9. YTD ST% 分子全渠道（对齐方案 v1.3）：DAX 内整表 REMOVEFILTERS 两张渠道维度表
--      （Slicer_Platform_Selection / Slicer_Store_Name），即使页面选了渠道切片器也不收窄；
--      本文件所有聚合本就不带渠道条件，无需改动，仅对数时知悉 YTD_ST_Pct 不随渠道变化
--  10. SLS_Amt / EOH_Amt 为绝对金额列（对齐方案 v1.4 §4.39~§4.42）：SQL 输出 CNY 原值，
--      PBI 模型值 = 原值 ÷ 当前 Currency_ExchangeRate（RMB 汇率 = 1 时直接对比）；
--      SLS_Amt 为 This Period 区间汇总（受渠道筛选影响），EOH_Amt 为期末快照日单日
--      （inv 表无渠道字段，不受渠道筛选影响）
--  11. LP 基线商品维度 = 上年同季（对齐方案 v1.5）：LP 聚合在独立 CTE
--      （trade_agg_last / inv_agg_last）完成，分组列中 product_type 换成
--      product_type_prev、其余五个维度仍按自身值分组——对应 DAX 只解除
--      Slicer_Product_Type 筛选、其余行维度筛选经关系照常生效；LP CTE 用
--      product_type_prev IN (...)，当期 CTE 用 product_type IN (...)，两组条件
--      不可同时出现在同一段。行维度切到 product_type 时，行 FA26 的 LP 侧 =
--      trade_agg_last 中 product_type_prev = 'FA26' 的合计（去年 FA25）
--  12. 金额同比（对齐方案 §4.44~§4.49）：SLS_Amt_vs_LP = sls_amt_this / sls_amt_last - 1，
--      EOH_Amt_vs_LP = eoh_amt_this / eoh_amt_last - 1，复用 trade_agg_last / inv_agg_last 的
--      LP 金额（上年同季口径，与占比 vs LP 的 LP 侧同一组取数条件）；同期金额 NULL 或 0
--      → NULL（对应 DAX BLANK，Display 显示 0%），本期金额 NULL 或 0 且同期有值 → -1
--      （PBI 显示 -100%）；SQL 输出原始比率（0.12 → PBI 显示 12%），汇率换算对比值无影响
-- ======================================================================

WITH
-- ── trade 侧六维度组合粒度（This / YTD 条件聚合；NULL 传播对应 DAX SUM 空值）──
trade_agg AS (
    SELECT
        brand,
        super_season,
        product_type,
        ax_class,
        md_type,
        division,
        SUM(CASE WHEN data_date BETWEEN '2026-03-29' AND '2026-07-25'
                 THEN net_sales_amt END)                        AS sls_amt_this,
        SUM(CASE WHEN data_date BETWEEN '2026-03-29' AND '2026-07-25'
                 THEN net_sales_qty END)                        AS sls_unit,
        SUM(CASE WHEN data_date BETWEEN '2026-03-29' AND '2026-07-25'
                 THEN net_sales_qty END)                        AS ytd_qty,      -- YTD 区间 = This（FY27 第一天与 This 起点重合，见参数区）
        SUM(CASE WHEN data_date BETWEEN '2026-03-29' AND '2026-07-25'
                 THEN net_sales_amt END)                         AS md_amt,      -- v1.2 MD 口径变更（业务确认）：分子 = net_sales_amt（与 sls_amt_this 同值，保留独立列便于对数）
        SUM(CASE WHEN data_date BETWEEN '2026-03-29' AND '2026-07-25'
                 THEN msrp_net_sales_amt END)                   AS msrp_amt
    FROM indep_rl_ads.a02_e2e_product_performance_sales_summary_d
    WHERE platform IN ('JD', 'TM', 'RLE', 'DY')                 -- 对齐 PBI 数据源加载过滤（与切片器无关）
      AND data_date BETWEEN '2026-03-29' AND '2026-07-25'       -- Sales This Period
      AND product_type IN ('FA26', 'FA25', 'BSR', 'PF26')       -- 【product_type 切片器·当期】
    GROUP BY brand, super_season, product_type, ax_class, md_type, division
),

-- ── LP 基线（上年同季）：分组列 product_type → product_type_prev，其余维度不变 ──
-- 对应 DAX：REMOVEFILTERS('Slicer_Product_Type') + product_type_prev IN 选中值
trade_agg_last AS (
    SELECT
        brand,
        super_season,
        product_type_prev AS product_type,                      -- 分组键按上年同季替换（行 FA26 ← prev = FA26 的行）
        ax_class,
        md_type,
        division,
        SUM(net_sales_amt)                                      AS sls_amt_last
    FROM indep_rl_ads.a02_e2e_product_performance_sales_summary_d
    WHERE platform IN ('JD', 'TM', 'RLE', 'DY')                 -- 对齐 PBI 数据源加载过滤（与切片器无关）
      AND data_date BETWEEN '2025-03-30' AND '2025-07-26'       -- Sales Last Period（vs LP 基线）
      AND product_type_prev IN ('FA26', 'FA25', 'BSR', 'PF26')  -- 【product_type 切片器·上期，上年同季】
    GROUP BY brand, super_season, product_type_prev, ax_class, md_type, division
),

-- ── inv 侧六维度组合粒度（This 期末快照单日时点）──
inv_agg AS (
    SELECT
        brand,
        super_season,
        product_type,
        ax_class,
        md_type,
        division,
        SUM(msrp_inv_amt)                                       AS eoh_amt_this,
        SUM(inv_qty)                                            AS eoh_unit
    FROM indep_rl_ads.a02_e2e_product_performance_inv_summary_d
    WHERE data_date = '2026-07-25'                              -- 仅 This 期末快照日（单日，不可区间求和）
      AND product_type IN ('FA26', 'FA25', 'BSR', 'PF26')       -- 【product_type 切片器·当期】
    GROUP BY brand, super_season, product_type, ax_class, md_type, division
),

-- ── LP 期末库存（上年同季）：分组列 product_type → product_type_prev ──
inv_agg_last AS (
    SELECT
        brand,
        super_season,
        product_type_prev AS product_type,
        ax_class,
        md_type,
        division,
        SUM(msrp_inv_amt)                                       AS eoh_amt_last
    FROM indep_rl_ads.a02_e2e_product_performance_inv_summary_d
    WHERE data_date = '2025-07-26'                              -- LP 期末快照日（单日）
      AND product_type_prev IN ('FA26', 'FA25', 'BSR', 'PF26')  -- 【product_type 切片器·上期，上年同季】
    GROUP BY brand, super_season, product_type_prev, ax_class, md_type, division
),

-- ── 占比分母：全量合计（对应 DAX ALLSELECTED 五维度 + product_type 外部选中值 prev 过滤器；
--    外部筛选全选 = 全量）──
sales_total AS (
    SELECT
        (SELECT SUM(sls_amt_this) FROM trade_agg)     AS total_sls_amt_this,
        (SELECT SUM(sls_amt_last) FROM trade_agg_last) AS total_sls_amt_last
),
inv_total AS (
    SELECT
        (SELECT SUM(eoh_amt_this) FROM inv_agg)       AS total_eoh_amt_this,
        (SELECT SUM(eoh_amt_last) FROM inv_agg_last)  AS total_eoh_amt_last
),

-- ── 六种行维度上卷（trade 驱动行值；LP 侧按 prev 分组 CTE 以同维度 LEFT JOIN 并入；
--    仅当期有记录的维度值出现在行上，与 PBI 行为一致——vs LP 任一期 BLANK 即显示 "-"）──
rollup AS (
    -- 行维度: label
    SELECT 'label' AS row_dim, t0.dim_val,
           t0.sls_amt_this, tl.sls_amt_last, t0.sls_unit, t0.ytd_qty, t0.md_amt, t0.msrp_amt,
           i0.eoh_amt_this, il.eoh_amt_last, i0.eoh_unit
    FROM (
        SELECT brand AS dim_val,
               SUM(sls_amt_this) AS sls_amt_this,
               SUM(sls_unit)     AS sls_unit,     SUM(ytd_qty)      AS ytd_qty,
               SUM(md_amt)       AS md_amt,       SUM(msrp_amt)     AS msrp_amt
        FROM trade_agg GROUP BY brand
    ) t0
    LEFT JOIN (SELECT brand AS dim_val, SUM(sls_amt_last) AS sls_amt_last
               FROM trade_agg_last GROUP BY brand) tl ON t0.dim_val = tl.dim_val
    LEFT JOIN (
        SELECT brand AS dim_val, SUM(eoh_amt_this) AS eoh_amt_this, SUM(eoh_unit) AS eoh_unit
        FROM inv_agg GROUP BY brand
    ) i0 ON t0.dim_val = i0.dim_val
    LEFT JOIN (SELECT brand AS dim_val, SUM(eoh_amt_last) AS eoh_amt_last
               FROM inv_agg_last GROUP BY brand) il ON t0.dim_val = il.dim_val

    UNION ALL
    -- 行维度: super_season
    SELECT 'super_season', t0.dim_val,
           t0.sls_amt_this, tl.sls_amt_last, t0.sls_unit, t0.ytd_qty, t0.md_amt, t0.msrp_amt,
           i0.eoh_amt_this, il.eoh_amt_last, i0.eoh_unit
    FROM (
        SELECT super_season AS dim_val,
               SUM(sls_amt_this) AS sls_amt_this,
               SUM(sls_unit)     AS sls_unit,     SUM(ytd_qty)      AS ytd_qty,
               SUM(md_amt)       AS md_amt,       SUM(msrp_amt)     AS msrp_amt
        FROM trade_agg GROUP BY super_season
    ) t0
    LEFT JOIN (SELECT super_season AS dim_val, SUM(sls_amt_last) AS sls_amt_last
               FROM trade_agg_last GROUP BY super_season) tl ON t0.dim_val = tl.dim_val
    LEFT JOIN (
        SELECT super_season AS dim_val, SUM(eoh_amt_this) AS eoh_amt_this, SUM(eoh_unit) AS eoh_unit
        FROM inv_agg GROUP BY super_season
    ) i0 ON t0.dim_val = i0.dim_val
    LEFT JOIN (SELECT super_season AS dim_val, SUM(eoh_amt_last) AS eoh_amt_last
               FROM inv_agg_last GROUP BY super_season) il ON t0.dim_val = il.dim_val

    UNION ALL
    -- 行维度: product_type（行值 = product_type；LP 侧按 product_type_prev 分组后以行值关联，
    -- 即行 FA26 的 LP = prev = FA26 的去年数据）
    SELECT 'product_type', t0.dim_val,
           t0.sls_amt_this, tl.sls_amt_last, t0.sls_unit, t0.ytd_qty, t0.md_amt, t0.msrp_amt,
           i0.eoh_amt_this, il.eoh_amt_last, i0.eoh_unit
    FROM (
        SELECT product_type AS dim_val,
               SUM(sls_amt_this) AS sls_amt_this,
               SUM(sls_unit)     AS sls_unit,     SUM(ytd_qty)      AS ytd_qty,
               SUM(md_amt)       AS md_amt,       SUM(msrp_amt)     AS msrp_amt
        FROM trade_agg GROUP BY product_type
    ) t0
    LEFT JOIN (SELECT product_type AS dim_val, SUM(sls_amt_last) AS sls_amt_last
               FROM trade_agg_last GROUP BY product_type) tl ON t0.dim_val = tl.dim_val
    LEFT JOIN (
        SELECT product_type AS dim_val, SUM(eoh_amt_this) AS eoh_amt_this, SUM(eoh_unit) AS eoh_unit
        FROM inv_agg GROUP BY product_type
    ) i0 ON t0.dim_val = i0.dim_val
    LEFT JOIN (SELECT product_type AS dim_val, SUM(eoh_amt_last) AS eoh_amt_last
               FROM inv_agg_last GROUP BY product_type) il ON t0.dim_val = il.dim_val

    UNION ALL
    -- 行维度: ax_class
    SELECT 'ax_class', t0.dim_val,
           t0.sls_amt_this, tl.sls_amt_last, t0.sls_unit, t0.ytd_qty, t0.md_amt, t0.msrp_amt,
           i0.eoh_amt_this, il.eoh_amt_last, i0.eoh_unit
    FROM (
        SELECT ax_class AS dim_val,
               SUM(sls_amt_this) AS sls_amt_this,
               SUM(sls_unit)     AS sls_unit,     SUM(ytd_qty)      AS ytd_qty,
               SUM(md_amt)       AS md_amt,       SUM(msrp_amt)     AS msrp_amt
        FROM trade_agg GROUP BY ax_class
    ) t0
    LEFT JOIN (SELECT ax_class AS dim_val, SUM(sls_amt_last) AS sls_amt_last
               FROM trade_agg_last GROUP BY ax_class) tl ON t0.dim_val = tl.dim_val
    LEFT JOIN (
        SELECT ax_class AS dim_val, SUM(eoh_amt_this) AS eoh_amt_this, SUM(eoh_unit) AS eoh_unit
        FROM inv_agg GROUP BY ax_class
    ) i0 ON t0.dim_val = i0.dim_val
    LEFT JOIN (SELECT ax_class AS dim_val, SUM(eoh_amt_last) AS eoh_amt_last
               FROM inv_agg_last GROUP BY ax_class) il ON t0.dim_val = il.dim_val

    UNION ALL
    -- 行维度: md_type
    SELECT 'md_type', t0.dim_val,
           t0.sls_amt_this, tl.sls_amt_last, t0.sls_unit, t0.ytd_qty, t0.md_amt, t0.msrp_amt,
           i0.eoh_amt_this, il.eoh_amt_last, i0.eoh_unit
    FROM (
        SELECT md_type AS dim_val,
               SUM(sls_amt_this) AS sls_amt_this,
               SUM(sls_unit)     AS sls_unit,     SUM(ytd_qty)      AS ytd_qty,
               SUM(md_amt)       AS md_amt,       SUM(msrp_amt)     AS msrp_amt
        FROM trade_agg GROUP BY md_type
    ) t0
    LEFT JOIN (SELECT md_type AS dim_val, SUM(sls_amt_last) AS sls_amt_last
               FROM trade_agg_last GROUP BY md_type) tl ON t0.dim_val = tl.dim_val
    LEFT JOIN (
        SELECT md_type AS dim_val, SUM(eoh_amt_this) AS eoh_amt_this, SUM(eoh_unit) AS eoh_unit
        FROM inv_agg GROUP BY md_type
    ) i0 ON t0.dim_val = i0.dim_val
    LEFT JOIN (SELECT md_type AS dim_val, SUM(eoh_amt_last) AS eoh_amt_last
               FROM inv_agg_last GROUP BY md_type) il ON t0.dim_val = il.dim_val

    UNION ALL
    -- 行维度: division
    SELECT 'division', t0.dim_val,
           t0.sls_amt_this, tl.sls_amt_last, t0.sls_unit, t0.ytd_qty, t0.md_amt, t0.msrp_amt,
           i0.eoh_amt_this, il.eoh_amt_last, i0.eoh_unit
    FROM (
        SELECT division AS dim_val,
               SUM(sls_amt_this) AS sls_amt_this,
               SUM(sls_unit)     AS sls_unit,     SUM(ytd_qty)      AS ytd_qty,
               SUM(md_amt)       AS md_amt,       SUM(msrp_amt)     AS msrp_amt
        FROM trade_agg GROUP BY division
    ) t0
    LEFT JOIN (SELECT division AS dim_val, SUM(sls_amt_last) AS sls_amt_last
               FROM trade_agg_last GROUP BY division) tl ON t0.dim_val = tl.dim_val
    LEFT JOIN (
        SELECT division AS dim_val, SUM(eoh_amt_this) AS eoh_amt_this, SUM(eoh_unit) AS eoh_unit
        FROM inv_agg GROUP BY division
    ) i0 ON t0.dim_val = i0.dim_val
    LEFT JOIN (SELECT division AS dim_val, SUM(eoh_amt_last) AS eoh_amt_last
               FROM inv_agg_last GROUP BY division) il ON t0.dim_val = il.dim_val
)

SELECT
    row_dim                                                       AS Row_Dimension,   -- 行维度标识（对数时按 PBI 当前行维度筛选）
    dim_val                                                       AS Dimension_Value,
    sls_amt_this / NULLIF(st.total_sls_amt_this, 0)               AS SLS_Amt_Pct,     -- SLS Amt%（0.2634 → PBI 显示 26%）
    eoh_amt_this  / NULLIF(it.total_eoh_amt_this, 0)              AS EOH_Amt_Pct,     -- EOH Amt%（快照日时点）
    sls_amt_this / NULLIF(st.total_sls_amt_this, 0)
      - sls_amt_last / NULLIF(st.total_sls_amt_last, 0)           AS SLS_Amt_Pct_vs_LP,   -- vs LP（原始差值，-0.0152 → PBI 显示 -152bp；LP 侧为上年同季口径）
    eoh_amt_this  / NULLIF(it.total_eoh_amt_this, 0)
      - eoh_amt_last  / NULLIF(it.total_eoh_amt_last, 0)          AS EOH_Amt_Pct_vs_LP,   -- vs LP（双期各自快照日；LP 侧为上年同季口径）
    CASE
        WHEN sls_amt_last IS NULL OR sls_amt_last = 0 THEN NULL    -- 同期金额 NULL / 0 → NULL（对应 DAX BLANK，Display 显示 0%）
        WHEN sls_amt_this IS NULL OR sls_amt_this = 0 THEN -1      -- 本期金额 NULL / 0 且同期有值 → -1（PBI 显示 -100%）
        ELSE sls_amt_this / sls_amt_last - 1
    END                                                           AS SLS_Amt_vs_LP,    -- SLS Amt vs LP（金额同比，原始比率，0.12 → PBI 显示 12%；LP 侧为上年同季口径）
    CASE
        WHEN eoh_amt_last IS NULL OR eoh_amt_last = 0 THEN NULL    -- 同期金额 NULL / 0 → NULL（对应 DAX BLANK，Display 显示 0%）
        WHEN eoh_amt_this IS NULL OR eoh_amt_this = 0 THEN -1      -- 本期金额 NULL / 0 且同期有值 → -1（PBI 显示 -100%）
        ELSE eoh_amt_this / eoh_amt_last - 1
    END                                                           AS EOH_Amt_vs_LP,    -- EOH Amt vs LP（金额同比，双期各自快照日；LP 侧为上年同季口径）
    sls_amt_this                                                  AS SLS_Amt,         -- 主视图 SLS Amt（This Period 区间金额，CNY 原值；PBI = 原值 ÷ 汇率）
    eoh_amt_this                                                  AS EOH_Amt,         -- 主视图 EOH Amt（期末快照日单日金额，CNY 原值；PBI = 原值 ÷ 汇率）
    sls_unit                                                      AS SLS_Unit,
    eoh_unit                                                      AS EOH_Unit,
    ytd_qty
        / NULLIF(COALESCE(ytd_qty, 0) + COALESCE(eoh_unit, 0), 0) AS YTD_ST_Pct,      -- 跨双表：YTD 区间销量 + This 快照日库存
    1 - md_amt / NULLIF(msrp_amt, 0)                              AS MD_Pct           -- 分母空 / 0 → NULL（对齐 DAX 拦截）
FROM rollup
CROSS JOIN sales_total st
CROSS JOIN inv_total it
ORDER BY
    Row_Dimension ASC,
    Dimension_Value ASC;
