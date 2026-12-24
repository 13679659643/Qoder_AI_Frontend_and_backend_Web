# Platform Merchandising Performance 卡片图 KPI 解决方案

> **版本**: v1.3（vs LP 改为 SLS Amt 金额同比：`Platform Merchandising Card SLS Amt% vs LP Value` = 本期金额 / 同期金额 − 1，Display 输出百分比一位小数；五个 Display 空值显示 0% 并处理极小负值；度量名称不变）。v1.2（vs LP 基线的商品维度改为上年同季：`Platform Merchandising Card SLS Amt% vs LP Value` 的 LP 分子 / LP 分母两处聚合解除 Slicer_Product_Type 对事实表的筛选，改按事实表 product_type_prev 过滤；无行维度，分子分母共用同一 prev 过滤器；度量名称不变）。v1.1（品牌筛选器断开维度改造：Slicer_Label → Slicer_Label_Default_Value，VALUES + IN 显式过滤 sales / a05，默认值 "M Polo" 由报表保存时切片器初始选中状态实现）
> **模块**: RL E2E Merch Dashboard - Dimension Cross Analysis Tab - Platform Merchandising Performance（子模块八，卡片图衍生场景）
> **关联口径**: 口径文档/口径Markdown格式/Dimension Cross Analysis.md - 子模块八：Platform Merchandising Performance（§34-§39）+ 口径文档/口径Markdown格式/actual除target逻辑详情.md（TAR 类指标五粒度规则）
> **数据底表（销售类）**: a02_e2e_product_performance_sales_summary_d
> **数据底表（目标类）**: a05_e2e_product_fcst_data_d
> **关联维度**: Slicer_Time_Frame（时间粒度）、Slicer_Time_Frame_Min_This / Max_This / Min_Last / Max_Last（日期，断开维度）、Slicer_Framework（framework 视觉对象筛选单选，一对多自动传导）、Slicer_Category / Slicer_Platform_Selection / Slicer_Store_Name（页面筛选器，一对多自动传导）、Slicer_Product_Type（product_type 商品维度，一对多关联；LP 基线经 product_type_prev 上年同季映射）、Slicer_Label_Default_Value（品牌，本模块专属，**与事实表断开维度**，度量值内 VALUES + IN 显式过滤 [brand]）

---

## 1. 需求理解

### 1.1 模块定位

Platform Merchandising Performance 卡片图 KPI：五个指标以独立卡片展示，**无矩阵行 / 列维度**——筛选作用全部由页面筛选器（Slicer_Category / Slicer_Platform_Selection / Slicer_Store_Name 一对多自动传导；Slicer_Label_Default_Value 品牌断开维度，度量值内 VALUES + IN 显式过滤）与视觉对象筛选器（固定单选 Slicer_Framework[framework]）提供。

| 指标 | 计算逻辑 | 数据类型 |
| ---- | -------- | -------- |
| SLS Amt% | 单个 framework 销售金额 / 全部 framework 销售金额（This Period 区间） | percent_1dp |
| SLS Amt% vs LP | SLS Amt This / SLS Amt Last − 1（金额同比，原始比率；Display 层格式化为百分比一位小数） | percent_1dp |
| TAR ACH% | This actual / This target（date to date，全粒度） | percent_1dp |
| MTD TAR Progress | This actual / 分母区间 target（随时间粒度分支） | percent_1dp |
| YTD TAR Progress | This actual / 分母区间 target（随时间粒度分支） | percent_1dp |

每指标独立输出 Value（数值层）+ Display（格式化文本层），共 10 个度量值。

### 1.2 筛选上下文

| 筛选来源 | 作用方式 | DAX 处理 |
| -------- | -------- | -------- |
| Slicer_Time_Frame / Min_This / Max_This / Min_Last / Max_Last | 断开维度，SELECTEDVALUE 读取 | 时间粒度、This / Last 区间、财月财年区间、跨期判定字段，度量值内以 data_date 比较显式过滤两张事实表 |
| Slicer_Framework[framework]（视觉对象筛选固定单选） | 与 sales / a05 一对多关联自动传导 | 分子（SLS Amt% / vs LP / TAR 类 actual 与 target）自然生效；SLS Amt% 与 vs LP 的**分母**需 ALLSELECTED 移除该视觉筛选 |
| Slicer_Category / Slicer_Platform_Selection / Slicer_Store_Name（页面筛选器） | 一对多关联自动传导 | 自然生效，保留在 SLS Amt% 分母中（ALLSELECTED 不触碰这些列） |
| Slicer_Label_Default_Value[label]（品牌，本模块专属） | 断开维度，度量值内 VALUES + `'fact'[brand] IN __Labels` 显式过滤 | 五个 Value 度量值对 sales / a05 全部聚合增补 brand 条件；保留在 SLS Amt% 分母中（ALLSELECTED 仅作用于 Slicer_Framework 两列）；单选 / 多选 = 选中集合过滤，全不选 = 全部品牌；默认值 "M Polo" 由报表保存时切片器初始选中状态实现 |

### 1.3 SLS Amt% 占比口径（单 framework ÷ 总 framework）

- **分子**：视觉对象筛选固定单选 framework + 页面筛选器（关系自动传导），This Period 区间 `sum(net_sales_amt)`
- **分母**：`ALLSELECTED(Slicer_Framework[framework], Slicer_Framework[sort_order])` 移除视觉对象内部的 framework 筛选、保留页面级外部切片器，This Period 区间全部 framework 合计——占比 = 单个 framework 占总 framework 的比值
- **两列 ALLSELECTED 的原因**：framework 按 sort_order 按列排序（Sort by Column），视觉对象筛选器的 framework 筛选在引擎查询中以 framework + sort_order 组合筛选形式落地，单列 `ALLSELECTED(Slicer_Framework[framework])` 无法剥离组合筛选中的 sort_order 部分——筛选残留导致分母恒等于分子（占比恒 100%），必须同时 ALLSELECTED 两列
- vs LP 为金额同比：本期金额与同期金额均按单 framework 分子口径取数（本期 This Period 区间、同期 Last Period 区间 + 上年同季 product_type_prev），同比 = 本期金额 / 同期金额 − 1，不涉及 ALLSELECTED 分母

