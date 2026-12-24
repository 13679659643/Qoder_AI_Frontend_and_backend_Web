# Top Color Sales Performance 表格解决方案

> **版本**: v1.2
> **功能说明**: Top Color Sales Performance：Sales / Inventory 两张并排表格，按 This Period 金额取 Top10 color；Sales 表格列为 SLS Amt / SLS Amt% / SLS Amt vs LP（金额同比）/ SLS Amt% vs LP（占比差值 bp）/ SLS Unit / SLS Unit%，Inventory 表格列为 EOH Amt / EOH Amt% / EOH Unit / EOH Unit%；全部指标列绑定 Display 度量（文本），空值按列格式显示固定文本（金额 → 币种符号 & 0，百分比 → 0%，整数 → 0，bp → 0bp），极小负值补负号；Value 保持返回空（视觉级筛选「金额 Value 不为空」依赖空值），Rank 列置于最后一列收窄列宽作为排序依据；表格数值列（Rank）与文本列混合，不挂「空值变 0」计算组；LP 基线的商品维度按 product_type 上年同季映射；库存数量取 inv_qty，库存金额取 msrp_inv_amt
> **上一版本**: v1.1
> **模块**: RL E2E Merch Dashboard - SKU Sales Tracking Tab - Top Color Sales Performance
> **关联口径**: 口径文档/口径Markdown格式/SKU Sales Tracking.md - 子模块三 Top Color Sales Performance【Sales】（§3~§6）+ 子模块四 Top Color Sales Performance【Inventory】（§7~§10）
> **数据底表（销售类）**: s02_trade_sku_data_d
> **数据底表（库存类）**: s02_inventory_stock_sales_detail_d
> **关联维度**: Slicer_Time_Frame_Min_This / Max_This / Max_Last（时间，断开维度；Max_Last 含 TimeFrame_Min / TimeFrame_Max 两列，用于 Last Period 区间）；Slicer_Currency_Selection（币种，断开维度）；Slicer_Product_Type（product_type 多选切片器，经 1:N 关系传导到两张事实表）
> **筛选影响范围**: date + Platform + Store Name + Division + Slicer_Product_Type（This 侧正常生效；LP 基线在度量值内移除切片器后按 product_type 上年同季取数；其余商品维度切片器对图表的筛选在页面编辑交互中取消）

---

## 1. 需求理解

### 1.1 模块定位

Top Color Sales Performance 是 SKU Sales Tracking Tab 的颜色维度子模块，以两张并排表格展示 Top10 颜色的销售与期末库存表现：

- **Sales 表格**：Top10 color 按 This Period `sum(net_sales_amt)` 降序排列，展示 SLS Amt / SLS Amt% / SLS Amt vs LP / SLS Amt% vs LP / SLS Unit / SLS Unit% 六列指标
- **Inventory 表格**：Top10 color 按 This Period 最后一天 `sum(msrp_inv_amt)` 降序排列，展示 EOH Amt / EOH Amt% / EOH Unit / EOH Unit% 四列指标
- 两表独立呈现、同时可见，无书签切换

### 1.2 行维度与 Top10 机制

| 层级 | 字段  | Sales 表格来源                   | Inventory 表格来源                             |
| ---- | ----- | -------------------------------- | ---------------------------------------------- |
| 1    | Color | s02_trade_sku_data_d[color_name] | s02_inventory_stock_sales_detail_d[color_name] |

- **Sales Top10**：date + Platform + Store Name + Division 筛选组合下，按 color 粒度 This Period `sum(net_sales_amt)` 降序取排名前 10
- **Inventory Top10**：date + Division 筛选组合下，按 color 粒度 This Period 最后一天 `sum(msrp_inv_amt)` 降序取排名前 10
- **排名语义**：金额降序为第一序，金额相同的 color 按 color_name 字母序升序决胜，名次严格连续唯一（1、2、3、……）——名称决胜后不存在共享名次，Top10 恒为 10 行、边界确定（见注意事项 5）
- 通过表格视觉级筛选器（Color Rank 介于 1 与 10）固定行范围，无需为表格单独构建维度表
- **占比分母为全量 color**（含 Top10 之外颜色的金额，非 Top10 集合）：Top10 行的 Amt% / Unit% 加总小于 100%；拓展为 Top10 集合分母的修改方式见 §9

### 1.3 指标清单

| 视图      | 指标      | 计算公式                                                                            | 时间口径                     | 数据类型 / 格式                 |
| --------- | --------- | ----------------------------------------------------------------------------------- | ---------------------------- | ------------------------------- |
| Sales     | SLS Amt   | 该 color 下`sum(net_sales_amt)`                                                   | This Period（区间）          | currency → 币种符号 +`#,##0` |
| Sales     | SLS Amt%  | 分子：该 color 下`sum(net_sales_amt)`；分母：全量 color 下 `sum(net_sales_amt)` | This Period（区间）          | percent_0dp →`#,##0%`        |
| Sales     | SLS Amt vs LP   | `sum(net_sales_amt)`（This）/ `sum(net_sales_amt)`（Last）− 1（变化率，直接复用 SLS Amt Value / LP SLS Amt Value 两度量，同一汇率约掉） | This / Last Period（区间）    | percent_0dp →`#,##0%`        |
| Sales     | SLS Amt% vs LP  | 该 color This Period 占比 − Last Period 占比（差值，bp 指标，展示时 ×10000 转 bp） | —                           | integer_bp →`#,##0bp`       |
| Sales     | SLS Unit  | 该 color 下`sum(product_qty)`                                                     | This Period（区间）          | integer →`#,##0`             |
| Sales     | SLS Unit% | 分子：该 color 下`sum(product_qty)`；分母：全量 color 下 `sum(product_qty)`     | This Period（区间）          | percent_0dp →`#,##0%`        |
| Inventory | EOH Amt   | 该 color 下`sum(msrp_inv_amt)`                                                    | This Period 最后一天（时点） | currency → 币种符号 +`#,##0` |
| Inventory | EOH Amt%  | 分子：该 color 下`sum(msrp_inv_amt)`；分母：全量 color 下 `sum(msrp_inv_amt)`   | This Period 最后一天（时点） | percent_0dp →`#,##0%`        |
| Inventory | EOH Unit  | 该 color 下`sum(inv_qty)`                                                   | This Period 最后一天（时点） | integer →`#,##0`             |
| Inventory | EOH Unit% | 分子：该 color 下`sum(inv_qty)`；分母：全量 color 下 `sum(inv_qty)` | This Period 最后一天（时点） | percent_0dp →`#,##0%`        |

> **LP 基线商品维度**：LP SLS Amt / LP SLS Amt% 按 product_type 上年同季取数（切片器选中值 → product_type_prev），分母仍为全量 color；This 侧指标与 Top10 排名不变，详见 §3.6。
>
> **空值显示**：页面各指标列均绑定 Display 度量（文本），空值在 Display 层按列格式显示固定文本——金额列显示 币种符号 & 0，百分比列显示 0%（不带小数位），数量列显示 0，bp 列显示 0bp；负数四舍五入后不带负号时在文本前补负号。Value 层保持返回空（不补 0），视觉级筛选「金额 Value 不为空」与 Rank 筛选依赖空值排除无数据行；表格数值列（Rank）与文本列混合，不挂「空值变 0」计算组（见 §7.3）。

### 1.4 时间口径

| 口径                     | 时间范围                                                                                                                          | 适用指标                               |
| ------------------------ | --------------------------------------------------------------------------------------------------------------------------------- | -------------------------------------- |
| This Period（区间类）    | dt ∈ [Slicer_Time_Frame_Min_This[TimeFrame_Min], Slicer_Time_Frame_Max_This[TimeFrame_Max]]                                      | SLS 系列全部指标、Sales Top10 排序     |
| Last Period（区间类）    | dt ∈ [Slicer_Time_Frame_Max_Last[TimeFrame_Min], Slicer_Time_Frame_Max_Last[TimeFrame_Max]]                                      | LP SLS Amt / LP SLS Amt% 中间值，供 SLS Amt vs LP / SLS Amt% vs LP 派生 |
| End Period（期末时点类） | end period 范围 [Slicer_Time_Frame_Max_This[TimeFrame_Min], Slicer_Time_Frame_Max_This[TimeFrame_Max]] 内**最后一个快照日** | EOH 系列全部指标、Inventory Top10 排序 |

说明：

- 期末时点口径实现为「end period 范围内最后一个有数据的快照日」：口径定义为 this period 最后一天（TimeFrame_Max），快照缺数时自动回退到范围内最近一天，避免整段空值
- 快照表按日存储，期末时点**只取单日**，对 end period 整段区间求和会把库存重复计数
- **Last Period 区间来源**：直接读取 `Slicer_Time_Frame_Max_Last` 表（不含对应的 Min_Last 表）的 `TimeFrame_Min` / `TimeFrame_Max` 两列作为 LP 区间上下界，与 Slicer_Time_Frame_Max_This 同构——Last Period 的 min/max 由日历维度自关联预存（见 §2 现状分析）
- **LP 商品维度映射**：Last Period 的聚合按 product_type 上年同季过滤（`product_type_prev IN` 切片器选中值），与时间范围筛选独立；This 侧不变（见 §3.6）

### 1.5 币种口径

- SLS Amt / EOH Amt 为 currency 类指标：货币符号由币种切片器（Slicer_Currency_Selection）决定，千分位整数
- 数据底表金额仅存储 RMB：选择 USD 时按 `Currency_ExchangeRate`（动态取自数仓 dim_t00_currency 表 USD→CNY 最新有效汇率）换算。**Value 层完成汇率换算**（输出当前币种金额 = 原始 RMB 值 ÷ 汇率），**Display 层仅拼接币种符号**；RMB 时汇率为 1，换算前后值相同
- 占比类（Amt% / Unit%）与数量类（Unit）不涉及币种换算：占比分子分母同币种，换算与否比值不变；SLS Amt vs LP 直接复用两期金额度量（均已换算当前币种，同一汇率约掉等价原始 RMB 比值）

---

## 2. 现状分析

- 数据底表 `s02_trade_sku_data_d`（SKU 粒度交易表，dt 日粒度）：net_sales_amt 为 Power Query 取数时新增列（`ROUND(product_qty * sales_price, 6) AS net_sales_amt`），业务已确认；数量口径字段为 product_qty（商品购买数量，即净销售数量口径——net_sales_amt 由 product_qty × sales_price 行级计算而来，二者同源）；维度含 dt、platform、shop_name、division、color_name 及其余商品维度
- 数据底表 `s02_inventory_stock_sales_detail_d`（库存+销售+补货 SKU 模型表，dt 日快照）：msrp_inv_amt（吊牌库存金额）为期末库存金额口径字段；inv_qty（库存数量）为期末库存数量口径字段；维度含 dt、division、color_name 等；**无 platform / shop_name 字段**（渠道筛选不影响库存侧指标，口径限制见注意事项 1）
- 模型关系：日期筛选器（Slicer_Time_Frame_Min_This / Max_This）为断开维度，时间范围在 DAX 中显式筛选，不依赖模型关系传递；Platform（Slicer_Platform_Selection）、Store Name（Slicer_Store_Name）、Division（Slicer_Division）与两张事实表一对多关联，筛选自动传递，DAX 无需显式处理；Slicer_Currency_Selection 为断开维度，币种符号与汇率经 SELECTEDVALUE 读取
- 字段名已逐一核对数据字典与取数 SQL（两表日期字段统一为 dt，date 类型）
- **SLS Unit% 分母口径修正记录**：口径文档原文分母为 `sum(sales_qty)`，该字段在 s02_trade_sku_data_d 数据字典与 Power Query 取数 SQL 中均不存在（取数仅新增 net_sales_amt 一列），经业务确认修正为 `sum(product_qty)`——与分子同字段，全部 color 占比加总 = 100%（2026-10-15 业务确认）

---

## 3. 方案设计

### 3.1 度量值分层