### 1.4 TAR 类指标口径（actual ÷ target）

- **actual**：`a02_e2e_product_performance_sales_summary_d[net_sales_amt]`，恒为 This Period 区间（视觉 framework 筛选 + 页面筛选器自动传导）
- **target**：`a05_e2e_product_fcst_data_d[fcst_sales_amt]`，时间区间随指标与粒度分支（framework / 渠道 / 品牌等维度筛选经一对多关系同步传导至 a05）

**粒度 × 指标计算矩阵**：

| 时间粒度 | TAR ACH% | MTD TAR Progress | YTD TAR Progress |
| -------- | -------- | ---------------- | ---------------- |
| Day | This / This | 不跨财月：This / 财月 target；跨财月：不计算 | 不跨财年：This / 财年 target；跨财年：不计算 |
| Week | This / This | 同 Day | 同 Day |
| Month | This / This | This / This（分子分母始终和 This Period 区间一致） | 不跨财年：This / 财年 target；跨财年：不计算 |
| Quarter | This / This | 不计算 | 不跨财年：This / 财年 target；跨财年：不计算 |
| Year | This / This | 不计算 | 计算，This / This（分子分母始终和 This Period 区间一致） |

- **时间粒度**读 `SELECTEDVALUE(Slicer_Time_Frame[TimeFrame_ID])`（Day / Week / Month / Quarter / Year）
- **跨财月判定**：不区分粒度，比较 `Slicer_Time_Frame_Min_This[TimeFrame_Min_Month_Value]` 与 `Slicer_Time_Frame_Max_This[TimeFrame_Max_Month_Value]`（财月 value，文本类型），不相等 → 跨财月
- **跨财年判定**：不区分粒度，比较 `Slicer_Time_Frame_Min_This[TimeFrame_Min_Year_Value]` 与 `Slicer_Time_Frame_Max_This[TimeFrame_Max_Year_Value]`（财年 value，文本类型），不相等 → 跨财年
- **target MTD 区间**：`[Slicer_Time_Frame_Max_This[Fiscal_Month_First_Day], Slicer_Time_Frame_Max_This[Fiscal_Month_Last_Day]]`（TimeFrame_Max 所在财月）
- **target YTD 区间**：`[Slicer_Time_Frame_Max_This[Fiscal_Year_First_Day], Slicer_Time_Frame_Max_This[Fiscal_Year_Last_Day]]`（TimeFrame_Max 所在财年）
- **不计算** = Value 返回 BLANK → Display 返回 BLANK()（卡片显示空白）
- actual / target 同为底表 RMB 原值相除，TAR 比率不受币种选择影响

---

## 2. 方案设计

### 2.1 度量值分层

```
SLS Amt% Value
    ←  分子：framework 视觉筛选自然传导 + This Period 区间
       分母：ALLSELECTED(Slicer_Framework[framework], Slicer_Framework[sort_order]) + This Period 区间
    ↓
SLS Amt% vs LP Value
    ←  SLS Amt% This（复用 SLS Amt% Value）- SLS Amt% Last（LP 区间同构占比）
    ↓
TAR ACH% / MTD TAR Progress / YTD TAR Progress Value
    ←  actual（This Period 区间）÷ target（区间随指标与粒度分支）
    ↓
各指标 Display
    ←  percent_1dp：FORMAT(__Value, "#,##0.0%")
       percent_1dp（vs LP）：IF(正数, "+", "") & FORMAT(__Value, "#,##0.0%")（金额同比，含正号）
       空值显示 0%（不带小数位）；极小负值补负号
```

### 2.2 度量值清单

| 序号 | 度量值名称 | Display Folder | 类型 |
| ---- | ---------- | -------------- | ---- |
| 1 | Platform Merchandising Card SLS Amt% Value | Card KPIs\Values | percent_1dp |
| 2 | Platform Merchandising Card SLS Amt% Display | Card KPIs\Display | percent_1dp |
| 3 | Platform Merchandising Card SLS Amt% vs LP Value | Card KPIs\Values | percent_1dp |
| 4 | Platform Merchandising Card SLS Amt% vs LP Display | Card KPIs\Display | percent_1dp |
| 5 | Platform Merchandising Card TAR ACH% Value | Card KPIs\Values | percent_1dp |
| 6 | Platform Merchandising Card TAR ACH% Display | Card KPIs\Display | percent_1dp |
| 7 | Platform Merchandising Card MTD TAR Progress Value | Card KPIs\Values | percent_1dp |
| 8 | Platform Merchandising Card MTD TAR Progress Display | Card KPIs\Display | percent_1dp |
| 9 | Platform Merchandising Card YTD TAR Progress Value | Card KPIs\Values | percent_1dp |
| 10 | Platform Merchandising Card YTD TAR Progress Display | Card KPIs\Display | percent_1dp |

卡片图绑定：卡片主体（数据标签）绑 Display（文本）；数据标签精度 / 条件格式（若有）绑 Value（数值）。

---

## 3. 度量值实现

### 3.1 Platform Merchandising Card SLS Amt% Value

```dax
Platform Merchandising Card SLS Amt% Value = 
// ========================================
// 度量值: Platform Merchandising Card SLS Amt% Value
// 中文名: 单Framework销售金额占比（卡片）
// Display Folder: Platform Merchandising Performance\Card KPIs\Values
// 用途: 卡片图 SLS Amt%——单个 framework 销售金额 / 全部 framework 销售金额
//       分子: 视觉对象筛选固定单选 Slicer_Framework[framework] + 页面筛选器
//             （一对多关联自动传导），This Period 区间 sum(net_sales_amt)
//       分母: ALLSELECTED(Slicer_Framework[framework], Slicer_Framework[sort_order])
//             移除视觉对象内部 framework 筛选、保留页面级外部切片器，
//             This Period 区间全部 framework 合计
// 依赖: Slicer_Time_Frame_Min_This[TimeFrame_Min] / Slicer_Time_Frame_Max_This[TimeFrame_Max]
//       Slicer_Framework[framework, sort_order]
//       Slicer_Label_Default_Value[label]（品牌，断开维度，VALUES + IN 显式过滤）
// 数据底表: a02_e2e_product_performance_sales_summary_d
// 说明: framework 按 sort_order 按列排序，视觉筛选以 framework + sort_order
//       组合筛选落地，分母必须两列同时 ALLSELECTED（单列写法筛选残留
//       → 分母恒等于分子 → 占比恒 100%）
// ========================================

// ── This Period 时间区间（日期筛选器断开维度，度量值内显式过滤）──
VAR __PeriodMin = SELECTEDVALUE(Slicer_Time_Frame_Min_This[TimeFrame_Min])
VAR __PeriodMax = SELECTEDVALUE(Slicer_Time_Frame_Max_This[TimeFrame_Max])

// ── 品牌筛选（Slicer_Label_Default_Value 断开维度，VALUES + IN；全不选 = 全部品牌）──
VAR __Labels = VALUES(Slicer_Label_Default_Value[label])

// ── 分子：视觉对象筛选单选 framework + 页面筛选器（关系自动传导）──
VAR __SLSAmt_This =
    CALCULATE(
        SUM('a02_e2e_product_performance_sales_summary_d'[net_sales_amt]),
        'a02_e2e_product_performance_sales_summary_d'[brand] IN __Labels,
        'a02_e2e_product_performance_sales_summary_d'[data_date] >= __PeriodMin,
        'a02_e2e_product_performance_sales_summary_d'[data_date] <= __PeriodMax
    )

// ── 分母：ALLSELECTED 两列移除视觉 framework 筛选，保留外部切片器 ──
// framework + sort_order 两列同时 ALLSELECTED（按列排序组合筛选需整体剥离）
VAR __SLSAmt_Total =
    CALCULATE(
        SUM('a02_e2e_product_performance_sales_summary_d'[net_sales_amt]),
        'a02_e2e_product_performance_sales_summary_d'[brand] IN __Labels,
        ALL(Slicer_Framework[framework], Slicer_Framework[sort_order]),
        'a02_e2e_product_performance_sales_summary_d'[data_date] >= __PeriodMin,
        'a02_e2e_product_performance_sales_summary_d'[data_date] <= __PeriodMax,
        NOT ISBLANK('Slicer_Framework'[framework])
    )

RETURN
    DIVIDE(__SLSAmt_This, __SLSAmt_Total)
```

### 3.2 Platform Merchandising Card SLS Amt% Display

```dax
Platform Merchandising Card SLS Amt% Display =
// ========================================
// 度量值: Platform Merchandising Card SLS Amt% Display
// 中文名: 单Framework销售金额占比显示（卡片）
// Display Folder: Platform Merchandising Performance\Card KPIs\Display
// 用途: 卡片图 SLS Amt% 格式化显示，percent_1dp：百分比一位小数，不含正号
// 依赖: [Platform Merchandising Card SLS Amt% Value]
// 空值规则: 两套写法二选一（见 RETURN）——当前启用「空值显示 0%」，原「返回 BLANK()」写法以注释保留
// ========================================
    VAR __Value = [Platform Merchandising Card SLS Amt% Value]
    VAR __Text = FORMAT(COALESCE(__Value, 0), "#,##0.0%")    // 26.5%

    RETURN
        // ── 方案一（启用）：空值显示 0%（空值不带小数位）──
        IF(
            ISBLANK(__Value),
            "0%",
            // 负数四舍五入后为 0 时 FORMAT 不输出负号，这里补上
            IF(__Value < 0 && NOT CONTAINSSTRING(__Text, "-"), "-" & __Text, __Text)
        )
        // ── 方案二（停用）：空值返回 BLANK()（卡片显示空白）──
        // IF(
        //     ISBLANK(__Value),
        //     BLANK(),
        //     IF(__Value < 0 && NOT CONTAINSSTRING(__Text, "-"), "-" & __Text, __Text)
        // )
```

### 3.3 Platform Merchandising Card SLS Amt% vs LP Value