```
Color Rank（视觉级筛选 + 行排序依据）
←  Top10 color 排名（Sales 按 This Period 区间净销售、Inventory 按 This Period 期末库存金额，金额降序 + 名称字母序决胜）
↓
Value（口径计算，保留小数原值）
←  分子 / 分母时间范围显式筛选；占比分母 REMOVEFILTERS(color_name) 上卷至全量
←  金额类 Value 层完成币种汇率换算（原始 RMB ÷ Currency_ExchangeRate）
←  LP 中间值（LP SLS Amt / LP SLS Amt%）时间范围替换为 Last Period，用于 vs LP 派生
←  LP 侧：REMOVEFILTERS('Slicer_Product_Type') + product_type_prev IN 切片器选中值
←  SLS Amt vs LP = DIVIDE([SLS Amt Value], [LP SLS Amt Value]) − 1（直接复用两期金额度量，同一汇率约掉）
←  SLS Amt% vs LP = this_pct − LP_pct（差值，bp 原始小数）
↓
Display（格式化显示；页面各指标列均绑定本层）
←  currency: 币种符号 & FORMAT(#,##0)；integer: FORMAT(#,##0)；percent_0dp: FORMAT(#,##0%)
←  integer_bp: FORMAT(__Value * 10000, "#,##0") & "bp"（负值自带负号，零值 0bp）
←  空值按列格式显示固定文本：金额 → 币种符号 & 0；百分比 → 0%；整数 → 0；bp → 0bp（Value 层保持返回空）
←  极小负值：负数四舍五入后不带负号时在文本前补负号
```

### 3.2 Top10 行筛选机制

每个表格视觉对象配置两条视觉级筛选器：

| 筛选器                        | 条件               | 作用                                                                           |
| ----------------------------- | ------------------ | ------------------------------------------------------------------------------ |
| Top Color Sales Color Rank    | 介于 1 与 10（含） | 仅显示排名前 10 的 color 行（名次唯一，恰好 10 行）                            |
| Top Color Sales SLS Amt Value | 不为空             | 仅显示 This Period 有销售数据的 color（Rank 对当期无金额行返回 BLANK，双保险） |

（Inventory 表格对应使用 Top Color Inventory Color Rank 与 Top Color Inventory EOH Amt Value）

机制说明：

- 视觉级筛选器对 Rank 的取值发生在筛选生效前（真实排名），行按真实名次保留
- Rank 度量对空白 / 空字符 / 当期无金额的 color 返回 BLANK；数值筛选器「介于 1 与 10」对 BLANK 判定为不在区间内（BLANK 视为 0），此类行被排除——**不可仅配置「小于或等于 10」**，BLANK 会被放行
- 视觉级 Rank 筛选器落地为 color_name 单列筛选，会被占比分母的 `REMOVEFILTERS(color_name)` 一并移除，分母不受 Top10 行筛选影响（占比始终按全量口径）

### 3.3 占比口径分母层级

分母 = 全量 color 汇总（该 color 占 total 的比例）：分母计算中 `REMOVEFILTERS(color_name)` 移除 color 行筛选与视觉级 Top10 筛选落地的列筛选，保留外部切片器（Platform / Store Name / Division）筛选，分母与分子处于同一时间范围。

- 分母覆盖全部 color（含 Top10 之外颜色的金额，亦含空白 color_name 记录的金额）：Top10 行的 Amt% / Unit% 加总小于 100%
- 金额类分子分母均为原始 RMB 聚合（不经汇率换算），占比不受币种选择影响

**LP 商品维度按 product_type 上年同季**：LP SLS Amt 与 LP SLS Amt% 的分子、分母在各自 CALCULATE 内移除 `Slicer_Product_Type`，再以 `product_type_prev IN` 切片器选中值过滤；分母仍为全量 color（prev 选中值下的全量）。行维度为 color_name，product_type 不上行，事实表列上不存在行级筛选，因此只需移除切片器一层（见 §3.6）。

### 3.4 度量值命名与组织

- 命名规则：模块前缀 `Top Color` + 视图（Sales / Inventory）+ 指标名 + 层次后缀（Rank / Value / Display）
- Display Folder：`Top Color Sales Performance\Rank`、`Top Color Sales Performance\Base Metrics`、`Top Color Sales Performance\Formatting`
- 度量值统一存放于 `_Measures` 隐藏表（与看板既有组织方式一致）

### 3.5 行排序机制

表格行按主指标降序排列（金额相同的 color 按 color_name 字母序分先后）：

- Sales 表格：按 Color Rank 升序（行序 = 当期净销售金额降序 + color_name 字母序决胜）
- Inventory 表格：按 Color Rank 升序（行序 = 期末库存金额降序 + color_name 字母序决胜）

实现方式：将对应 Rank 度量拖入表格值区域（置于最后一列并收窄列宽），点击该列标题按升序排序。Rank 名次严格唯一连续（金额降序 + 名称字母序决胜，与 Top10 筛选同一排序口径），升序行序与主指标降序完全一致、金额并列行序确定；主指标 Display 为文本（含币种符号）无法直接作数值排序依据，Value 为当前币种金额（金额完全相等的行序以表格呈现为准），确定性均不如 Rank 升序（见注意事项 5、9）。

### 3.6 LP 基线的 product_type 上年同季映射

LP 类指标（LP SLS Amt / LP SLS Amt%）的商品维度基线改为 product_type 上年同季：选中值在 CALCULATE 之外捕获，LP 分子与分母均移除 `Slicer_Product_Type` 后按 `product_type_prev IN 选中值` 过滤。

| 项目 | 处理 |
| --- | --- |
| 筛选来源 | 行维度为 color_name（不含 product_type），事实表 `product_type` 只受全局切片器经 1:N 传导的单一筛选 |
| 选中值 | `VALUES('Slicer_Product_Type'[product_type])` 在所有 CALCULATE 之外捕获；未选（全选）= 全表值，与全选行为一致 |
| 分子 | 当前行 color 的 Last Period 金额，按 prev 选中值过滤 |
| 分母 | 全量 color（`REMOVEFILTERS(color_name)`），按 prev 选中值过滤 |
| 边界 | 切片器未选（全选）时 LP 只含 prev 落在切片器值域的行，属待业务确认事项 §3 范围 |

This 侧指标、Top10 排名与币种换算均不变。

---

## 4. 度量值实现

### 4.1 Top Color Sales Color Rank（Sales Top10 排名）

```dax
Top Color Sales Color Rank =
// ========================================
// 度量值: Top Color Sales Color Rank
// 中文名: Sales 表格 Color Top10 排名
// Display Folder: Top Color Sales Performance\Rank
// 用途: 计算当前行 color 按 This Period sum(net_sales_amt) 的降序排名，
//       用于 Sales 表格视觉级筛选器固定 Top10 color 并作为行排序依据
// 依赖: Slicer_Time_Frame_Min_This[TimeFrame_Min] / Slicer_Time_Frame_Max_This[TimeFrame_Max]
// 口径: date + Platform + Store Name + Division 筛选组合下，按 color 粒度
//       This Period sum(net_sales_amt) 降序排名
// 排名语义: 金额降序为第一序，金额相同的 color 按 color_name 字母序升序决胜，
//       名次严格连续唯一（1、2、3、……）——名称决胜后不存在共享名次，
//       Top10 恒为 10 行、边界确定（见注意事项 5）
// 函数: RANK 窗口函数（Power BI Desktop 2022 年 9 月及以后版本可用）——
//       无 value 参数，当前行经 ORDERBY 中的 relation 列（color_name）与
//       relation 行匹配确定名次；DENSE 保证名次连续不跳号（元组唯一时
//       名次即排序位置）
// 说明: 排名基于 color 粒度金额（原始 RMB 聚合，不经币种换算——除以同一
//       正汇率不改变相对顺序）；relation 为 ALL(color_name)——移除 color
//       列全部筛选（含视觉级筛选器落地筛选），保留外部切片器筛选；ORDERBY
//       表达式在 relation 每行的行上下文中评估（上下文转换以候选 color
//       覆盖当前行 color 筛选，与候选金额同口径）
// 空白/空字符与无金额排除: color_name 存在 NULL 与空字符时，视觉级筛选器
//       无法排除空字符行（空字符非 BLANK、可能金额最大占据排名 1），必须在
//       relation 内部用 LEN(TRIM()) > 0 排除；当期无销售金额的候选同样排除
//       （不占名次，避免其排序位置使有效 color 名次整体偏移导致区间筛选
//       误排，见注意事项 15）；当前行为空白 / 无金额时返回 BLANK 被筛选器
//       排除（relation 无匹配行 + 外层 IF 显式拦截，双保险）
// ========================================

// ── This Period 时间区间 ──
VAR __PeriodMin = SELECTEDVALUE(Slicer_Time_Frame_Min_This[TimeFrame_Min])
VAR __PeriodMax = SELECTEDVALUE(Slicer_Time_Frame_Max_This[TimeFrame_Max])

// ── 当前行 color（空白/空字符拦截的判定依据）──
VAR __CurrentColor = SELECTEDVALUE('s02_trade_sku_data_d'[color_name])

// ── 当前行 color 的 This Period 净销售金额（无金额行返回 BLANK 的拦截依据）──
VAR __CurrentColorAmt =
    CALCULATE(
        SUM('s02_trade_sku_data_d'[net_sales_amt]),
        's02_trade_sku_data_d'[dt] >= __PeriodMin,
        's02_trade_sku_data_d'[dt] <= __PeriodMax
    )

// ── 排名：RANK 窗口函数（金额降序 + color_name 字母序决胜，唯一名次）──
// relation：全部有效且当期有金额的 color 候选；
// ORDERBY：第一键金额降序（金额大 = 名次靠前），第二键 color_name 字母序
// 升序决胜（金额相同的 color 按名称分先后，名次相邻不并列）
RETURN
    IF(
        NOT ISBLANK(__CurrentColor) && LEN(TRIM(__CurrentColor)) > 0,
        IF(
            ISBLANK(__CurrentColorAmt),
            BLANK(),
            RANK(
                DENSE,
                FILTER(
                    ALL('s02_trade_sku_data_d'[color_name]),
                    NOT ISBLANK('s02_trade_sku_data_d'[color_name])
                        && LEN(TRIM('s02_trade_sku_data_d'[color_name])) > 0
                        && NOT ISBLANK(
                            CALCULATE(
                                SUM('s02_trade_sku_data_d'[net_sales_amt]),
                                's02_trade_sku_data_d'[dt] >= __PeriodMin,
                                's02_trade_sku_data_d'[dt] <= __PeriodMax
                            )
                        )
                ),
                ORDERBY(
                    CALCULATE(
                        SUM('s02_trade_sku_data_d'[net_sales_amt]),
                        's02_trade_sku_data_d'[dt] >= __PeriodMin,
                        's02_trade_sku_data_d'[dt] <= __PeriodMax
                    ), DESC,
                    's02_trade_sku_data_d'[color_name], ASC    // 金额相同按名称字母序决胜
                )
            )
        )
    )
```

### 4.2 Top Color Inventory Color Rank（Inventory Top10 排名）