```dax
Platform Merchandising Card SLS Amt% vs LP Value =
// ========================================
// 度量值: Platform Merchandising Card SLS Amt% vs LP Value
// 中文名: 单Framework销售金额vs LP（卡片，金额同比）
// Display Folder: Platform Merchandising Performance\Card KPIs\Values
// 用途: 卡片图 vs LP——SLS Amt 金额同比 = 本期 SLS Amt / 同期（Last Period）SLS Amt − 1（原始比率）
//       本期金额 = 视觉 framework 筛选 + 页面筛选器，This Period 区间（与 SLS Amt% Value 的分子同口径）
//       同期金额 = 同上下文 + 上年同季 product_type_prev，Last Period 区间
// 依赖: Slicer_Time_Frame_Min_This[TimeFrame_Min] / Slicer_Time_Frame_Max_This[TimeFrame_Max]
//       Slicer_Time_Frame_Min_Last[TimeFrame_Min] / Slicer_Time_Frame_Max_Last[TimeFrame_Max]
//       Slicer_Product_Type[product_type]（LP 基线商品维度 = product_type_prev 上年同季）
//       Slicer_Label_Default_Value[label]（品牌，断开维度，VALUES + IN 显式过滤）
// 类型: percent_1dp（金额同比，原始比率；Display 层格式化为百分比一位小数，不是占比差值）
// 空值规则: 同期金额为 0 或空 → BLANK；本期金额为 0 或空且同期有值 → -1（Display 显示 -100.0%）
// ========================================

// ── This Period 时间区间 ──
VAR __PeriodMin = SELECTEDVALUE(Slicer_Time_Frame_Min_This[TimeFrame_Min])
VAR __PeriodMax = SELECTEDVALUE(Slicer_Time_Frame_Max_This[TimeFrame_Max])

// ── Last Period 时间区间 ──
VAR __PeriodMin_LY = SELECTEDVALUE(Slicer_Time_Frame_Min_Last[TimeFrame_Min])
VAR __PeriodMax_LY = SELECTEDVALUE(Slicer_Time_Frame_Max_Last[TimeFrame_Max])

// ── 品牌筛选（Slicer_Label_Default_Value 断开维度，VALUES + IN；全不选 = 全部品牌）──
VAR __Labels = VALUES(Slicer_Label_Default_Value[label])

// ── product_type 上年同季（必须在移除筛选【之前】捕获 VALUES）──
VAR __SelectedProductType = VALUES('Slicer_Product_Type'[product_type])
VAR __PrevFilter_Sales =
    FILTER(
        ALL('a02_e2e_product_performance_sales_summary_d'[product_type_prev]),
        'a02_e2e_product_performance_sales_summary_d'[product_type_prev] IN __SelectedProductType
    )

// ── 同期金额：视觉 framework 筛选 + 页面筛选器，上年同季 product_type_prev，LP 区间 ──
VAR __SLSAmt_Last =
    CALCULATE(
        SUM('a02_e2e_product_performance_sales_summary_d'[net_sales_amt]),
        'a02_e2e_product_performance_sales_summary_d'[brand] IN __Labels,
        REMOVEFILTERS('Slicer_Product_Type'),
        __PrevFilter_Sales,
        'a02_e2e_product_performance_sales_summary_d'[data_date] >= __PeriodMin_LY,
        'a02_e2e_product_performance_sales_summary_d'[data_date] <= __PeriodMax_LY
    )

// ── 本期金额：视觉 framework 筛选 + 页面筛选器，This Period 区间 ──
VAR __SLSAmt_This =
    CALCULATE(
        SUM('a02_e2e_product_performance_sales_summary_d'[net_sales_amt]),
        'a02_e2e_product_performance_sales_summary_d'[brand] IN __Labels,
        'a02_e2e_product_performance_sales_summary_d'[data_date] >= __PeriodMin,
        'a02_e2e_product_performance_sales_summary_d'[data_date] <= __PeriodMax
    )

RETURN
    IF(
        ISBLANK(__SLSAmt_Last) || __SLSAmt_Last = 0,
        BLANK(),
        IF(
            ISBLANK(__SLSAmt_This) || __SLSAmt_This = 0,
            -1,
            DIVIDE(__SLSAmt_This, __SLSAmt_Last) - 1    // 金额同比，原始比率
        )
    )
```

### 3.4 Platform Merchandising Card SLS Amt% vs LP Display

```dax
Platform Merchandising Card SLS Amt% vs LP Display =
// ========================================
// 度量值: Platform Merchandising Card SLS Amt% vs LP Display
// 中文名: 单Framework销售金额vs LP显示（卡片）
// Display Folder: Platform Merchandising Performance\Card KPIs\Display
// 用途: 卡片图 vs LP 格式化显示，percent_1dp：金额同比，百分比一位小数
//       负数自带负号、零值 0.0%、含正号；空值显示 0%（不带小数位）
// 依赖: [Platform Merchandising Card SLS Amt% vs LP Value]
// 空值规则: 两套写法二选一（见 RETURN）——当前启用「空值显示 0%」
// ========================================
    VAR __Value = [Platform Merchandising Card SLS Amt% vs LP Value]
    VAR __Text = IF(__Value > 0, "+", "") & FORMAT(COALESCE(__Value, 0), "#,##0.0%")    // +26.5% / -3.0%

    RETURN
        // ── 方案一（启用）：空值显示 0%（空值不带小数位）──
        IF(
            ISBLANK(__Value),
            "0%",
            // 负数四舍五入后为 0 时 FORMAT 不输出负号，这里补上
            IF(__Value < 0 && NOT CONTAINSSTRING(__Text, "-"), "-" & __Text, __Text)
        )
        // ── 方案二（停用）：空值返回 BLANK()（卡片显示空白）──
        // IF(
        //     ISBLANK(__Value),
        //     BLANK(),
        //     IF(__Value < 0 && NOT CONTAINSSTRING(__Text, "-"), "-" & __Text, __Text)
        // )
```

### 3.5 Platform Merchandising Card TAR ACH% Value