```dax
Top Color Inventory Color Rank =
// ========================================
// 度量值: Top Color Inventory Color Rank
// 中文名: Inventory 表格 Color Top10 排名
// Display Folder: Top Color Sales Performance\Rank
// 用途: 计算当前行 color 按 This Period 最后一天 sum(msrp_inv_amt) 的降序排名，
//       用于 Inventory 表格视觉级筛选器固定 Top10 color 并作为行排序依据
// 依赖: Slicer_Time_Frame_Max_This[TimeFrame_Min] / [TimeFrame_Max]
// 口径: date + Division 筛选组合下，按 color 粒度 This Period 最后一天
//       sum(msrp_inv_amt) 降序排名（期末时点数）
// 排名语义: 金额降序 + color_name 字母序升序决胜，名次严格连续唯一
//       （同 Sales Rank，见注意事项 5）；排名用原始 RMB 金额聚合，不经币种换算
// 函数: RANK 窗口函数（机制同 Sales Rank，见注意事项 15）
// 说明: inv 表无 platform / shop_name 字段，排名不受渠道筛选影响（口径限制见
//       注意事项 1）；期末快照日经 REMOVEFILTERS(整表) 全表确定性取值；
//       relation 排除空白/空字符与快照日无库存金额的 color（不占名次），
//       当前行为空白 / 无金额时返回 BLANK 被筛选器排除（双保险）
// ========================================

// ── End Period 时间范围（期末时点类）──
VAR __EndPeriodMin = SELECTEDVALUE(Slicer_Time_Frame_Max_This[TimeFrame_Min])
VAR __EndPeriodMax = SELECTEDVALUE(Slicer_Time_Frame_Max_This[TimeFrame_Max])

// ── 期末日期：end period 最后一天 = Max_This 表 TimeFrame_Max（直接单日过滤）──
VAR __EndPeriodDate = SELECTEDVALUE(Slicer_Time_Frame_Max_This[TimeFrame_Max])

// ── 当前行 color（空白/空字符拦截的判定依据）──
VAR __CurrentColor = SELECTEDVALUE('s02_inventory_stock_sales_detail_d'[color_name])

// ── 当前行 color 的期末库存金额（无金额行返回 BLANK 的拦截依据）──
VAR __CurrentColorAmt =
    CALCULATE(
        SUM('s02_inventory_stock_sales_detail_d'[msrp_inv_amt]),
        's02_inventory_stock_sales_detail_d'[dt] = __EndPeriodDate
    )

// ── 排名：RANK 窗口函数（期末库存金额降序 + color_name 字母序决胜，唯一名次）──
RETURN
    IF(
        NOT ISBLANK(__CurrentColor) && LEN(TRIM(__CurrentColor)) > 0,
        IF(
            ISBLANK(__CurrentColorAmt),
            BLANK(),
            RANK(
                DENSE,
                FILTER(
                    ALL('s02_inventory_stock_sales_detail_d'[color_name]),
                    NOT ISBLANK('s02_inventory_stock_sales_detail_d'[color_name])
                        && LEN(TRIM('s02_inventory_stock_sales_detail_d'[color_name])) > 0
                        && NOT ISBLANK(
                            CALCULATE(
                                SUM('s02_inventory_stock_sales_detail_d'[msrp_inv_amt]),
                                's02_inventory_stock_sales_detail_d'[dt] = __EndPeriodDate
                            )
                        )
                ),
                ORDERBY(
                    CALCULATE(
                        SUM('s02_inventory_stock_sales_detail_d'[msrp_inv_amt]),
                        's02_inventory_stock_sales_detail_d'[dt] = __EndPeriodDate
                    ), DESC,
                    's02_inventory_stock_sales_detail_d'[color_name], ASC    // 金额相同按名称字母序决胜
                )
            )
        )
    )
```

### 4.3 Top Color Sales SLS Amt Value（当期净销售金额）

```dax
Top Color Sales SLS Amt Value =
// ========================================
// 度量值: Top Color Sales SLS Amt Value
// 中文名: 当期净销售金额
// Display Folder: Top Color Sales Performance\Base Metrics
// 用途: 该 color This Period 净销售金额（当前币种），用于表格展示排序依据与交叉验证
// 依赖: Slicer_Time_Frame_Min_This[TimeFrame_Min] / Slicer_Time_Frame_Max_This[TimeFrame_Max]
//       Slicer_Currency_Selection[Currency_ExchangeRate]
// 口径: 时间范围看 this period（区间汇总）；该 color 下 sum(net_sales_amt)
// 数据底表: s02_trade_sku_data_d
// 币种: 数据底表仅存 RMB，Value 层换算为当前币种金额（原始值 ÷ 汇率）；
//       RMB 汇率 = 1 时换算前后值相同；除以同一正汇率不改变 color 间相对大小（排序不受币种选择影响）
// ========================================

// ── This Period 时间区间 ──
VAR __PeriodMin = SELECTEDVALUE(Slicer_Time_Frame_Min_This[TimeFrame_Min])
VAR __PeriodMax = SELECTEDVALUE(Slicer_Time_Frame_Max_This[TimeFrame_Max])

// ── 币种汇率（RMB = 1；USD 动态取自数仓汇率表）──
VAR __ExchangeRate = SELECTEDVALUE(Slicer_Currency_Selection[Currency_ExchangeRate], 1)

// ── 该 color This Period 净销售金额（原始 RMB）──
VAR __BaseValue =
    CALCULATE(
        SUM('s02_trade_sku_data_d'[net_sales_amt]),
        's02_trade_sku_data_d'[dt] >= __PeriodMin,
        's02_trade_sku_data_d'[dt] <= __PeriodMax
    )

RETURN
    DIVIDE(__BaseValue, __ExchangeRate)   // BLANK ÷ 汇率 = BLANK（当期无销售数据行返回空）
```

### 4.4 Top Color Sales SLS Amt% Value（当期销售金额占比）

```dax
Top Color Sales SLS Amt% Value =
// ========================================
// 度量值: Top Color Sales SLS Amt% Value
// 中文名: 当期销售金额占比
// Display Folder: Top Color Sales Performance\Base Metrics
// 用途: 该 color 占 total 的销售金额比例（This Period 区间）
// 依赖: Slicer_Time_Frame_Min_This[TimeFrame_Min] / Slicer_Time_Frame_Max_This[TimeFrame_Max]
// 口径: 分子：该 color 下 sum(net_sales_amt)；分母：全量 color 下 sum(net_sales_amt)
// 数据底表: s02_trade_sku_data_d
// 说明: 分母为全量 color 汇总（含 Top10 之外颜色的金额）——Top10 行占比加总小于 100%，
//       占比基数不随 Top10 行筛选变化；视觉级 Rank 筛选落地为 color_name 单列筛选，
//       被分母 REMOVEFILTERS(color_name) 一并移除，分母不受行筛选影响；
//       拓展为 Top10 color 集合分母的修改方式见 §9
// ========================================

// ── This Period 时间区间 ──
VAR __PeriodMin = SELECTEDVALUE(Slicer_Time_Frame_Min_This[TimeFrame_Min])
VAR __PeriodMax = SELECTEDVALUE(Slicer_Time_Frame_Max_This[TimeFrame_Max])

// ── 分子：当前行 color This Period 净销售金额（原始 RMB）──
VAR __Numerator =
    CALCULATE(
        SUM('s02_trade_sku_data_d'[net_sales_amt]),
        's02_trade_sku_data_d'[dt] >= __PeriodMin,
        's02_trade_sku_data_d'[dt] <= __PeriodMax
    )

// ── 分母：全量 color This Period 净销售金额 ──
// REMOVEFILTERS(color_name) 移除 color 行筛选与视觉级 Top10 筛选落地筛选，
// 保留 Platform / Store Name / Division 外部切片器筛选
VAR __Denominator =
    CALCULATE(
        SUM('s02_trade_sku_data_d'[net_sales_amt]),
        REMOVEFILTERS('s02_trade_sku_data_d'[color_name]),
        's02_trade_sku_data_d'[dt] >= __PeriodMin,
        's02_trade_sku_data_d'[dt] <= __PeriodMax
    )

RETURN
    DIVIDE(__Numerator, __Denominator)
```

### 4.5 Top Color Sales SLS Unit Value（当期净销售数量）

```dax
Top Color Sales SLS Unit Value =
// ========================================
// 度量值: Top Color Sales SLS Unit Value
// 中文名: 当期净销售数量
// Display Folder: Top Color Sales Performance\Base Metrics
// 用途: 该 color This Period 净销售数量
// 依赖: Slicer_Time_Frame_Min_This[TimeFrame_Min] / Slicer_Time_Frame_Max_This[TimeFrame_Max]
// 口径: 时间范围看 this period；该 color 下 sum(product_qty)
// 数据底表: s02_trade_sku_data_d
// 说明: product_qty 为净销售数量口径字段（net_sales_amt = product_qty × sales_price 行级
//       计算而来，二者同源）；数量类不涉及币种换算
// ========================================

// ── This Period 时间区间 ──
VAR __PeriodMin = SELECTEDVALUE(Slicer_Time_Frame_Min_This[TimeFrame_Min])
VAR __PeriodMax = SELECTEDVALUE(Slicer_Time_Frame_Max_This[TimeFrame_Max])

RETURN
    CALCULATE(
        SUM('s02_trade_sku_data_d'[product_qty]),
        's02_trade_sku_data_d'[dt] >= __PeriodMin,
        's02_trade_sku_data_d'[dt] <= __PeriodMax
    )
```

### 4.6 Top Color Sales SLS Unit% Value（当期净销售数量占比）

```dax
Top Color Sales SLS Unit% Value =
// ========================================
// 度量值: Top Color Sales SLS Unit% Value
// 中文名: 当期净销售数量占比
// Display Folder: Top Color Sales Performance\Base Metrics
// 用途: 该 color 占 total 的净销售数量比例（This Period 区间）
// 依赖: Slicer_Time_Frame_Min_This[TimeFrame_Min] / Slicer_Time_Frame_Max_This[TimeFrame_Max]
// 口径: 分子：该 color 下 sum(product_qty)；分母：全量 color 下 sum(product_qty)
// 数据底表: s02_trade_sku_data_d
// 口径修正: 口径文档原文分母为 sum(sales_qty)，该字段在数据字典与取数 SQL 中均不存在，
//       经业务确认修正为 sum(product_qty)（与分子同字段，全部 color 占比加总 = 100%，
//       2026-10-15 确认）
// 说明: 分母为全量 color 汇总（含 Top10 之外颜色的数量），机制同 SLS Amt% Value
// ========================================

// ── This Period 时间区间 ──
VAR __PeriodMin = SELECTEDVALUE(Slicer_Time_Frame_Min_This[TimeFrame_Min])
VAR __PeriodMax = SELECTEDVALUE(Slicer_Time_Frame_Max_This[TimeFrame_Max])

// ── 分子：当前行 color This Period 净销售数量 ──
VAR __Numerator =
    CALCULATE(
        SUM('s02_trade_sku_data_d'[product_qty]),
        's02_trade_sku_data_d'[dt] >= __PeriodMin,
        's02_trade_sku_data_d'[dt] <= __PeriodMax
    )

// ── 分母：全量 color This Period 净销售数量 ──
// REMOVEFILTERS(color_name) 上卷至全量，保留外部切片器筛选
VAR __Denominator =
    CALCULATE(
        SUM('s02_trade_sku_data_d'[product_qty]),
        REMOVEFILTERS('s02_trade_sku_data_d'[color_name]),
        's02_trade_sku_data_d'[dt] >= __PeriodMin,
        's02_trade_sku_data_d'[dt] <= __PeriodMax
    )

RETURN
    DIVIDE(__Numerator, __Denominator)
```

### 4.7 Top Color Inventory EOH Amt Value（当期期末库存金额）

```dax
Top Color Inventory EOH Amt Value =
// ========================================
// 度量值: Top Color Inventory EOH Amt Value
// 中文名: 当期期末库存金额（当前币种）
// Display Folder: Top Color Sales Performance\Base Metrics
// 用途: 该 color This Period 最后一天期末库存金额（时点数），用于表格展示排序依据与交叉验证
// 依赖: Slicer_Time_Frame_Max_This[TimeFrame_Min] / [TimeFrame_Max]
//       Slicer_Currency_Selection[Currency_ExchangeRate]
// 口径: 时间范围看 this period 最后一天；该 color 下 sum(msrp_inv_amt)
// 数据底表: s02_inventory_stock_sales_detail_d
// 币种: 数据底表仅存 RMB，Value 层换算为当前币种金额（原始值 ÷ 汇率）；
//       排序不受币种选择影响（除以同一正汇率不改变 color 间相对大小）
// 说明: inv 表无 platform / shop_name 字段，不受渠道筛选影响（口径限制见注意事项 1）
// ========================================

// ── End Period 时间范围（期末时点类）──
VAR __EndPeriodMin = SELECTEDVALUE(Slicer_Time_Frame_Max_This[TimeFrame_Min])
VAR __EndPeriodMax = SELECTEDVALUE(Slicer_Time_Frame_Max_This[TimeFrame_Max])

// ── 期末日期：end period 最后一天 = Max_This 表 TimeFrame_Max（直接单日过滤）──
VAR __EndPeriodDate = SELECTEDVALUE(Slicer_Time_Frame_Max_This[TimeFrame_Max])

// ── 币种汇率（RMB = 1；USD 动态取自数仓汇率表）──
VAR __ExchangeRate = SELECTEDVALUE(Slicer_Currency_Selection[Currency_ExchangeRate], 1)

// ── 该 color 期末库存金额（原始 RMB，期末快照日单日值）──
VAR __BaseValue =
    CALCULATE(
        SUM('s02_inventory_stock_sales_detail_d'[msrp_inv_amt]),
        's02_inventory_stock_sales_detail_d'[dt] = __EndPeriodDate
    )

RETURN
    DIVIDE(__BaseValue, __ExchangeRate)   // BLANK ÷ 汇率 = BLANK（快照日无库存数据行返回空）
```