```dax
Platform Merchandising Card TAR ACH% Value =
// ========================================
// 度量值: Platform Merchandising Card TAR ACH% Value
// 中文名: 目标达成率（卡片）
// Display Folder: Platform Merchandising Performance\Card KPIs\Values
// 用途: 卡片图 TAR ACH%——This actual / This target（date to date，全粒度
//       分子分母均 This Period 区间）
//       actual: sales[net_sales_amt]（视觉 framework 筛选 + 页面筛选器自动传导）
//       target: a05[fcst_sales_amt]（维度筛选经一对多关系同步传导）
// 依赖: Slicer_Time_Frame_Min_This[TimeFrame_Min] / Slicer_Time_Frame_Max_This[TimeFrame_Max]
//       Slicer_Label_Default_Value[label]（品牌，断开维度，VALUES + IN 显式过滤 actual / target）
// 数据底表: a02_e2e_product_performance_sales_summary_d（actual）
//           a05_e2e_product_fcst_data_d（target）
// 汇率: actual / target 同币种相除，比率不受币种选择影响
// ========================================

// ── This Period 时间区间（actual 与 target 同区间）──
VAR __PeriodMin = SELECTEDVALUE(Slicer_Time_Frame_Min_This[TimeFrame_Min])
VAR __PeriodMax = SELECTEDVALUE(Slicer_Time_Frame_Max_This[TimeFrame_Max])

// ── 品牌筛选（Slicer_Label_Default_Value 断开维度，VALUES + IN；全不选 = 全部品牌）──
VAR __Labels = VALUES(Slicer_Label_Default_Value[label])

// ── actual：This Period 区间销售金额 ──
VAR __Actual =
    CALCULATE(
        SUM('a02_e2e_product_performance_sales_summary_d'[net_sales_amt]),
        'a02_e2e_product_performance_sales_summary_d'[brand] IN __Labels,
        'a02_e2e_product_performance_sales_summary_d'[data_date] >= __PeriodMin,
        'a02_e2e_product_performance_sales_summary_d'[data_date] <= __PeriodMax
    )

// ── target：This Period 区间预测销售金额（a05 与日期筛选器断开维度，显式过滤）──
VAR __Target =
    CALCULATE(
        SUM('a05_e2e_product_fcst_data_d'[fcst_sales_amt]),
        'a05_e2e_product_fcst_data_d'[brand] IN __Labels,
        'a05_e2e_product_fcst_data_d'[data_date] >= __PeriodMin,
        'a05_e2e_product_fcst_data_d'[data_date] <= __PeriodMax
    )

RETURN
    DIVIDE(__Actual, __Target)
```

### 3.6 Platform Merchandising Card TAR ACH% Display

```dax
Platform Merchandising Card TAR ACH% Display =
// ========================================
// 度量值: Platform Merchandising Card TAR ACH% Display
// 中文名: 目标达成率显示（卡片）
// Display Folder: Platform Merchandising Performance\Card KPIs\Display
// 用途: 卡片图 TAR ACH% 格式化显示，percent_1dp：百分比一位小数，不含正号
// 依赖: [Platform Merchandising Card TAR ACH% Value]
// 空值规则: BLANK 返回 BLANK()（卡片显示空白）
// ========================================
    VAR __Value = [Platform Merchandising Card TAR ACH% Value]
    VAR __Text = FORMAT(COALESCE(__Value, 0), "#,##0.0%")    // 96.5%

    RETURN
        // ── 方案一（启用）：空值显示 0%（空值不带小数位）──
        IF(
            ISBLANK(__Value),
            "0%",
            // 负数四舍五入后为 0 时 FORMAT 不输出负号，这里补上
            IF(__Value < 0 && NOT CONTAINSSTRING(__Text, "-"), "-" & __Text, __Text)
        )
        // ── 方案二（停用）：空值返回 BLANK()（卡片显示空白）──
        // IF(
        //     ISBLANK(__Value),
        //     BLANK(),
        //     IF(__Value < 0 && NOT CONTAINSSTRING(__Text, "-"), "-" & __Text, __Text)
        // )
```

### 3.7 Platform Merchandising Card MTD TAR Progress Value

```dax
Platform Merchandising Card MTD TAR Progress Value =
// ========================================
// 度量值: Platform Merchandising Card MTD TAR Progress Value
// 中文名: 月度目标进度（卡片）
// Display Folder: Platform Merchandising Performance\Card KPIs\Values
// 用途: 卡片图 MTD TAR Progress——actual 恒为 This Period 区间，分母区间随粒度分支：
//       Day / Week   → 不跨财月：This actual / 所在财月汇总 target；跨财月：不计算
//       Month        → This / This（分子分母始终和 This Period 区间一致）
//       Quarter / Year → 不计算
// 依赖: Slicer_Time_Frame[TimeFrame_ID]（时间粒度）
//       Slicer_Time_Frame_Min_This[TimeFrame_Min] / Slicer_Time_Frame_Max_This[TimeFrame_Max]
//       Slicer_Time_Frame_Max_This[Fiscal_Month_First_Day / Fiscal_Month_Last_Day]（财月区间）
//       Slicer_Time_Frame_Min_This[TimeFrame_Min_Month_Value] 与
//       Slicer_Time_Frame_Max_This[TimeFrame_Max_Month_Value]（跨财月判定，文本比较）
// 数据底表: a02_e2e_product_performance_sales_summary_d（actual）
//           a05_e2e_product_fcst_data_d（target）
// ========================================

// ── This Period 时间区间（actual）──
VAR __PeriodMin = SELECTEDVALUE(Slicer_Time_Frame_Min_This[TimeFrame_Min])
VAR __PeriodMax = SELECTEDVALUE(Slicer_Time_Frame_Max_This[TimeFrame_Max])

// ── 品牌筛选（Slicer_Label_Default_Value 断开维度，VALUES + IN；全不选 = 全部品牌）──
VAR __Labels = VALUES(Slicer_Label_Default_Value[label])

// ── 财月区间（TimeFrame_Max 所在财月）──
VAR __MonthFirstDay = SELECTEDVALUE(Slicer_Time_Frame_Max_This[Fiscal_Month_First_Day])
VAR __MonthLastDay = SELECTEDVALUE(Slicer_Time_Frame_Max_This[Fiscal_Month_Last_Day])

// ── 时间粒度与跨财月判定（判定不区分粒度，直接比较财月 value 文本）──
VAR __TimeFrameID = SELECTEDVALUE(Slicer_Time_Frame[TimeFrame_ID])
VAR __IsCrossMonth =
    SELECTEDVALUE(Slicer_Time_Frame_Min_This[TimeFrame_Min_Month_Value])
        <> SELECTEDVALUE(Slicer_Time_Frame_Max_This[TimeFrame_Max_Month_Value])

// ── actual：This Period 区间销售金额 ──
VAR __Actual =
    CALCULATE(
        SUM('a02_e2e_product_performance_sales_summary_d'[net_sales_amt]),
        'a02_e2e_product_performance_sales_summary_d'[brand] IN __Labels,
        'a02_e2e_product_performance_sales_summary_d'[data_date] >= __PeriodMin,
        'a02_e2e_product_performance_sales_summary_d'[data_date] <= __PeriodMax
    )

// ── target：分母区间随粒度分支 ──
// Day / Week 不跨财月取财月汇总 target；Month 直接取 This Period 区间 target
VAR __Target =
    SWITCH(
        TRUE(),
        __TimeFrameID IN {"Day", "Week"},
            IF(
                __IsCrossMonth,
                BLANK(),    // 跨财月：不计算（外层 DIVIDE 返回 BLANK）
                CALCULATE(
                    SUM('a05_e2e_product_fcst_data_d'[fcst_sales_amt]),
                    'a05_e2e_product_fcst_data_d'[brand] IN __Labels,
                    'a05_e2e_product_fcst_data_d'[data_date] >= __MonthFirstDay,
                    'a05_e2e_product_fcst_data_d'[data_date] <= __MonthLastDay
                )
            ),
        __TimeFrameID = "Month",
            CALCULATE(
                SUM('a05_e2e_product_fcst_data_d'[fcst_sales_amt]),
                'a05_e2e_product_fcst_data_d'[brand] IN __Labels,
                'a05_e2e_product_fcst_data_d'[data_date] >= __PeriodMin,
                'a05_e2e_product_fcst_data_d'[data_date] <= __PeriodMax
            ),
        BLANK()    // Quarter / Year 及其他：不计算
    )

RETURN
    DIVIDE(__Actual, __Target)
```

### 3.8 Platform Merchandising Card MTD TAR Progress Display

```dax
Platform Merchandising Card MTD TAR Progress Display =
// ========================================
// 度量值: Platform Merchandising Card MTD TAR Progress Display
// 中文名: 月度目标进度显示（卡片）
// Display Folder: Platform Merchandising Performance\Card KPIs\Display
// 用途: 卡片图 MTD TAR Progress 格式化显示，percent_1dp：百分比一位小数，不含正号
// 依赖: [Platform Merchandising Card MTD TAR Progress Value]
// 空值规则: BLANK 返回 BLANK()（卡片显示空白；"不计算"场景由此消化）
// ========================================
    VAR __Value = [Platform Merchandising Card MTD TAR Progress Value]
    VAR __Text = FORMAT(COALESCE(__Value, 0), "#,##0.0%")    // 78.3%

    RETURN
        // ── 方案一（启用）：空值显示 0%（空值不带小数位）──
        IF(
            ISBLANK(__Value),
            "0%",
            // 负数四舍五入后为 0 时 FORMAT 不输出负号，这里补上
            IF(__Value < 0 && NOT CONTAINSSTRING(__Text, "-"), "-" & __Text, __Text)
        )
        // ── 方案二（停用）：空值返回 BLANK()（卡片显示空白）──
        // IF(
        //     ISBLANK(__Value),
        //     BLANK(),
        //     IF(__Value < 0 && NOT CONTAINSSTRING(__Text, "-"), "-" & __Text, __Text)
        // )
```

### 3.9 Platform Merchandising Card YTD TAR Progress Value