### 4.8 Top Color Inventory EOH Amt% Value（当期期末库存金额占比）

```dax
Top Color Inventory EOH Amt% Value =
// ========================================
// 度量值: Top Color Inventory EOH Amt% Value
// 中文名: 当期期末库存金额占比
// Display Folder: Top Color Sales Performance\Base Metrics
// 用途: 该 color 占 total 的期末库存金额比例（时点数）
// 依赖: Slicer_Time_Frame_Max_This[TimeFrame_Min] / [TimeFrame_Max]
// 口径: 分子：该 color 下 sum(msrp_inv_amt)；分母：全量 color 下 sum(msrp_inv_amt)；
//       时间范围看 this period 最后一天（实现为 end period 范围内最后一个快照日）
// 数据底表: s02_inventory_stock_sales_detail_d
// 说明: 分母为全量 color 汇总（含 Top10 之外颜色的金额）；分子分母均为原始 RMB 聚合，
//       占比不受币种选择影响；inv 表无渠道字段，指标不受渠道筛选影响（见注意事项 1）；
//       拓展为 Top10 color 集合分母的修改方式见 §9
// ========================================

// ── End Period 时间范围（期末时点类）──
VAR __EndPeriodMin = SELECTEDVALUE(Slicer_Time_Frame_Max_This[TimeFrame_Min])
VAR __EndPeriodMax = SELECTEDVALUE(Slicer_Time_Frame_Max_This[TimeFrame_Max])

// ── 期末日期：end period 最后一天 = Max_This 表 TimeFrame_Max（直接单日过滤）──
VAR __EndPeriodDate = SELECTEDVALUE(Slicer_Time_Frame_Max_This[TimeFrame_Max])

// ── 分子：当前行 color 期末库存金额（期末快照日单日值）──
VAR __Numerator =
    CALCULATE(
        SUM('s02_inventory_stock_sales_detail_d'[msrp_inv_amt]),
        's02_inventory_stock_sales_detail_d'[dt] = __EndPeriodDate
    )

// ── 分母：全量 color 期末库存金额 ──
// REMOVEFILTERS(color_name) 移除 color 行筛选与视觉级 Top10 筛选落地筛选，保留 Division 外部筛选
VAR __Denominator =
    CALCULATE(
        SUM('s02_inventory_stock_sales_detail_d'[msrp_inv_amt]),
        REMOVEFILTERS('s02_inventory_stock_sales_detail_d'[color_name]),
        's02_inventory_stock_sales_detail_d'[dt] = __EndPeriodDate
    )

RETURN
    DIVIDE(__Numerator, __Denominator)
```

### 4.9 Top Color Inventory EOH Unit Value（当期期末库存数量）

```dax
Top Color Inventory EOH Unit Value =
// ========================================
// 度量值: Top Color Inventory EOH Unit Value
// 中文名: 当期期末库存数量
// Display Folder: Top Color Sales Performance\Base Metrics
// 用途: 该 color This Period 最后一天期末库存数量（时点数）
// 依赖: Slicer_Time_Frame_Max_This[TimeFrame_Min] / [TimeFrame_Max]
// 口径: 时间范围看 this period 最后一天；该 color 下 sum(inv_qty)
// 数据底表: s02_inventory_stock_sales_detail_d
// 说明: inv_qty 为库存数量口径字段；数量类不涉及币种换算；
//       inv 表无渠道字段，指标不受渠道筛选影响（见注意事项 1）
// ========================================

// ── End Period 时间范围（期末时点类）──
VAR __EndPeriodMin = SELECTEDVALUE(Slicer_Time_Frame_Max_This[TimeFrame_Min])
VAR __EndPeriodMax = SELECTEDVALUE(Slicer_Time_Frame_Max_This[TimeFrame_Max])

// ── 期末日期：end period 最后一天 = Max_This 表 TimeFrame_Max（直接单日过滤）──
VAR __EndPeriodDate = SELECTEDVALUE(Slicer_Time_Frame_Max_This[TimeFrame_Max])

RETURN
    CALCULATE(
        SUM('s02_inventory_stock_sales_detail_d'[inv_qty]),
        's02_inventory_stock_sales_detail_d'[dt] = __EndPeriodDate
    )
```

### 4.10 Top Color Inventory EOH Unit% Value（当期期末库存数量占比）

```dax
Top Color Inventory EOH Unit% Value =
// ========================================
// 度量值: Top Color Inventory EOH Unit% Value
// 中文名: 当期期末库存数量占比
// Display Folder: Top Color Sales Performance\Base Metrics
// 用途: 该 color 占 total 的期末库存数量比例（时点数）
// 依赖: Slicer_Time_Frame_Max_This[TimeFrame_Min] / [TimeFrame_Max]
// 口径: 分子：该 color 下 sum(inv_qty)；分母：全量 color 下 sum(inv_qty)；
//       时间范围看 this period 最后一天（实现为 end period 范围内最后一个快照日）
// 数据底表: s02_inventory_stock_sales_detail_d
// 说明: 分母为全量 color 汇总（含 Top10 之外颜色的数量），机制同 EOH Amt% Value；
//       inv 表无渠道字段，指标不受渠道筛选影响（见注意事项 1）
// ========================================

// ── End Period 时间范围（期末时点类）──
VAR __EndPeriodMin = SELECTEDVALUE(Slicer_Time_Frame_Max_This[TimeFrame_Min])
VAR __EndPeriodMax = SELECTEDVALUE(Slicer_Time_Frame_Max_This[TimeFrame_Max])

// ── 期末日期：end period 最后一天 = Max_This 表 TimeFrame_Max（直接单日过滤）──
VAR __EndPeriodDate = SELECTEDVALUE(Slicer_Time_Frame_Max_This[TimeFrame_Max])

// ── 分子：当前行 color 期末库存数量（期末快照日单日值）──
VAR __Numerator =
    CALCULATE(
        SUM('s02_inventory_stock_sales_detail_d'[inv_qty]),
        's02_inventory_stock_sales_detail_d'[dt] = __EndPeriodDate
    )

// ── 分母：全量 color 期末库存数量 ──
// REMOVEFILTERS(color_name) 上卷至全量，保留 Division 外部筛选
VAR __Denominator =
    CALCULATE(
        SUM('s02_inventory_stock_sales_detail_d'[inv_qty]),
        REMOVEFILTERS('s02_inventory_stock_sales_detail_d'[color_name]),
        's02_inventory_stock_sales_detail_d'[dt] = __EndPeriodDate
    )

RETURN
    DIVIDE(__Numerator, __Denominator)
```

### 4.11 Top Color Sales LP SLS Amt Value（Last Period 净销售金额，当前币种）

```dax
Top Color Sales LP SLS Amt Value =
// ========================================
// 度量值: Top Color Sales LP SLS Amt Value
// 中文名: Last Period 净销售金额（当前币种）
// Display Folder: Top Color Sales Performance\Base Metrics
// 用途: 该 color Last Period 净销售金额（当前币种，与 SLS Amt Value 结构对齐），
//       供 SLS Amt vs LP 派生引用；不直接进视觉对象（中间值）
// 依赖: Slicer_Time_Frame_Max_Last[TimeFrame_Min] / [TimeFrame_Max]
//       Slicer_Currency_Selection[Currency_ExchangeRate]
// 口径: 时间范围看 Last Period 区间；该 color 下 sum(net_sales_amt)
// 映射: LP 基线商品维度 = product_type 上年同季——移除 Slicer_Product_Type 后
//       按 product_type_prev IN 选中值过滤；This 侧不变
// 数据底表: s02_trade_sku_data_d
// 币种: Value 层换算（原始 RMB ÷ 汇率），与 SLS Amt Value 同构；
//       除以同一正汇率不改变 color 间相对大小，vs LP 比值不受币种影响
// ========================================

// ── Last Period 时间区间 ──
VAR __PeriodMin_LP = SELECTEDVALUE(Slicer_Time_Frame_Max_Last[TimeFrame_Min])
VAR __PeriodMax_LP = SELECTEDVALUE(Slicer_Time_Frame_Max_Last[TimeFrame_Max])

// ── product_type 上年同季：必须在移除筛选【之前】捕获选中值 ──
VAR __SelectedPTSlicer = VALUES('Slicer_Product_Type'[product_type])
VAR __PrevFilterLP =
    FILTER(
        ALL('s02_trade_sku_data_d'[product_type_prev]),
        's02_trade_sku_data_d'[product_type_prev] IN __SelectedPTSlicer
    )

// ── 币种汇率（RMB = 1；USD 动态取自数仓汇率表）──
VAR __ExchangeRate = SELECTEDVALUE(Slicer_Currency_Selection[Currency_ExchangeRate], 1)

// ── 该 color Last Period 净销售金额（原始 RMB）──
VAR __BaseValue =
    CALCULATE(
        SUM('s02_trade_sku_data_d'[net_sales_amt]),
        REMOVEFILTERS('Slicer_Product_Type'),
        __PrevFilterLP,
        's02_trade_sku_data_d'[dt] >= __PeriodMin_LP,
        's02_trade_sku_data_d'[dt] <= __PeriodMax_LP
    )

RETURN
    DIVIDE(__BaseValue, __ExchangeRate)   // BLANK ÷ 汇率 = BLANK（LP 无销售数据行返回空）
```

### 4.12 Top Color Sales LP SLS Amt% Value（Last Period 销售金额占比）

```dax
Top Color Sales LP SLS Amt% Value =
// ========================================
// 度量值: Top Color Sales LP SLS Amt% Value
// 中文名: Last Period 销售金额占比
// Display Folder: Top Color Sales Performance\Base Metrics
// 用途: 该 color 占 total 的销售金额比例（Last Period 区间），供 SLS Amt% vs LP 派生引用；
//       不直接进视觉对象（中间值）
// 依赖: Slicer_Time_Frame_Max_Last[TimeFrame_Min] / [TimeFrame_Max]
// 口径: 分子：该 color 下 sum(net_sales_amt)（Last Period）；
//       分母：全量 color 下 sum(net_sales_amt)（Last Period，REMOVEFILTERS(color_name)）
// 映射: LP 基线商品维度 = product_type 上年同季——分子 / 分母均移除
//       Slicer_Product_Type 后按 product_type_prev IN 选中值过滤；This 侧不变
// 数据底表: s02_trade_sku_data_d
// 说明: 分母为全量 color 汇总（同 This Period 侧口径），占比不受币种选择影响
// ========================================

// ── Last Period 时间区间 ──
VAR __PeriodMin_LP = SELECTEDVALUE(Slicer_Time_Frame_Max_Last[TimeFrame_Min])
VAR __PeriodMax_LP = SELECTEDVALUE(Slicer_Time_Frame_Max_Last[TimeFrame_Max])

// ── product_type 上年同季：必须在移除筛选【之前】捕获选中值 ──
VAR __SelectedPTSlicer = VALUES('Slicer_Product_Type'[product_type])
VAR __PrevFilterLP =
    FILTER(
        ALL('s02_trade_sku_data_d'[product_type_prev]),
        's02_trade_sku_data_d'[product_type_prev] IN __SelectedPTSlicer
    )

// ── 分子：当前行 color Last Period 净销售金额（原始 RMB）──
VAR __Numerator =
    CALCULATE(
        SUM('s02_trade_sku_data_d'[net_sales_amt]),
        REMOVEFILTERS('Slicer_Product_Type'),
        __PrevFilterLP,
        's02_trade_sku_data_d'[dt] >= __PeriodMin_LP,
        's02_trade_sku_data_d'[dt] <= __PeriodMax_LP
    )

// ── 分母：全量 color Last Period 净销售金额 ──
VAR __Denominator =
    CALCULATE(
        SUM('s02_trade_sku_data_d'[net_sales_amt]),
        REMOVEFILTERS('s02_trade_sku_data_d'[color_name]),
        REMOVEFILTERS('Slicer_Product_Type'),
        __PrevFilterLP,
        's02_trade_sku_data_d'[dt] >= __PeriodMin_LP,
        's02_trade_sku_data_d'[dt] <= __PeriodMax_LP
    )

RETURN
    DIVIDE(__Numerator, __Denominator)
```