```dax
Platform Merchandising Card YTD TAR Progress Value =
// ========================================
// 度量值: Platform Merchandising Card YTD TAR Progress Value
// 中文名: 年度目标进度（卡片）
// Display Folder: Platform Merchandising Performance\Card KPIs\Values
// 用途: 卡片图 YTD TAR Progress——actual 恒为 This Period 区间，分母区间随粒度分支：
//       Day / Week / Month / Quarter → 不跨财年：This actual / 所在财年汇总 target；
//                                     跨财年：不计算
//       Year                          → 始终计算，This / This（分子分母始终和
//                                     This Period 区间一致）
// 依赖: Slicer_Time_Frame[TimeFrame_ID]（时间粒度）
//       Slicer_Time_Frame_Min_This[TimeFrame_Min] / Slicer_Time_Frame_Max_This[TimeFrame_Max]
//       Slicer_Time_Frame_Max_This[Fiscal_Year_First_Day / Fiscal_Year_Last_Day]（财年区间）
//       Slicer_Time_Frame_Min_This[TimeFrame_Min_Year_Value] 与
//       Slicer_Time_Frame_Max_This[TimeFrame_Max_Year_Value]（跨财年判定，文本比较）
// 数据底表: a02_e2e_product_performance_sales_summary_d（actual）
//           a05_e2e_product_fcst_data_d（target）
// ========================================

// ── This Period 时间区间（actual）──
VAR __PeriodMin = SELECTEDVALUE(Slicer_Time_Frame_Min_This[TimeFrame_Min])
VAR __PeriodMax = SELECTEDVALUE(Slicer_Time_Frame_Max_This[TimeFrame_Max])

// ── 品牌筛选（Slicer_Label_Default_Value 断开维度，VALUES + IN；全不选 = 全部品牌）──
VAR __Labels = VALUES(Slicer_Label_Default_Value[label])

// ── 财年区间（TimeFrame_Max 所在财年）──
VAR __YearFirstDay = SELECTEDVALUE(Slicer_Time_Frame_Max_This[Fiscal_Year_First_Day])
VAR __YearLastDay = SELECTEDVALUE(Slicer_Time_Frame_Max_This[Fiscal_Year_Last_Day])

// ── 时间粒度与跨财年判定（判定不区分粒度，直接比较财年 value 文本）──
VAR __TimeFrameID = SELECTEDVALUE(Slicer_Time_Frame[TimeFrame_ID])
VAR __IsCrossYear =
    SELECTEDVALUE(Slicer_Time_Frame_Min_This[TimeFrame_Min_Year_Value])
        <> SELECTEDVALUE(Slicer_Time_Frame_Max_This[TimeFrame_Max_Year_Value])

// ── actual：This Period 区间销售金额 ──
VAR __Actual =
    CALCULATE(
        SUM('a02_e2e_product_performance_sales_summary_d'[net_sales_amt]),
        'a02_e2e_product_performance_sales_summary_d'[brand] IN __Labels,
        'a02_e2e_product_performance_sales_summary_d'[data_date] >= __PeriodMin,
        'a02_e2e_product_performance_sales_summary_d'[data_date] <= __PeriodMax
    )

// ── target：分母区间随粒度分支 ──
// Day / Week / Month / Quarter 不跨财年取财年汇总 target；Year 直接取 This Period 区间 target
VAR __Target =
    SWITCH(
        TRUE(),
        __TimeFrameID IN {"Day", "Week", "Month", "Quarter"},
            IF(
                __IsCrossYear,
                BLANK(),    // 跨财年：不计算（外层 DIVIDE 返回 BLANK）
                CALCULATE(
                    SUM('a05_e2e_product_fcst_data_d'[fcst_sales_amt]),
                    'a05_e2e_product_fcst_data_d'[brand] IN __Labels,
                    'a05_e2e_product_fcst_data_d'[data_date] >= __YearFirstDay,
                    'a05_e2e_product_fcst_data_d'[data_date] <= __YearLastDay
                )
            ),
        __TimeFrameID = "Year",
            CALCULATE(
                SUM('a05_e2e_product_fcst_data_d'[fcst_sales_amt]),
                'a05_e2e_product_fcst_data_d'[brand] IN __Labels,
                'a05_e2e_product_fcst_data_d'[data_date] >= __PeriodMin,
                'a05_e2e_product_fcst_data_d'[data_date] <= __PeriodMax
            ),
        BLANK()    // 其他：不计算
    )

RETURN
    DIVIDE(__Actual, __Target)

// ========================================
// 尾部注释: TAR 三指标 × 五粒度计算矩阵（actual 恒为 This Period 区间）
//   指标             Day             Week            Month           Quarter        Year
//   TAR ACH%         This/This       This/This       This/This       This/This      This/This
//   MTD Progress     不跨月:This/财月 跨月:BLANK     同Day           This/This      BLANK          BLANK
//   YTD Progress     不跨年:This/财年 跨年:BLANK     同Day           同Day          同Day          This/This
//   财月区间 = [Fiscal_Month_First_Day, Fiscal_Month_Last_Day]（TimeFrame_Max 所在财月）
//   财年区间 = [Fiscal_Year_First_Day, Fiscal_Year_Last_Day]（TimeFrame_Max 所在财年）
// ========================================
```

### 3.10 Platform Merchandising Card YTD TAR Progress Display

```dax
Platform Merchandising Card YTD TAR Progress Display =
// ========================================
// 度量值: Platform Merchandising Card YTD TAR Progress Display
// 中文名: 年度目标进度显示（卡片）
// Display Folder: Platform Merchandising Performance\Card KPIs\Display
// 用途: 卡片图 YTD TAR Progress 格式化显示，percent_1dp：百分比一位小数，不含正号
// 依赖: [Platform Merchandising Card YTD TAR Progress Value]
// 空值规则: BLANK 返回 BLANK()（卡片显示空白；"不计算"场景由此消化）
// ========================================
    VAR __Value = [Platform Merchandising Card YTD TAR Progress Value]
    VAR __Text = FORMAT(COALESCE(__Value, 0), "#,##0.0%")    // 64.9%

    RETURN
        // ── 方案一（启用）：空值显示 0%（空值不带小数位）──
        IF(
            ISBLANK(__Value),
            "0%",
            // 负数四舍五入后为 0 时 FORMAT 不输出负号，这里补上
            IF(__Value < 0 && NOT CONTAINSSTRING(__Text, "-"), "-" & __Text, __Text)
        )
        // ── 方案二（停用）：空值返回 BLANK()（卡片显示空白）──
        // IF(
        //     ISBLANK(__Value),
        //     BLANK(),
        //     IF(__Value < 0 && NOT CONTAINSSTRING(__Text, "-"), "-" & __Text, __Text)
        // )
```

---

## 4. 视觉对象配置

| 配置项 | 内容 |
| ------ | ---- |
| 视觉对象类型 | 卡片图 × 5（每指标一张卡片） |
| 数据标签 / 卡片主体 | 各指标 Display 度量值（文本） |
| 数值类条件格式（如有） | 各指标 Value 度量值（数值） |
| 视觉对象筛选器 | Slicer_Framework[framework] 固定单选（五张卡片统一配置；SLS Amt% / vs LP 的分子与 TAR 类的 actual / target 均按该 framework，SLS Amt% 与 vs LP 的分母经 ALLSELECTED 移除该筛选取全部 framework 合计） |
| 页面筛选器 | Slicer_Category / Slicer_Platform_Selection / Slicer_Store_Name（关系一对多自动传导）；Slicer_Label_Default_Value[label]（品牌，断开维度，度量值内 VALUES + IN 显式过滤，默认值 "M Polo" 由保存时切片器初始选中实现，全不选 = 全部品牌）——全部指标分子分母统一生效 |
| 时间筛选器 | Slicer_Time_Frame（粒度）+ Min_This / Max_This / Min_Last / Max_Last（断开维度，度量值内读取） |

---

## 5. 注意事项