### 4.13 Top Color Sales SLS Amt vs LP Value（SLS Amt vs LP 变化率）

```dax
Top Color Sales SLS Amt vs LP Value =
// ========================================
// 度量值: Top Color Sales SLS Amt vs LP Value
// 中文名: SLS Amt vs LP（变化率）
// Display Folder: Top Color Sales Performance\Base Metrics
// 用途: 该 color This Period vs Last Period 净销售金额变化率
// 依赖: [Top Color Sales SLS Amt Value]（This 侧，当前币种）、
//       [Top Color Sales LP SLS Amt Value]（LP 侧，当前币种，与 This 同构）
// 口径: 直接复用两期金额度量，DIVIDE(this, lp) − 1；
//       分子分母均已换算当前币种（同一汇率约掉，比值等价原始 RMB 比值）
// 空值规则: 两侧任一侧 BLANK 或 LP 侧为 0 → DIVIDE 返回 BLANK（避免除零与失真变化率）
// ========================================
    VAR __ThisAmt = [Top Color Sales SLS Amt Value]
    VAR __LPAmt = [Top Color Sales LP SLS Amt Value]
    RETURN
        DIVIDE(__ThisAmt, __LPAmt) - 1
```

### 4.14 Top Color Sales SLS Amt vs LP Display（SLS Amt vs LP 变化率显示）

```dax
Top Color Sales SLS Amt vs LP Display =
// ========================================
// 度量值: Top Color Sales SLS Amt vs LP Display
// 中文名: SLS Amt vs LP 变化率显示
// Display Folder: Top Color Sales Performance\Formatting
// 用途: percent_0dp 格式化（百分比整数，不含正号）；页面 SLS Amt vs LP 列绑定本度量
// 依赖: [Top Color Sales SLS Amt vs LP Value]
// 数据格式: #,##0%（如 15% / -8%）
// 空值规则（两套写法二选一，见 RETURN；数值层 Value 保持返回 BLANK，不补 0）:
//   方案一（当前启用）: 空值直接显示 "0%"，计算得到的 0 同样显示 "0%"
//   方案二（停用）  : 空值显示 "-"
// 极小负值: 负数四舍五入后为 0 时 FORMAT 不输出负号，在文本前补负号（显示 -0%）
// ========================================
    VAR __RawValue = [Top Color Sales SLS Amt vs LP Value]
    VAR __IsEmpty = ISBLANK(__RawValue)
    VAR __Text = FORMAT(__RawValue, "#,##0%")
    VAR __SignedText =
        IF(
            ISNUMBER(__RawValue) && __RawValue < 0 && NOT CONTAINSSTRING(__Text, "-"),
            "-" & __Text,
            __Text
        )
RETURN
    // ── 方案一（启用）：空值显示 "0%" ──
    IF(
        __IsEmpty,
        "0%",
        __SignedText
    )
    // ── 方案二（停用）：空值显示 "-" ──
    // IF(
    //     __IsEmpty,
    //     "-",
    //     __SignedText
    // )
```

### 4.15 Top Color Sales SLS Amt% vs LP Value（SLS Amt% vs LP 占比差值）

```dax
Top Color Sales SLS Amt% vs LP Value =
// ========================================
// 度量值: Top Color Sales SLS Amt% vs LP Value
// 中文名: SLS Amt% vs LP（占比差值）
// Display Folder: Top Color Sales Performance\Base Metrics
// 用途: 该 color This Period 销售金额占比 − Last Period 销售金额占比（差值小数）
//       Display 层 ×10000 转 bp 展示，Value 层保留原始小数可复用
// 依赖: [Top Color Sales SLS Amt% Value], [Top Color Sales LP SLS Amt% Value]
// 口径: This Period 占比 − Last Period 占比；占比分子分母均为原始 RMB 聚合，差值不受币种影响
// 空值规则: 任一期占比为 BLANK 时返回 BLANK（避免单侧缺失产生失真差值）
// ========================================
    VAR __ThisPct = [Top Color Sales SLS Amt% Value]
    VAR __LPPct = [Top Color Sales LP SLS Amt% Value]
    RETURN
        IF(
            ISBLANK(__ThisPct) || ISBLANK(__LPPct),
            BLANK(),
            __ThisPct - __LPPct
        )
```

### 4.16 Top Color Sales SLS Amt% vs LP Display（SLS Amt% vs LP 占比差值显示，bp）

```dax
Top Color Sales SLS Amt% vs LP Display =
// ========================================
// 度量值: Top Color Sales SLS Amt% vs LP Display
// 中文名: SLS Amt% vs LP 占比差值显示
// Display Folder: Top Color Sales Performance\Formatting
// 用途: integer_bp 格式化（原始差值小数 ×10000 转 bp，千分位整数；负值自带负号，零值 0bp）
//       页面 SLS Amt% vs LP 列绑定本度量
// 空值规则（两套写法二选一，见 RETURN；数值层 Value 保持返回 BLANK，不补 0）:
//   方案一（当前启用）: 空值直接显示 "0bp"，计算得到的 0 同样显示 "0bp"
//   方案二（停用）  : 空值显示 "-"
// 极小负值: 负数 ×10000 四舍五入后为 0 时不输出负号，在文本前补负号（显示 -0bp）
// 依赖: [Top Color Sales SLS Amt% vs LP Value]
// 数据格式: FORMAT(__Value * 10000, "#,##0") & "bp"（如 26bp / -80bp / 0bp）
// ========================================
    VAR __RawValue = [Top Color Sales SLS Amt% vs LP Value]
    VAR __IsEmpty = ISBLANK(__RawValue)
    VAR __Text = FORMAT(__RawValue * 10000, "#,##0") & "bp"   // 负数自带负号，零值 0bp
    VAR __SignedText =
        IF(
            ISNUMBER(__RawValue) && __RawValue < 0 && NOT CONTAINSSTRING(__Text, "-"),
            "-" & __Text,
            __Text
        )
RETURN
    // ── 方案一（启用）：空值显示 "0bp" ──
    IF(
        __IsEmpty,
        "0bp",
        __SignedText
    )
    // ── 方案二（停用）：空值显示 "-" ──
    // IF(
    //     __IsEmpty,
    //     "-",
    //     __SignedText
    // )
```

### 4.17 Top Color Sales SLS Amt Display（当期净销售金额显示）

```dax
Top Color Sales SLS Amt Display =
// ========================================
// 度量值: Top Color Sales SLS Amt Display
// 中文名: 当期净销售金额显示
// Display Folder: Top Color Sales Performance\Formatting
// 用途: currency 格式化（币种符号 + 千分位整数，符号由币种切片器决定）；页面 SLS Amt 列绑定本度量
// 依赖: [Top Color Sales SLS Amt Value], Slicer_Currency_Selection[Currency_Symbol]
// 数据格式: 币种符号 & #,##0（如 ¥1,000 / $1,000）
// 空值规则（两套写法二选一，见 RETURN；数值层 Value 保持返回 BLANK，不补 0）:
//   方案一（当前启用）: 空值直接显示 币种符号 & "0"，计算得到的 0 同样显示 币种符号 & "0"
//   方案二（停用）  : 空值显示 "-"
// 极小负值: 负数四舍五入后为 0 时 FORMAT 不输出负号，在文本前补负号
// ========================================
    VAR __RawValue = [Top Color Sales SLS Amt Value]
    VAR __IsEmpty = ISBLANK(__RawValue)
    VAR __CurrencySymbol = SELECTEDVALUE(Slicer_Currency_Selection[Currency_Symbol], "¥")
    VAR __Text = __CurrencySymbol & FORMAT(__RawValue, "#,##0")
    VAR __SignedText =
        IF(
            ISNUMBER(__RawValue) && __RawValue < 0 && NOT CONTAINSSTRING(__Text, "-"),
            "-" & __Text,
            __Text
        )
RETURN
    // ── 方案一（启用）：空值显示 币种符号 & 0 ──
    IF(
        __IsEmpty,
        __CurrencySymbol & "0",
        __SignedText
    )
    // ── 方案二（停用）：空值显示 "-" ──
    // IF(
    //     __IsEmpty,
    //     "-",
    //     __SignedText
    // )
```

### 4.18 Top Color Sales SLS Amt% Display（当期销售金额占比显示）

```dax
Top Color Sales SLS Amt% Display =
// ========================================
// 度量值: Top Color Sales SLS Amt% Display
// 中文名: 当期销售金额占比显示
// Display Folder: Top Color Sales Performance\Formatting
// 用途: percent_0dp 格式化（百分比整数，不含正号）；页面 SLS Amt% 列绑定本度量
// 依赖: [Top Color Sales SLS Amt% Value]
// 数据格式: #,##0%（如 26%）
// 空值规则（两套写法二选一，见 RETURN；数值层 Value 保持返回 BLANK，不补 0）:
//   方案一（当前启用）: 空值直接显示 "0%"，计算得到的 0 同样显示 "0%"
//   方案二（停用）  : 空值显示 "-"
// 极小负值: 负数四舍五入后为 0 时 FORMAT 不输出负号，在文本前补负号（显示 -0%）
// ========================================
    VAR __RawValue = [Top Color Sales SLS Amt% Value]
    VAR __IsEmpty = ISBLANK(__RawValue)
    VAR __Text = FORMAT(__RawValue, "#,##0%")
    VAR __SignedText =
        IF(
            ISNUMBER(__RawValue) && __RawValue < 0 && NOT CONTAINSSTRING(__Text, "-"),
            "-" & __Text,
            __Text
        )
RETURN
    // ── 方案一（启用）：空值显示 "0%" ──
    IF(
        __IsEmpty,
        "0%",
        __SignedText
    )
    // ── 方案二（停用）：空值显示 "-" ──
    // IF(
    //     __IsEmpty,
    //     "-",
    //     __SignedText
    // )
```

### 4.19 Top Color Sales SLS Unit Display（当期净销售数量显示）

```dax
Top Color Sales SLS Unit Display =
// ========================================
// 度量值: Top Color Sales SLS Unit Display
// 中文名: 当期净销售数量显示
// Display Folder: Top Color Sales Performance\Formatting
// 用途: integer 格式化（整数千分位）；页面 SLS Unit 列绑定本度量
// 依赖: [Top Color Sales SLS Unit Value]
// 数据格式: #,##0（如 1,234）
// 空值规则（两套写法二选一，见 RETURN；数值层 Value 保持返回 BLANK，不补 0）:
//   方案一（当前启用）: 空值直接显示 "0"，计算得到的 0 同样显示 "0"
//   方案二（停用）  : 空值显示 "-"
// 极小负值: 负数四舍五入后为 0 时 FORMAT 不输出负号，在文本前补负号（显示 -0）
// ========================================
    VAR __RawValue = [Top Color Sales SLS Unit Value]
    VAR __IsEmpty = ISBLANK(__RawValue)
    VAR __Text = FORMAT(__RawValue, "#,##0")
    VAR __SignedText =
        IF(
            ISNUMBER(__RawValue) && __RawValue < 0 && NOT CONTAINSSTRING(__Text, "-"),
            "-" & __Text,
            __Text
        )
RETURN
    // ── 方案一（启用）：空值显示 "0" ──
    IF(
        __IsEmpty,
        "0",
        __SignedText
    )
    // ── 方案二（停用）：空值显示 "-" ──
    // IF(
    //     __IsEmpty,
    //     "-",
    //     __SignedText
    // )
```