1. **SLS Amt% 分母的两列 ALLSELECTED**：framework 按 sort_order 按列排序，视觉对象筛选器的 framework 筛选以 framework + sort_order 组合筛选落地，分母必须 `ALLSELECTED(Slicer_Framework[framework], Slicer_Framework[sort_order])` 两列同写——单列写法无法剥离组合筛选中的 sort_order 部分，筛选残留使分母恒等于分子（占比恒 100%）。
2. **ALLSELECTED 的语义边界**：分母移除的是视觉对象内部 framework 筛选，页面级外部切片器保留——外部 Slicer_Framework 切片器选中多个 framework 时，分母为选中集合合计（占比 = 单 framework ÷ 选中集合合计）；外部不筛选时为全部 framework 合计。Slicer_Category / 渠道 / 品牌等页面筛选器不在 ALLSELECTED 范围，分母统一受其约束。
3. **vs LP 为金额同比**：本期金额 / 同期金额 − 1，度量名称沿用 SLS Amt% vs LP（页面已配置），不再是占比差值（bp）；同期金额为 0 或空返回 BLANK，本期金额为 0 或空且同期有值返回 −1（显示 -100.0%）；两期金额同为 RMB 原始值相除，不受币种影响。
4. **格式与空值显示**：vs LP Display 输出百分比一位小数并含正号（+26.5% / -3.0%）；其余四指标 percent_1dp：`#,##0.0%` 一位小数百分比，不含正号。五个 Display 的空值显示 0%（空值不带小数位），原「返回 BLANK()」写法以注释保留；负数四舍五入后为 0 时在文本前补负号。
5. **TAR 类粒度分支**：actual 恒为 This Period 区间；TAR ACH% 全粒度 This / This；MTD 在 Day / Week 不跨财月取所在财月汇总 target、Month 为 This / This、Quarter / Year 不计算；YTD 在 Day / Week / Month / Quarter 不跨财年取所在财年汇总 target、Year 始终计算且 This / This。"不计算"返回 BLANK，卡片显示空白。
6. **跨财月 / 跨财年判定**：不区分粒度，直接比较 Min_This 与 Max_This 两表的 Month_Value / Year_Value 字段（财月年均为文本类型，如 "2027-08" / "2027"）；时间粒度另行读取 `SELECTEDVALUE(Slicer_Time_Frame[TimeFrame_ID])`。
7. **日期表断开维度**：Slicer_Time_Frame 系列与 sales / a05 均无关系，全部时间区间在度量值内以 data_date 比较显式过滤；其余维度表（Slicer_Framework / Slicer_Category / Slicer_Platform_Selection / Slicer_Store_Name）与事实表一对多关联，筛选自动传导，无需显式 DAX；Slicer_Label_Default_Value（品牌）同样断开维度，以 VALUES + IN 显式过滤（见第 12 条）。
8. **a05 维度同步传导**：target 侧的 framework（视觉筛选）、category / 渠道页面筛选经一对多关系同步传导至 a05，与 actual 侧维度口径天然一致；品牌经度量值内 `'a05'[brand] IN __Labels` 显式过滤（与 actual 侧同构）；a05 无 TTL 预聚合值，卡片全渠道（外部筛选上下文）合计由自然聚合取得。
9. **Display 空值返回 BLANK()**：卡片图显示空白；TAR 类"不计算"场景（跨财月 / 跨财年 / Quarter / Year 的 MTD 等）由此消化。如需 "-" 占位可在 Display 层调整。
10. **汇率说明**：TAR 三指标为 actual / target 同币种相除，SLS Amt% / vs LP 为比率或差值，均不受币种选择影响；本方案无金额类指标，不涉及汇率换算与币种符号。
11. **DAX 语法规范**：文本常量使用双引号，单引号仅用于表名，列名使用方括号；与口径文档存在争议时一切以口径文档为准。
12. **品牌筛选器断开维度（Slicer_Label_Default_Value，v1.1）**：本模块品牌筛选由原 Slicer_Label（一对多关系自动传导）改为 Slicer_Label_Default_Value（本模块专属，结构与 Slicer_Label 一致、值域 = 事实表 [brand] distinct 值，与 sales / a05 断开关系），五个 Value 度量值全部聚合（SLS Amt% 分子分母 / vs LP LP 侧分子分母 / TAR 类 actual 与 target 各区间分支）增补 `'fact'[brand] IN __Labels` 显式过滤；Display 度量值经 Value 继承，无需改动。语义：单选 / 多选 → 选中集合过滤；全不选 → VALUES 返回整表 → IN 等价无筛选（全部品牌）；**默认值 "M Polo" 由报表保存时切片器初始选中状态实现，DAX 层不兜底**（用户清空选择 = 回到全部品牌——此为有意取舍）。brand 谓词为普通显式过滤器，SLS Amt% 分母的 `ALL(Slicer_Framework[framework], sort_order)` 不会剥离 brand 过滤——分母仍限定在选中品牌内，占比口径不变。值域必须与 [brand] 严格一致（含大小写 / 空格）。**页面配置红线**：本页面原 Slicer_Label 切片器必须移除（关系仍在，保留会继续传导）；新切片器不与其他页面的 Slicer_Label 同步切片器；其他模块继续使用 Slicer_Label（关系保留），零影响。
13. **LP 基线商品维度 = 上年同季（v1.2）**：`Platform Merchandising Card SLS Amt% vs LP Value` 的 LP 分子 / LP 分母两处 CALCULATE 内均加 `REMOVEFILTERS('Slicer_Product_Type')` + `__PrevFilter_Sales`（两步缺一不可；`VALUES('Slicer_Product_Type'[product_type])` 必须在移除前捕获）；本模块无行维度，分子分母共用同一组选中值；This 侧占比不受影响；product_type 切片器未选（全选）时的边界行为待业务确认。