### 4.20 Top Color Sales SLS Unit% Display（当期净销售数量占比显示）

```dax
Top Color Sales SLS Unit% Display =
// ========================================
// 度量值: Top Color Sales SLS Unit% Display
// 中文名: 当期净销售数量占比显示
// Display Folder: Top Color Sales Performance\Formatting
// 用途: percent_0dp 格式化（百分比整数，不含正号）；页面 SLS Unit% 列绑定本度量
// 依赖: [Top Color Sales SLS Unit% Value]
// 数据格式: #,##0%（如 26%）
// 空值规则（两套写法二选一，见 RETURN；数值层 Value 保持返回 BLANK，不补 0）:
//   方案一（当前启用）: 空值直接显示 "0%"，计算得到的 0 同样显示 "0%"
//   方案二（停用）  : 空值显示 "-"
// 极小负值: 负数四舍五入后为 0 时 FORMAT 不输出负号，在文本前补负号（显示 -0%）
// ========================================
    VAR __RawValue = [Top Color Sales SLS Unit% Value]
    VAR __IsEmpty = ISBLANK(__RawValue)
    VAR __Text = FORMAT(__RawValue, "#,##0%")
    VAR __SignedText =
        IF(
            ISNUMBER(__RawValue) && __RawValue < 0 && NOT CONTAINSSTRING(__Text, "-"),
            "-" & __Text,
            __Text
        )
RETURN
    // ── 方案一（启用）：空值显示 "0%" ──
    IF(
        __IsEmpty,
        "0%",
        __SignedText
    )
    // ── 方案二（停用）：空值显示 "-" ──
    // IF(
    //     __IsEmpty,
    //     "-",
    //     __SignedText
    // )
```

### 4.21 Top Color Inventory EOH Amt Display（当期期末库存金额显示）

```dax
Top Color Inventory EOH Amt Display =
// ========================================
// 度量值: Top Color Inventory EOH Amt Display
// 中文名: 当期期末库存金额显示
// Display Folder: Top Color Sales Performance\Formatting
// 用途: currency 格式化（币种符号 + 千分位整数，符号由币种切片器决定）；页面 EOH Amt 列绑定本度量
// 依赖: [Top Color Inventory EOH Amt Value], Slicer_Currency_Selection[Currency_Symbol]
// 数据格式: 币种符号 & #,##0（如 ¥3,160 / $3,160）
// 空值规则（两套写法二选一，见 RETURN；数值层 Value 保持返回 BLANK，不补 0）:
//   方案一（当前启用）: 空值直接显示 币种符号 & "0"，计算得到的 0 同样显示 币种符号 & "0"
//   方案二（停用）  : 空值显示 "-"
// 极小负值: 负数四舍五入后为 0 时 FORMAT 不输出负号，在文本前补负号
// ========================================
    VAR __RawValue = [Top Color Inventory EOH Amt Value]
    VAR __IsEmpty = ISBLANK(__RawValue)
    VAR __CurrencySymbol = SELECTEDVALUE(Slicer_Currency_Selection[Currency_Symbol], "¥")
    VAR __Text = __CurrencySymbol & FORMAT(__RawValue, "#,##0")
    VAR __SignedText =
        IF(
            ISNUMBER(__RawValue) && __RawValue < 0 && NOT CONTAINSSTRING(__Text, "-"),
            "-" & __Text,
            __Text
        )
RETURN
    // ── 方案一（启用）：空值显示 币种符号 & 0 ──
    IF(
        __IsEmpty,
        __CurrencySymbol & "0",
        __SignedText
    )
    // ── 方案二（停用）：空值显示 "-" ──
    // IF(
    //     __IsEmpty,
    //     "-",
    //     __SignedText
    // )
```

### 4.22 Top Color Inventory EOH Amt% Display（当期期末库存金额占比显示）

```dax
Top Color Inventory EOH Amt% Display =
// ========================================
// 度量值: Top Color Inventory EOH Amt% Display
// 中文名: 当期期末库存金额占比显示
// Display Folder: Top Color Sales Performance\Formatting
// 用途: percent_0dp 格式化（百分比整数，不含正号）；页面 EOH Amt% 列绑定本度量
// 依赖: [Top Color Inventory EOH Amt% Value]
// 数据格式: #,##0%（如 26%）
// 空值规则（两套写法二选一，见 RETURN；数值层 Value 保持返回 BLANK，不补 0）:
//   方案一（当前启用）: 空值直接显示 "0%"，计算得到的 0 同样显示 "0%"
//   方案二（停用）  : 空值显示 "-"
// 极小负值: 负数四舍五入后为 0 时 FORMAT 不输出负号，在文本前补负号（显示 -0%）
// ========================================
    VAR __RawValue = [Top Color Inventory EOH Amt% Value]
    VAR __IsEmpty = ISBLANK(__RawValue)
    VAR __Text = FORMAT(__RawValue, "#,##0%")
    VAR __SignedText =
        IF(
            ISNUMBER(__RawValue) && __RawValue < 0 && NOT CONTAINSSTRING(__Text, "-"),
            "-" & __Text,
            __Text
        )
RETURN
    // ── 方案一（启用）：空值显示 "0%" ──
    IF(
        __IsEmpty,
        "0%",
        __SignedText
    )
    // ── 方案二（停用）：空值显示 "-" ──
    // IF(
    //     __IsEmpty,
    //     "-",
    //     __SignedText
    // )
```

### 4.23 Top Color Inventory EOH Unit Display（当期期末库存数量显示）

```dax
Top Color Inventory EOH Unit Display =
// ========================================
// 度量值: Top Color Inventory EOH Unit Display
// 中文名: 当期期末库存数量显示
// Display Folder: Top Color Sales Performance\Formatting
// 用途: integer 格式化（整数千分位）；页面 EOH Unit 列绑定本度量
// 依赖: [Top Color Inventory EOH Unit Value]
// 数据格式: #,##0（如 3,160）
// 空值规则（两套写法二选一，见 RETURN；数值层 Value 保持返回 BLANK，不补 0）:
//   方案一（当前启用）: 空值直接显示 "0"，计算得到的 0 同样显示 "0"
//   方案二（停用）  : 空值显示 "-"
// 极小负值: 负数四舍五入后为 0 时 FORMAT 不输出负号，在文本前补负号（显示 -0）
// ========================================
    VAR __RawValue = [Top Color Inventory EOH Unit Value]
    VAR __IsEmpty = ISBLANK(__RawValue)
    VAR __Text = FORMAT(__RawValue, "#,##0")
    VAR __SignedText =
        IF(
            ISNUMBER(__RawValue) && __RawValue < 0 && NOT CONTAINSSTRING(__Text, "-"),
            "-" & __Text,
            __Text
        )
RETURN
    // ── 方案一（启用）：空值显示 "0" ──
    IF(
        __IsEmpty,
        "0",
        __SignedText
    )
    // ── 方案二（停用）：空值显示 "-" ──
    // IF(
    //     __IsEmpty,
    //     "-",
    //     __SignedText
    // )
```

### 4.24 Top Color Inventory EOH Unit% Display（当期期末库存数量占比显示）

```dax
Top Color Inventory EOH Unit% Display =
// ========================================
// 度量值: Top Color Inventory EOH Unit% Display
// 中文名: 当期期末库存数量占比显示
// Display Folder: Top Color Sales Performance\Formatting
// 用途: percent_0dp 格式化（百分比整数，不含正号）；页面 EOH Unit% 列绑定本度量
// 依赖: [Top Color Inventory EOH Unit% Value]
// 数据格式: #,##0%（如 26%）
// 空值规则（两套写法二选一，见 RETURN；数值层 Value 保持返回 BLANK，不补 0）:
//   方案一（当前启用）: 空值直接显示 "0%"，计算得到的 0 同样显示 "0%"
//   方案二（停用）  : 空值显示 "-"
// 极小负值: 负数四舍五入后为 0 时 FORMAT 不输出负号，在文本前补负号（显示 -0%）
// ========================================
    VAR __RawValue = [Top Color Inventory EOH Unit% Value]
    VAR __IsEmpty = ISBLANK(__RawValue)
    VAR __Text = FORMAT(__RawValue, "#,##0%")
    VAR __SignedText =
        IF(
            ISNUMBER(__RawValue) && __RawValue < 0 && NOT CONTAINSSTRING(__Text, "-"),
            "-" & __Text,
            __Text
        )
RETURN
    // ── 方案一（启用）：空值显示 "0%" ──
    IF(
        __IsEmpty,
        "0%",
        __SignedText
    )
    // ── 方案二（停用）：空值显示 "-" ──
    // IF(
    //     __IsEmpty,
    //     "-",
    //     __SignedText
    // )
```

### 4.25 动态文本_Division（用于页面文本提示）

```dax
动态文本_Division = 
SELECTEDVALUE('Slicer_Division'[division],"切片器和按钮交集为空！")
```

---

## 5. 度量值清单与 Display Folder

| 序号 | 度量值名称                            | Display Folder | 模型格式      | 用途                                                     |
| ---- | ------------------------------------- | -------------- | ------------- | -------------------------------------------------------- |
| 1    | Top Color Sales Color Rank            | Rank           | 整数          | Sales Top10 排名（金额降序 + 名称决胜，筛选 + 排序）     |
| 2    | Top Color Inventory Color Rank        | Rank           | 整数          | Inventory Top10 排名（金额降序 + 名称决胜，筛选 + 排序） |
| 3    | Top Color Sales SLS Amt Value         | Base Metrics   | 数值          | 当期净销售金额（当前币种，验证用）                       |
| 4    | Top Color Sales SLS Amt% Value        | Base Metrics   | 百分比 #,##0% | 当期销售金额占比（全量分母）                             |
| 5    | Top Color Sales SLS Unit Value        | Base Metrics   | 整数 #,##0    | 当期净销售数量                                           |
| 6    | Top Color Sales SLS Unit% Value       | Base Metrics   | 百分比 #,##0% | 当期净销售数量占比（全量分母）                           |
| 7    | Top Color Inventory EOH Amt Value     | Base Metrics   | 数值          | 当期期末库存金额（当前币种，验证用）                     |
| 8    | Top Color Inventory EOH Amt% Value    | Base Metrics   | 百分比 #,##0% | 当期期末库存金额占比（全量分母）                         |
| 9    | Top Color Inventory EOH Unit Value    | Base Metrics   | 整数 #,##0    | 当期期末库存数量（sum(inv_qty)）                         |
| 10   | Top Color Inventory EOH Unit% Value   | Base Metrics   | 百分比 #,##0% | 当期期末库存数量占比（全量分母）                         |
| 11   | Top Color Sales SLS Amt Display       | Formatting     | 文本          | SLS Amt 格式化显示（币种符号 + 千分位整数）              |
| 12   | Top Color Sales SLS Amt% Display      | Formatting     | 文本          | SLS Amt% 格式化显示（百分比整数）                        |
| 13   | Top Color Sales SLS Unit Display      | Formatting     | 文本          | SLS Unit 格式化显示（整数千分位）                        |
| 14   | Top Color Sales SLS Unit% Display     | Formatting     | 文本          | SLS Unit% 格式化显示（百分比整数）                       |
| 15   | Top Color Inventory EOH Amt Display   | Formatting     | 文本          | EOH Amt 格式化显示（币种符号 + 千分位整数）              |
| 16   | Top Color Inventory EOH Amt% Display  | Formatting     | 文本          | EOH Amt% 格式化显示（百分比整数）                        |
| 17   | Top Color Inventory EOH Unit Display  | Formatting     | 文本          | EOH Unit 格式化显示（整数千分位）                        |
| 18   | Top Color Inventory EOH Unit% Display | Formatting     | 文本          | EOH Unit% 格式化显示（百分比整数）                       |
| 19   | Top Color Sales LP SLS Amt Value      | Base Metrics   | 数值          | Last Period 净销售金额（当前币种，中间值，供 vs LP 引用） |
| 20   | Top Color Sales LP SLS Amt% Value     | Base Metrics   | 百分比 #,##0% | Last Period 销售金额占比（中间值，供 vs LP 引用）         |
| 21   | Top Color Sales SLS Amt vs LP Value   | Base Metrics   | 百分比 #,##0% | SLS Amt vs LP 变化率（This / Last − 1，原始小数）        |
| 22   | Top Color Sales SLS Amt% vs LP Value  | Base Metrics   | 小数          | SLS Amt% vs LP 占比差值（bp 原始小数，Display 层 ×10000） |
| 23   | Top Color Sales SLS Amt vs LP Display | Formatting     | 文本          | SLS Amt vs LP 变化率显示（百分比整数）                   |
| 24   | Top Color Sales SLS Amt% vs LP Display| Formatting     | 文本          | SLS Amt% vs LP 占比差值显示（bp，如 26bp / -80bp / 0bp） |

> 表格视觉对象值区域的绑定选择见 §7：Sales 表格六列指标与 Inventory 表格四列指标均绑定 Display（文本格式化统一，金额列含动态币种符号，vs LP 列含 bp 后缀），空值在 Display 层按列格式显示固定文本（金额 → 币种符号 & 0，百分比 → 0%，整数 → 0，bp → 0bp），Value 层保持返回空；排序依据 Rank 置于最后一列并收窄列宽；如需为占比 / 数量列配置数据条，可整体改绑对应 Value 度量并设置列格式（数值格式支持数据条，文本格式不支持；改绑后空值显示为空，需自行配置三段数字格式，如 `#,##0%;-#,##0%;0%`）。

---

## 6. 血缘关系图

```
┌─────────────────────────────────────────────────────────────────────┐
│                        数据源层                                      │
│  s02_trade_sku_data_d（销售类，dt 日粒度）                            │
│  字段: dt, platform, shop_name, division, color_name,                │
│        product_qty, net_sales_amt                                    │
│        （net_sales_amt = ROUND(product_qty × sales_price, 6)，       │
│          Power Query 取数新增列）                                     │
│  s02_inventory_stock_sales_detail_d（库存类，dt 日快照）              │
│  字段: dt, division, color_name, msrp_inv_amt, inv_qty         │
│        （无 platform / shop_name）                                    │
└──────────────────────────────────┬──────────────────────────────────┘
│ Platform / Store Name / Division 一对多关联自动传递（无需 DAX）
▼
┌─────────────────────────────────────────────────────────────────────┐
│                        度量值层                                      │
│  ┌────────────────────────────┐  ┌────────────────────────────┐     │
│  │ Top Color Sales            │  │ Top Color Inventory        │     │
│  │ Color Rank                 │  │ Color Rank                 │     │
│  │ (This Period 区间净销售    │  │ (This Period 期末库存金额  │     │
│  │  名称决胜排名)             │  │  名称决胜排名)             │     │
│  └─────────────┬──────────────┘  └─────────────┬──────────────┘     │
│                │ 视觉级筛选器 介于 1 与 10      │                    │
│                ▼                                 ▼                   │
│  ┌────────────────────────────┐  ┌────────────────────────────┐     │
│  │ SLS Amt / SLS Amt% /       │  │ EOH Amt / EOH Amt% /       │     │
│  │ SLS Unit / SLS Unit%       │  │ EOH Unit / EOH Unit%       │     │
│  │ Value                      │  │ Value                      │     │
│  │ (占比分母 REMOVEFILTERS(    │  │ (期末快照日单日时点 +      │     │
│  │  color_name) 上卷全量；     │  │  占比分母 REMOVEFILTERS(    │     │
│  │  金额类 Value 层汇率换算)   │  │  color_name) 上卷全量)     │     │
│  └──────┬──────────┬──────────┘  └─────────────┬──────────────┘     │
│         │          │ This / Last 比值 / 差值派生 (Sales 侧仅)          │
│         │          ▼                                                  │
│  ┌──────┴──────────┴──────────┐  ┌────────────────────────────┐     │
│  │ LP SLS Amt / LP SLS Amt%   │  │ (Inventory 侧无 vs LP)     │     │
│  │ Value（中间值，Last Period │  │                            │     │
│  │  区间，供 vs LP 派生）      │  │                            │     │
│  └──────┬──────────┬──────────┘  └────────────────────────────┘     │
│         │          │                                                  │
│         ▼          ▼                                                  │
│  ┌────────────────────────────┐                                      │
│  │ SLS Amt vs LP Value        │                                      │
│  │ (= This_RMB / LP_RMB − 1)  │                                      │
│  │ SLS Amt% vs LP Value       │                                      │
│  │ (= This_Pct − LP_Pct)      │                                      │
│  └─────────────┬──────────────┘                                      │
│                ▼                                                      │
│  ┌────────────────────────────┐  ┌────────────────────────────┐     │
│  │ 六列 Display（Sales）      │  │ 四列 Display（Inventory）  │     │
│  │ (currency / percent_0dp /  │  │ (currency / integer /      │     │
│  │  integer_bp / integer)     │  │  percent_0dp 格式化)       │     │
│  │  空值显示固定文本          │  │  空值显示固定文本          │     │
│  │  (币种符号&0 / 0% / 0 /    │  │  (币种符号&0 / 0% / 0)     │     │
│  │   0bp，Value 保持返回空)  │  │  (Value 保持返回空)        │     │
│  └────────────────────────────┘  └────────────────────────────┘     │
│        ▲ Slicer_Time_Frame_Min_This / Max_This（断开维度，            │
│          DAX 显式时间筛选）                                           │
│        ▲ Slicer_Time_Frame_Max_Last[TimeFrame_Min / Max]（断开维度，  │
│          Last Period 区间，供 vs LP 派生）                            │
│        ▲ Slicer_Currency_Selection（币种符号 + 汇率）                 │
└─────────────────────────────────────────────────────────────────────┘
                               │
                               ▼
┌─────────────────────────────────────────────────────────────────────┐
│                        可视化层（表格 × 2）                           │
│  Sales 表格:                                                         │
│    行: s02_trade_sku_data_d[color_name]                              │
│    值: SLS Amt / SLS Amt% / SLS Amt vs LP / SLS Amt% vs LP /         │
│        SLS Unit / SLS Unit% Display                                  │
│        + Color Rank（排序依据，升序）                                 │
│    视觉级筛选: Color Rank 介于 1 与 10 且 SLS Amt Value 不为空        │
│  Inventory 表格:                                                     │
│    行: s02_inventory_stock_sales_detail_d[color_name]                │
│    值: EOH Amt / EOH Amt% / EOH Unit / EOH Unit% Display             │
│        + Color Rank（排序依据，升序）                                 │
│    视觉级筛选: Color Rank 介于 1 与 10 且 EOH Amt Value 不为空        │
└─────────────────────────────────────────────────────────────────────┘
```

---

## 7. 表格视觉对象配置

### 7.1 Sales 表格

| 配置项       | 内容                                                                            |
| ------------ | ------------------------------------------------------------------------------- |
| 行字段       | s02_trade_sku_data_d[color_name]（行粒度为 color）                              |
| 值 1         | [Top Color Sales SLS Amt Display]（文本：币种符号 + 千分位整数，空值显示 币种符号 & 0）                |
| 值 2         | [Top Color Sales SLS Amt% Display]（文本：百分比整数，空值显示 0%）                          |
| 值 3         | [Top Color Sales SLS Amt vs LP Display]（文本：百分比整数变化率，如 15% / -8%，空值显示 0%）  |
| 值 4         | [Top Color Sales SLS Amt% vs LP Display]（文本：bp 后缀，如 26bp / -80bp / 0bp，空值显示 0bp）|
| 值 5         | [Top Color Sales SLS Unit Display]（文本：整数千分位，空值显示 0）                          |
| 值 6         | [Top Color Sales SLS Unit% Display]（文本：百分比整数，空值显示 0%）                         |
| 值 7         | [Top Color Sales Color Rank]（排序依据列，置于最后一列并收窄列宽）              |
| 排序         | 点击 Color Rank 列标题按升序排序（行序 = 当期净销售金额降序 + 名称字母序决胜）  |
| 视觉级筛选器 | [Top Color Sales Color Rank] 介于 1 与 10（含边界）                             |
| 视觉级筛选器 | [Top Color Sales SLS Amt Value] 不为空（排除当期无销售数据的 color 行，双保险） |
| 显示元素     | 关闭总计                                                                        |

### 7.2 Inventory 表格

| 配置项       | 内容                                                                                  |
| ------------ | ------------------------------------------------------------------------------------- |
| 行字段       | s02_inventory_stock_sales_detail_d[color_name]（行粒度为 color）                      |
| 值 1         | [Top Color Inventory EOH Amt Display]（文本：币种符号 + 千分位整数，空值显示 币种符号 & 0）                  |
| 值 2         | [Top Color Inventory EOH Amt% Display]（文本：百分比整数，空值显示 0%）                            |
| 值 3         | [Top Color Inventory EOH Unit Display]（文本：整数千分位，空值显示 0）                            |
| 值 4         | [Top Color Inventory EOH Unit% Display]（文本：百分比整数，空值显示 0%）                           |
| 值 5         | [Top Color Inventory Color Rank]（排序依据列，置于最后一列并收窄列宽）                |
| 排序         | 点击 Color Rank 列标题按升序排序（行序 = 期末库存金额降序 + 名称字母序决胜）          |
| 视觉级筛选器 | [Top Color Inventory Color Rank] 介于 1 与 10（含边界）                               |
| 视觉级筛选器 | [Top Color Inventory EOH Amt Value] 不为空（排除快照日无库存数据的 color 行，双保险） |
| 显示元素     | 关闭总计                                                                              |

### 7.3 绑定与排序说明

- Sales 六列指标绑定 Display 度量（文本）：金额列含动态币种符号（列静态格式无法实现运行时符号切换，必须在 Display 层拼接）；vs LP 变化率列（SLS Amt vs LP）为 percent_0dp 格式；vs LP 差值列（SLS Amt% vs LP）为 integer_bp 格式（Display 层 ×10000 转 bp 拼接后缀）；Inventory 四列同理；空值在 Display 层按列格式显示固定文本（金额 → 币种符号 & 0，百分比 → 0%，整数 → 0，bp → 0bp），Value 层保持返回空；旧的「空值显示 -」写法保留为 RETURN 内注释，仅启用一套
- **不挂「空值变 0」计算组的原因**：表格值区域同时含数值列（Color Rank，排序依据）与文本列（各指标 Display）；计算组会把空值统一改写为文本，影响 Rank 的数值筛选与排序，且 Display 已在度量内部按列格式输出固定文本，无需计算组
- 排序依据 Rank 列必须位于值区域才能作为排序依据（无法隐藏，建议置于最后一列并收窄列宽）；Rank 名次严格唯一连续（金额降序 + 名称字母序决胜），升序行序与主指标降序完全一致且金额并列行序确定；如需按当前币种金额排序可改用 Value 列降序（金额完全相等的行序以表格呈现为准，确定性不如 Rank 升序）
- 如需为 SLS Amt% / SLS Unit% / EOH Amt% / EOH Unit% 列配置条件格式数据条，需改绑对应 Value 度量并设置列格式（数据条仅支持数值绑定；两表数据条最小值统一固定为 0，保证两表条长在同一标尺下可比）；vs LP 两列为文本 bp / 百分比后缀不支持数据条，如需正负着色可追加字体颜色条件格式（正值 #1A9018 / 负值 #D64550 / 零值 #E1C233，或统一灰色 #5F6165）

---

## 8. 注意事项

1. **inv 表无渠道字段**：s02_inventory_stock_sales_detail_d 无 platform / shop_name 字段，Inventory 全部指标（EOH Amt / EOH Amt% / EOH Unit / EOH Unit%）与 Inventory Top10 排名不受 Platform / Store Name 筛选影响，仅受 date + Division 影响；Sales 全部指标受 date + Platform + Store Name + Division 四组筛选影响。该口径限制已与业务确认。
2. **期末时点只取单日**：EOH 系列指标取 end period 范围内最后一个快照日的单日值；快照表按日存储，对整段区间求和会把库存重复计数。快照缺数时在 end period 窗口内自动回退到最近一天（口径定义为 this period 最后一天）。
3. **快照日 REMOVEFILTERS 机制**：__EndPeriodDate 用 // ── 期末日期：end period 最后一天 = Max_This 表 TimeFrame_Max（直接单日过滤）──
VAR __EndPeriodDate = SELECTEDVALUE(Slicer_Time_Frame_Max_This[TimeFrame_Max])
4. **Top10 排名的筛选范围**：Rank 度量值中 ALL(color_name) 仅移除 color 列筛选，Platform / Store Name（Sales 侧）/ Division 筛选保留，排名是当前筛选组合下的排名；空白与空字符 color_name（数据中 NULL 与 "" 并存）在度量值内部用 LEN(TRIM()) > 0 排除，不参与排名。注意：视觉级 color_name 列筛选器会被候选集的 ALL(color_name) 移除而无法影响排名，空白排除必须在度量值内部实现。
5. **名称决胜的排名语义**：RANK 的 ORDERBY 以金额降序为第一序、color_name 字母序升序为第二序——金额相同的 color 因名称不同而名次相邻不并列（金额 [100, 95, 95, 90] → 排名 [1, 2, 3, 4]），名次严格连续唯一；只有金额与 color_name 都相同才会共享名次（color_name 唯一时不存在），「Rank 介于 1 与 10」恒放行恰好 10 行、Top10 边界确定。金额展示值经四舍五入，肉眼相同不代表底层并列；名称决胜使名次与行序不依赖底层是否真并列（DENSE 保证连续不跳号，元组唯一时名次即排序位置）。
6. **占比分母为全量**：Amt% / Unit% 分母经 REMOVEFILTERS(color_name) 上卷至全部 color（含 Top10 之外颜色、含空白 color_name 记录的金额/数量），Top10 行占比加总小于 100%；占比基数不随 Top10 行筛选与币种选择变化。拓展为 Top10 color 集合分母的修改方式见 §9。
7. **视觉级筛选器配置边界**：Rank 筛选器必须配置「介于 1 与 10」（含下界）；Rank 度量对空白 / 空字符 / 当期无金额的 color 返回 BLANK，数值筛选「介于」对 BLANK 判定为不在区间内（BLANK 视为 0）自动排除，仅配「小于或等于 10」会把 BLANK 行放行。筛选器对 Rank 的取值发生在筛选生效前（真实排名），行按真实排名保留。
8. **Rank 显示值验证**：视觉级筛选器对 Rank 的取值发生在筛选生效前（真实排名），行按真实名次保留。拖入表格验证显示值时，RANK 的 relation 为 ALL(color_name)（移除 color 列全部筛选，含视觉级落地筛选），ORDERBY 表达式的上下文转换以候选 color 覆盖当前行 color 筛选（表格行维度仅 color 一列，同列覆盖有效），显示值应为真实排名；若发现显示值异常（如恒为 1、普遍偏小），应检查视觉上是否叠加了其他多列组合筛选——跨列组合筛选无法被单列上下文转换清除，会使候选金额取 BLANK、排名失真。Rank 兼任行排序依据列（值区域最后一列收窄，点击升序）。
9. **行排序**：行序由值区域的 SLS Amt Value / EOH Amt Value 列降序控制（点击列标题）；金额完全相等的并列行共享 DENSE 排名，表格内行序以呈现为准。如需业务固定颜色顺序（如固定色系排序），需在 Power Query 为 color_name 生成排序列并改按该列排序。
10. **日期筛选器依赖**：SELECTEDVALUE(Slicer_Time_Frame_Min_This[TimeFrame_Min]) 等依赖日期切片器保持单选且必选；切片器未选或多选时时间边界为 BLANK，指标不可用（与看板既有日期筛选器使用方式一致）。
11. **币种换算层次**：金额类 Value 层输出当前币种金额（原始 RMB ÷ Currency_ExchangeRate），Display 层仅拼接币种符号；占比类 Value 分子分母均为原始 RMB 聚合（不经换算），占比不受币种选择影响。数据源仅存储 RMB，USD 汇率动态取自数仓 dim_t00_currency 表（随数据刷新自动更新）。
12. **DIVIDE 空值保护**：占比分母（全量金额/数量汇总）为空或 0 时 DIVIDE 返回 BLANK；金额 / 数量类 Value 在对应期间（或快照日）无记录时 SUM 返回 BLANK。Value 层空值不补 0（视觉级「金额 Value 不为空」筛选依赖空值排除无数据行），页面绑定的 Display 层按列格式显示固定文本（见注意事项 20）。
13. **DAX 语法规范**：文本常量使用双引号，单引号仅用于表名，列名使用方括号；与口径文档存在争议时一切以口径文档为准。
14. **SLS Unit% 分母口径修正记录**：口径文档原文分母为 sum(sales_qty)（该字段在 s02_trade_sku_data_d 数据字典与取数 SQL 中均不存在），经业务确认修正为 sum(product_qty)（与分子同字段，全部 color 占比加总 = 100%，2026-10-15 确认）；口径文档后续如更新字段定义，以更新后口径为准。
15. **RANK 窗口函数版本要求与无金额候选排除**：RANK / ORDERBY 为 Power BI Desktop 2022 年 9 月引入的新版窗口函数，旧版本不可用；RANK 无 value 参数，当前行经 ORDERBY 中的 relation 列（color_name）与 relation 行匹配确定名次。relation 同时排除空白 / 空字符与当期无金额的 color——无金额候选不占名次，避免其排序位置（BLANK 在 ORDERBY 中的默认排序方向随引擎实现）使有效 color 名次整体偏移、导致「介于 1 与 10」误排；当前行为空白 / 无金额时 relation 无匹配行且外层 IF 显式拦截，返回 BLANK 被筛选器排除（双保险）。
16. **SLS Amt vs LP 口径与空值规则**：变化率直接复用 `[Top Color Sales SLS Amt Value]` 和 `[Top Color Sales LP SLS Amt Value]` 两度量（均已换算当前币种，同一汇率约掉等价原始 RMB 比值），`DIVIDE(this, lp) − 1`。LP 侧为 BLANK 或 0 时 DIVIDE 返回 BLANK（避免除零与失真变化率）；两侧任一侧缺失均返回 BLANK，Display 层显示 "0%"（与 §4.13 空值规则注释保持一致）。Sales 表格视觉级筛选「SLS Amt Value 不为空」已排除当期无销售的 color 行，页面可见行的空值仅来自 LP 侧无数据。
17. **SLS Amt% vs LP 口径与 bp 转换位置**：占比差值 = This Period 占比 − Last Period 占比；任一期占比为 BLANK 时返回 BLANK（避免单侧缺失产生失真差值）。bp 转换仅在 Display 层实现（×10000 后 FORMAT(#,##0) & "bp"），Value 层保留原始小数可复用——差值小数 ×10000 = bp 数值（如 0.0026 → 26bp）。负值自带负号 FORMAT 输出 "-80bp"，零值 FORMAT 输出 "0bp"。
18. **Last Period 区间来源（Slicer_Time_Frame_Max_Last 单表方案）**：Sales vs LP 的 Last Period 区间直接从 `Slicer_Time_Frame_Max_Last` 断开维度表读取 `TimeFrame_Min` / `TimeFrame_Max` 两列作为上下界（不依赖对应的 Min_Last 表）——该表由日历维度自关联预存（见 §2 现状分析与 Slicer_Time_Frame_Max_Last.sql），结构与 Slicer_Time_Frame_Max_This 同构。Top Size（SKU Sales Tracking 子模块一）使用 Min_Last / Max_Last 双表方案，本表使用 Max_Last 单表双列方案，等价度相同（均为同一 Last Period 区间）。
19. **LP 基线 product_type 上年同季**：LP SLS Amt / LP SLS Amt% 的 Last Period 分子与分母在 CALCULATE 内移除 `Slicer_Product_Type`，再以 `product_type_prev IN VALUES('Slicer_Product_Type'[product_type])`（CALCULATE 外捕获）过滤；分母仍为全量 color。行维度为 color_name，product_type 不上轴，不存在事实表列行筛选，因此只需移除切片器一层，不能对事实表整表 REMOVEFILTERS。This 侧指标、Top10 排名与币种换算不变；切片器未选（全选）时的边界见待业务确认事项 §3。
20. **空值显示 0（Display 层实现，不挂计算组）**：页面各指标列绑定 Display 度量，空值按列格式显示固定文本——金额列（SLS Amt / EOH Amt）显示 币种符号 & "0"，百分比列（SLS Amt% / SLS Amt vs LP / SLS Unit% / EOH Amt% / EOH Unit%）显示 "0%"，数量列（SLS Unit / EOH Unit）显示 "0"，bp 列（SLS Amt% vs LP）显示 "0bp"；计算得到的 0 按原格式显示（如 "0%"、"0bp"），两者外观一致。负数四舍五入后不带负号时在文本前补负号（如 -0.3% 显示 "-0%"，避免负值显示为 0%）。Value 层保持返回空、不补 0（COALESCE 补 0 会使「金额 Value 不为空」筛选失效，放行无数据行）；Rank 不补 0。旧的「空值显示 -」写法保留为 RETURN 内注释，仅启用一套。
21. **库存数量字段**：EOH Unit / EOH Unit% 取 `s02_inventory_stock_sales_detail_d[inv_qty]`（库存数量），库存金额仍取 `msrp_inv_amt`；度量名称不变。

---

## 9. 拓展说明：占比分母改为 Top10 color 集合

当前占比（SLS Amt% / SLS Unit% / EOH Amt% / EOH Unit%）分母为全量 color 汇总，Top10 行占比加总小于 100%。如需改为「Top10 color 集合内占比」（Top10 行占比加总 = 100%），将对应占比度量的分母替换为 Top10 集合限定版本（以 Top Color Sales SLS Amt% Value 为例）：

```dax
// ── 拓展版分母：仅汇总 Top10 color 集合的 This Period 净销售金额 ──
// __Top10Colors 在 REMOVEFILTERS(color_name) 上下文中逐 color 评估 Rank
// （FILTER 行上下文中度量值引用自动发生上下文转换），判定与视觉级
// 「Rank 介于 1 与 10」筛选器同源，保证分子分母基于同一 Top10 集合
VAR __Top10Colors =
    CALCULATETABLE(
        FILTER(
            VALUES('s02_trade_sku_data_d'[color_name]),
            [Top Color Sales Color Rank] >= 1
                && [Top Color Sales Color Rank] <= 10
        ),
        REMOVEFILTERS('s02_trade_sku_data_d'[color_name])
    )

VAR __Denominator =
    CALCULATE(
        SUM('s02_trade_sku_data_d'[net_sales_amt]),
        REMOVEFILTERS('s02_trade_sku_data_d'[color_name]),   // 先上卷至全量，再以 __Top10Colors 限定回 Top10
        __Top10Colors,
        's02_trade_sku_data_d'[dt] >= __PeriodMin,
        's02_trade_sku_data_d'[dt] <= __PeriodMax
    )
```

修改要点：

- 仅替换分母 VAR，分子与其余逻辑不变；SLS Unit% 替换聚合字段为 `SUM(product_qty)`，EOH Amt% / EOH Unit% 替换底表为 `s02_inventory_stock_sales_detail_d`（聚合字段 `SUM(msrp_inv_amt)` / `SUM(inv_qty)`，时间筛选为 `dt = __EndPeriodDate`）并同步替换 Rank 引用为 [Top Color Inventory Color Rank]
- __Top10Colors 的 Rank 判定与视觉级筛选器同源（同一度量值、同一区间），分子分母基于同一集合，修改后 Top10 行占比加总 = 100%（分母 = Top10 行金额/数量之和）
- 名称决胜下 Top10 集合恒为 10 行（名次唯一连续），分母覆盖该 10 行的金额 / 数量之和，占比加总 = 100%
- 拓展实施时建议同步更新口径文档中对应指标的「计算公式」描述（分母由全量改为 Top10 color 集合），保持口径与实现一致
