# Top_SKUs_Analysis_Table 解决方案（Top 部分）

> **版本**: v3.1（EOH 取数字段改为 inv_qty；空值显示规则调整：数值类 Value（SLS Amt / SLS Units / EOH / Weeks Cover）空值返回 0，表格直接绑定 Value 并用三段数字格式；文本类属性度量（SPU ID / Product Photo / Product Type / Predictive Buy）空值返回 "-"，Price 空值显示 币种符号 & 0；四个 Display 度量值空值按 0 显示并处理极小负值，页面未使用、保留作扩展，详见 §3.1 / 注意事项 19。度量名称全部不变。逐次修改点见 changelog.md，本文只描述当前实现）
> v3.0——AXC 颗粒度：行维度 category + spu_id（页面列名 AXC），每 category 按本期 SLS Units 取 Top3；库存类指标（EOH / Weeks Cover）取数源为 SPU 预聚合表 s02_inventory_stock_sales_detail_d_spu；Sort Key 为名次编码 = category 名次 × 1,000,000 + 组内名次
> **模块**: RL E2E Merch Dashboard - Dimension Cross Analysis Tab - Top & OPP SKUs Analysis（Top 部分）
> **关联口径**: 口径文档/口径Markdown格式/Dimension Cross Analysis.md - 子模块九（§40 Weeks Cover / §41 SLS Units / §42 EOH + 模块说明属性列）
> **数据底表（销售/属性类）**: s02_trade_sku_data_d
> **数据底表（库存类）**: s02_inventory_stock_sales_detail_d_spu（SPU 粒度预聚合表，快照日每 spu 单行）
> **关联维度**: Slicer_Time_Frame_Min_This / Max_This（时间，断开维度）；Slicer_Framework（framework 一对多关系，前置筛选 'Foundation' 自动传导）；Slicer_Platform_Selection / Slicer_Store_Name（一对多关系自动传导，DAX 不显式处理）；Slicer_Currency_Selection（币种，断开维度）
> **筛选影响范围**: dt（断开维度，DAX 显式筛选）+ framework 前置筛选 + Platform / Store Name（模型关系自动传导）+ 其余与两张事实表已建关系的商品维度切片器

---

## 1. 需求理解

### 1.1 模块定位与视觉对象结构

Top & OPP SKUs Analysis 板块含 TOP 与 OPP 两部分（口径板块级商品维度切换，经页面按钮 + 书签切换显隐，不在本方案度量值范围）。本方案仅覆盖 **TOP 部分**：单张平铺表格，前置筛选 framework = 'Foundation'，行 = category + spu_id（AXC）组合，每个 category 分组下按 SLS Units 降序取 Top3 SPU：

| 配置项           | 内容                                                                                                                   |
| ---------------- | ---------------------------------------------------------------------------------------------------------------------- |
| 视觉对象类型     | 表格（平铺，无层级无小计，总计行交由视觉对象默认生成）                                                                 |
| 字段井（行字段） | s02_trade_sku_data_d[category]、s02_trade_sku_data_d[spu_id]（页面列名 AXC）                                          |
| 值区域（属性列） | AXC（Top SKUs SPU ID）/ Product Photo / Product Type / Price / Predictive Buy（度量，见 §1.3）                        |
| 值区域（指标列） | Sort Key（行排序依据）/ Top Rank（Top SKUs SKU Rank）/ SLS Amt / Weeks Cover / SLS Units / EOH                        |
| 视觉级筛选器     | framework = 'Foundation'（前置）+ Top SKUs SKU Rank 小于或等于 3 + Top SKUs Sort Key 不为空 + category / spu_id 不为空 |
| 行排序           | Top SKUs Sort Key 升序（category 块按 SLS Units 降序 + 块内 SPU 按 SLS Units 降序）                                   |

- **指标计算粒度**：全部指标按当前行 category + spu_id 组合聚合——行字段筛选自动落在 trade 表对应列上，聚合范围 = 该组合下全部记录（跨尺码 / 渠道明细汇总）
- **inv 侧显式桥接**：两张事实表之间无模型关系，spu_id 行筛选对库存类指标不自动传递，经 DAX TREATAS spu_id 单列显式桥接（见 §3.4）
- **Top3 行筛选**：每个 category 分组内按 This Period SLS Units 降序保留前三，由视觉级「Top SKUs SKU Rank 小于或等于 3」+「Top SKUs Sort Key 不为空」两条筛选器共同实现（见 §3.2）
- **framework 前置筛选**：Slicer_Framework 与两张事实表一对多关联（framework 字段两表齐备，数据字典已核对），筛选经模型关系自动传导，DAX 不显式处理

### 1.2 指标清单

| 序号 | 指标（页面列名）           | 度量名                    | 口径章节   | 时间口径            | 计算公式                                                                         | 数据类型 / 格式             |
| ---- | -------------------------- | ------------------------- | ---------- | ------------------- | -------------------------------------------------------------------------------- | ---------------------------- |
| 1    | Sort Key                   | Top SKUs Sort Key         | 需求补充   | This Period（区间） | category 名次 × 1,000,000 + SPU 组内名次（见 §3.3）                              | integer → `#,##0`            |
| 2    | Top Rank                   | Top SKUs SKU Rank         | 需求补充   | This Period（区间） | category 组内按 SLS Units 降序的 DENSE 名次（RANKX，并列同名次）                  | integer → `#,##0`            |
| 3    | SLS Amt                    | Top SKUs SLS Amt          | 需求补充   | This Period（区间） | 该 category + spu_id 分组下 sum(net_sales_amt)（对数辅助）                       | currency → 币种符号 + `#,##0` |
| 4    | AXC                        | Top SKUs SPU ID           | 属性列     | 最新日期            | 当前行 spu_id（行字段本身），比对核对用                                          | 文本                         |
| 5    | Product Photo              | Top SKUs Product Photo    | 属性列     | 最新日期            | spu_img_url 最新日期值（§1.3 规则）                                             | 文本（数据类别 = 图像 URL）  |
| 6    | Product Type               | Top SKUs Product Type     | 属性列     | 最新日期            | product_type 最新日期值（§1.3 规则）                                             | 文本                         |
| 7    | Price                      | Top SKUs Price            | 属性列     | 最新日期            | md_price 最新日期值（§1.3 规则，币种换算 + 格式化）                              | currency → 币种符号 + `#,##0` |
| 8    | Weeks Cover                | Top SKUs Weeks Cover      | §40        | End Period（期末）  | 快照日 MAX(weeks_cover) 直读                                                     | decimal_1dp → `#,##0.0`      |
| 9    | SLS Units                  | Top SKUs SLS Units        | §41        | This Period（区间） | 该 category + spu_id 分组下 sum(product_qty)                                     | integer → `#,##0`            |
| 10   | EOH                        | Top SKUs EOH              | §42        | End Period（期末）  | 该 spu_id 下 sum(inv_qty)（快照日单日）                                    | integer → `#,##0`            |
| 11   | Predictive Buy             | Top SKUs Predictive Buy   | 属性列     | 最新日期            | predictive_buy 最新日期值映射：1 → "Y"、0 → "N"、其余为空                        | 文本枚举（Y / N）            |

### 1.3 属性字段取值规则

属性字段全部按指标逻辑处理（单度量输出），规则统一：

- **取值范围** = This Period 时间区间（[TimeFrame_Min, TimeFrame_Max]）+ 当前行 category + spu_id 分组筛选 + 外部切片器（framework / Platform / Store 等，自动传导）下的全部记录
- **"最新"定义**：范围内该组合的最大 dt（`MAX(trade[dt])`）——用户选定时间段内最后一次出现记录的日期
- **零销售回退**：区间内无记录（最大 dt 为 BLANK）时回退取该组合**全历史 MAX(dt)** 当天值——属性为慢变字段，取最近已知值；全历史也无记录 / 回退日当天该字段全空白返回 "-"（见下方"空值显示"）
- **取值**：最大 dt 那天的该字段 distinct 值，按升序顿号（、）拼接——trade 表为 sku 粒度，同一 spu 同日多行为常态（不同尺码 / 订单 / 店铺）；spu 级属性通常一致，拼接退化为单值，跨 sku 不一致时全部拼接展示
- **AXC（Top SKUs SPU ID）**：行字段本身就是 spu_id，该度量返回值与行字段一致，用于比对核对
- **Price 特殊**：md_price 为 CNY 单价，逐个值 ÷ Currency_ExchangeRate 换算 + 币种符号 + `#,##0` 格式化后拼接（md_price 为 0 的行展示 ¥0，NULL 行排除）
- **Predictive Buy 特殊**：predictive_buy 为整数类型（Nullable(Int32)），值包括 1 / 0 / NULL——最新日期当天仅 1 / 0 参与映射，NULL 不参与，全部为空时返回 "-"
- **空值显示**：属性度量为文本类，全历史无记录 / 回退日当天该字段全空白时返回 "-"（不是空白，也不是 0）；Price 为金额类属性，空值显示 币种符号 & 0（如 ¥0 / $0）
- 示例：某 category + spu_id 组合在 this period 区间内最后记录日为 2026-07-20，当天该 spu 有 3 行记录，product_type 均为 T-shirt → Product Type 列显示 "T-shirt"

### 1.4 时间口径

| 口径                     | 时间范围                                                                                                 | 适用指标                                                   |
| ------------------------ | -------------------------------------------------------------------------------------------------------- | ---------------------------------------------------------- |
| This Period（区间类）    | dt ∈ [Slicer_Time_Frame_Min_This[TimeFrame_Min], Slicer_Time_Frame_Max_This[TimeFrame_Max]]             | SLS Amt、SLS Units、Top3 排名与 Sort Key、属性"最新日期"判定 |
| End Period（期末时点类） | end period 最后一天 = Slicer_Time_Frame_Max_This[TimeFrame_Max]（直接单日过滤）                         | EOH、Weeks Cover                                           |

说明：

- 两张 s02 表日期字段均为 dt（非 data_date）
- 期末时点为 end period 最后一天（Max_This 表 TimeFrame_Max，直接单日过滤）；快照表按日存储，期末时点只取单日，对整段区间求和会把库存重复计数；该日快照缺数时指标为空，不回退取范围内最近一天
- 属性字段的"最新日期"以 This Period 区间内该组合的实际最大 dt 为准（非 TimeFrame_Max）

### 1.5 币种口径

- SLS Amt / Price 为 currency 类：货币符号由币种切片器（Slicer_Currency_Selection）决定，千分位整数；数据底表金额仅存储 CNY，Value 层完成汇率换算（原始值 ÷ Currency_ExchangeRate，RMB 汇率 = 1 时换算前后值相同）
- 数量 / 周数类指标与文本属性不涉及币种换算；Top3 排名与 Sort Key 使用 SLS Units 数量口径

### 1.6 Top3 行筛选与行排序机制

- **排名依据**：SLS Units——该 category + spu_id 分组 This Period `sum(product_qty)` 降序
- **组内排名（Top SKUs SKU Rank）**：RANKX，候选集 = 当前 category 内本期有销售的全部 SPU，数量降序，DENSE 并列同名次（1, 2, 2, 3）——数量为整数聚合，并列概率不低，属预期行为
- **行筛选（两条筛选器成对配置）**：「Top SKUs SKU Rank 小于或等于 3」取每类前三；「Top SKUs Sort Key 不为空」排除无销售行——Rank 对无销售行返回 BLANK，数值筛选中 BLANK 视为 0，单用「≤ 3」会放行空行，必须靠 Sort Key 的空行拦截 + 「不为空」排除。若筛选器改为「大于 0 且 小于或等于 3」，下界即可排除 BLANK 行，「Sort Key 不为空」退为双保险
- **Sort Key（名次编码）**：category 名次 × 1,000,000 + SPU 组内名次，表格按此键升序排序——category 块按 SLS Units 降序，块内 SPU 按 SLS Units 降序（编码详见 §3.3）
- **候选上下文净化**：视觉级度量筛选器生效后落地为 (category, spu_id) 跨列组合筛选，Rank / Sort Key 的候选集统一用 `REMOVEFILTERS(spu_id)` 清除行级 spu 筛选 + category 等值条件重限当前分组（外部筛选保留），筛选求值与显示求值两阶段语义一致，名次为当前筛选下的真实名次
- **求值成本**：度量筛选器迫使引擎对**全部 (category, spu_id) 行组合**求值 Rank——本期无销售的行组经 `__CurrentUnits` BLANK 短路（VAR 惰性求值，仅一次聚合），有销售的行组 RANKX 候选集按 category 走 SE 缓存；SPU 粒度下行组数远小于 SKU，候选集为单 category 内的 SPU 数

### 1.7 渠道与 framework 上下文

- Slicer_Framework 与两张事实表均一对多关联：前置筛选 framework = 'Foundation' 经模型关系自动传导双表，DAX 不显式处理
- Slicer_Platform_Selection / Slicer_Store_Name 与 trade 表一对多关联，筛选经模型关系自动传导（trade 侧指标与 Top3 候选随渠道收窄，DAX 不显式处理）
- inv_spu 表无 platform / shop_name 字段：库存侧指标（EOH / Weeks Cover）不受渠道筛选影响——trade 侧受筛选、inv 侧全量的口径不对称为模型物理限制（业务需知悉）

---

## 2. 现状分析

- 数据底表 `s02_trade_sku_data_d`（SKU 粒度交易表，dt 日粒度）：net_sales_amt 为 Power Query 取数新增列（行级 `ROUND(product_qty * sales_price, 6)` 生成，模型内存在，数据库无此列——测试 SQL 验证时按行级乘积还原）；category / spu_id（Nullable(String)）/ spu_img_url / product_type / md_price / framework 字段齐备（已逐一核对数据字典）；predictive_buy 为 Nullable(Int32) 整数类型（值 1 / 0 / NULL）；同一 spu 同日多行为常态（不同尺码 / 订单 / 店铺）
- 数据底表 `s02_inventory_stock_sales_detail_d_spu`（SPU 粒度预聚合表，dt 日快照，快照日每 spu 单行）：取数源 = s02_inventory_stock_sales_detail_result_d 且 data_type = 'spu'；inv_qty（库存数量，EOH 口径）、weeks_cover（数仓预计算库存周转周数）、framework 字段齐备（已逐一核对数据字典）；**无 platform / shop_name 字段**（渠道筛选不影响库存侧）
- 两张事实表之间无模型关系：spu_id 行筛选向库存类指标的传递经 DAX TREATAS 单列显式桥接（桥接锚点仅需 spu_id 单列）
- **建模前提**：inv_spu 表需建立与原 inv 表同款的外部维度关系（Slicer_Framework 等），否则库存侧丢失切片器收窄（Item Stockout 模块 SPU 分支已按此配置）
- 日期筛选器（Min_This / Max_This）为断开维度，时间范围在 DAX 中显式筛选
- Slicer_Currency_Selection 为断开维度，汇率与符号经 SELECTEDVALUE 读取

---

## 3. 方案设计

### 3.1 度量值分层

```
Rank / Sort Key（Top3 行筛选 + 行排序，2 个度量）
←  Top SKUs SKU Rank：category 组内 SLS Units 降序（RANKX DENSE 并列同名次）
←  Top SKUs Sort Key：category 名次 × 1,000,000 + [Top SKUs SKU Rank]
      （category 名次 = 各 category 本期 SLS Units 合计降序的 RANKX DENSE 名次）
↓
Value（口径计算，4 个数值指标各一 + 5 个属性度量）
←  trade 侧：时间范围显式筛选，行字段（category + spu_id）自动传导
←  inv 侧：TREATAS(trade[spu_id] → inv_spu[spu_id]) 单列桥接
      + inv_spu[dt] = end period 最后一天（单日时点）
←  SLS Amt Value / Price 金额类 Value 层完成币种换算（原始 CNY ÷ 汇率）
←  数值类 Value（SLS Amt / SLS Units / EOH / Weeks Cover）空值返回 0
      （COALESCE(__Result, 0)），表格列用三段数字格式
←  表格同时含数值列与文本列，不挂「空值变 0」计算组（会把文本列也变成 0）
←  文本类（4 个属性度量：SPU ID / Product Photo / Product Type / Predictive Buy）
      空值返回 "-"，直接进表格；Price 为金额类属性，空值显示 币种符号 & 0
↓
Display（格式化显示，页面未使用，保留作扩展）
←  currency: 币种符号 & FORMAT(#,##0)；integer: FORMAT(#,##0)
←  decimal_1dp: FORMAT(#,##0.0)
←  空值按 0 显示（金额 → 币种符号 & 0；integer / decimal_1dp → 0），
   原 "-" 写法以注释保留；处理极小负值补负号
```

### 3.2 Top3 行筛选机制

每个表格视觉对象配置五条视觉级筛选器：

| 筛选器                          | 类型       | 条件          | 作用                                                                                          |
| ------------------------------- | ---------- | ------------- | --------------------------------------------------------------------------------------------- |
| Slicer_Framework[framework]     | 列筛选器   | = Foundation  | 前置筛选（用户配置）——经一对多关系自动传导双表                                               |
| Top SKUs SKU Rank               | 度量筛选器 | 小于或等于 3  | **行筛选主力**——每个 category 分组保留组内 SLS Units 前三的 SPU                               |
| Top SKUs Sort Key               | 度量筛选器 | 不为空        | **空行防线**——与上条成对：Rank 对无销售行返回 BLANK，BLANK 视为 0 会通过「≤ 3」，靠本条排除   |
| s02_trade_sku_data_d[category]  | 列筛选器   | 不为空        | 排除空白 category 组（文本列 NULL 与空字符均归 (Blank) 组被排除）                              |
| s02_trade_sku_data_d[spu_id]    | 列筛选器   | 不为空        | 排除空白主键行，同时收窄查询行集                                                              |

机制说明：

- **必须用组内排名度量筛选器**：原生「前 N 个」列筛选器为全局 TopN（对全部 spu_id 取全表前 N），不按 category 分组——"每个 category 取 Top3"只有组内排名 + 筛选器可实现
- **「≤ 3」与「Sort Key 不为空」成对，缺一不可**：Sort Key 度量对"SPU 行但本期无销售"返回 BLANK（见 §4.4 拦截 ③），「不为空」将其排除；两条同时配置时结果与「大于 0 且 小于或等于 3」等价
- **Rank 仅决定行去留**：行序由 Sort Key 承担（Sort Key 在筛选落地后的显示上下文中求值，组内名次直接取 Rank 度量，候选集净化保证其为真实名次）
- **全 1 / 名次异常的排查指纹**：RANKX 候选表为空时对所有行返回 1——若某 category 行的 Rank 全为 1，先查候选集是否被筛选收窄（当前行 spu 筛选泄漏、dt 条件与排名基准不同源）

### 3.3 Sort Key 排序键编码（名次编码）

表格视觉对象仅支持单键排序，两级行排序规则通过排序键度量编码为一个整数，表格按该键升序排序：

| 层级        | 规则                                                           | 编码贡献                    |
| ----------- | -------------------------------------------------------------- | --------------------------- |
| L1 类别块序 | category 本期 SLS Units 合计降序的 DENSE 名次（销量最大 = 1）   | Category Rank × 1,000,000   |
| L2 块内序   | category 内 SPU 按 SLS Units 降序的名次（= [Top SKUs SKU Rank]） | Spu Rank × 1                |

排序键 = L1 + L2，升序排序后行序为：category 块按当期销售数量降序（销量最大的 category 在最前），每个块内 SPU 按数量降序。

示例（数量故意错开，展示两级分工）：

| category | category SLS Units | spu_id | spu SLS Units | Category Rank | Spu Rank | Sort Key |
| -------- | ------------------ | ------ | ------------- | ------------- | -------- | -------- |
| Knit     | 900                | SPU-A  | 500           | 1             | 1        | 1,000,001 |
| Knit     | 900                | SPU-C  | 300           | 1             | 2        | 1,000,002 |
| Knit     | 900                | SPU-B  | 100           | 1             | 3        | 1,000,003 |
| Belts    | 150                | SPU-D  | 90            | 2             | 1        | 2,000,001 |
| Belts    | 150                | SPU-E  | 40            | 2             | 2        | 2,000,002 |
| Belts    | 150                | SPU-F  | 20            | 2             | 3        | 2,000,003 |

- **名次编码无金额 / 数量量级问题**：编码只含名次（小整数），不再有"单行数值超过权重侵入上一层级"的前提；唯一前提是单个 category 内 SPU 数 < 1,000,000
- **名次口径**：Group Rank 与 Spu Rank 均为 DENSE——并列共享名次。同 category 内两 SPU 数量完全相等时排序键相同，行序由视觉对象内部顺序决定（不定）——并列行仅行间顺序不定，块归属与块序不受影响，业务可接受
- **分组表头排序（务必知悉）**：分组表格视觉对象（category 跨行合并）对 category 块的排序取 Sort Key 在「仅 category 层级」的求值——spu_id 不在作用域时度量返回 Category Rank × 1,000,000（Spu Rank 记 0），块头升序 = 类别销量降序；**禁止恢复"spu_id 空白即返回 BLANK"的拦截写法**——全部块头排序键并列时，块序会回退 category 字母序
- **名次为当前筛选下的真实名次**：Category Rank 候选集经净化（REMOVEFILTERS category / spu_id 两列，外部筛选保留），不受视觉级 Top3 筛选器落地的组合筛选影响——Top3 只决定行去留，不改变 category 全量数量与块序
- **空行防线**：SPU 行但本期无销售（组内名次 BLANK）→ BLANK，由「Sort Key 不为空」排除
- 排序基于 SLS Units 数量聚合（不涉及币种）

### 3.4 inv 侧 TREATAS spu_id 单列桥接

行字段筛选向 s02_inventory_stock_sales_detail_d_spu 的传递：

```dax
CALCULATE(
    SUM('s02_inventory_stock_sales_detail_d_spu'[inv_qty]),
    TREATAS(
        VALUES('s02_trade_sku_data_d'[spu_id]),
        's02_inventory_stock_sales_detail_d_spu'[spu_id]
    ),
    's02_inventory_stock_sales_detail_d_spu'[dt] = __EndPeriodDate_This
)
```

- **spu_id 单列 TREATAS**：inv_spu 快照日每 spu 单行——spu_id 单列桥接即唯一锚定该 spu 快照日行（category 为 spu 从属属性，无需双列传递）
- **期末日期**：end period 最后一天 = `SELECTEDVALUE(Slicer_Time_Frame_Max_This[TimeFrame_Max])`（直接单日过滤；Max_This 表为断开维度，读值不随行上下文 / 切片器漂移）
- framework 等与 inv_spu 已建关系的维度切片器经 CALCULATE 自动传导，不在桥接参数内重复处理

### 3.5 度量值命名与组织

- 命名规则：模块前缀 `Top SKUs` + 指标名 + 层次后缀（Rank / Sort Key / Value / Display）；属性列为 `Top SKUs` + 属性名（单度量）。度量名称沿用历史命名（SKU Rank 等），不随颗粒度调整改名
- Display Folder：`Top & OPP SKUs Analysis\Top\Rank`、`Top & OPP SKUs Analysis\Top\Base Metrics`、`Top & OPP SKUs Analysis\Top\Attributes`、`Top & OPP SKUs Analysis\Top\Formatting`
- 度量值统一存放于 `_Measures` 隐藏表（与看板既有组织方式一致）

---

## 4. 度量值实现

### 4.1 Top SKUs SLS Amt Value（当期净销售金额，对数辅助）

```dax
Top SKUs SLS Amt Value =
// ========================================
// 度量值: Top SKUs SLS Amt Value
// 中文名: 当期净销售金额
// Display Folder: Top & OPP SKUs Analysis\Top\Base Metrics
// 用途: 当前行 category + spu_id（AXC）组合 This Period 净销售金额
//       ——仅作对数辅助，Top3 排名与排序依据为 SLS Units，不使用本度量
// 依赖: Slicer_Time_Frame_Min_This[TimeFrame_Min] / Slicer_Time_Frame_Max_This[TimeFrame_Max]
//       Slicer_Currency_Selection[Currency_ExchangeRate]
// 口径: 该 category + spu_id 分组下 sum(net_sales_amt)（跨尺码 / 渠道明细汇总）
// 数据底表: s02_trade_sku_data_d
// 行维度传递: 行字段（category + spu_id）筛选自动落在 trade 表，无需分支
// 渠道: Platform / Store 切片器经模型关系自动传导（不显式处理）
// 币种: 底表仅存 CNY，÷ 汇率换算为当前币种（RMB 汇率 = 1 时值不变）
// 空值规则: 数值类 Value 空值返回 0（COALESCE(__Result, 0)），表格直接绑定
//       本度量并用三段数字格式；本度量不参与 Top3 筛选与排序（依据为 SLS Units），
//       补 0 不影响行筛选
// ========================================

// ── This Period 时间区间 ──
VAR __PeriodMin = SELECTEDVALUE(Slicer_Time_Frame_Min_This[TimeFrame_Min])
VAR __PeriodMax = SELECTEDVALUE(Slicer_Time_Frame_Max_This[TimeFrame_Max])

// ── 币种汇率（RMB = 1；USD 动态取自数仓汇率表）──
VAR __ExchangeRate = SELECTEDVALUE(Slicer_Currency_Selection[Currency_ExchangeRate], 1)

// ── 当前行组合 This Period 净销售金额（原始 CNY）──
VAR __BaseValue =
    CALCULATE(
        SUM('s02_trade_sku_data_d'[net_sales_amt]),
        's02_trade_sku_data_d'[dt] >= __PeriodMin,
        's02_trade_sku_data_d'[dt] <= __PeriodMax
    )

// ── 币种换算：BLANK ÷ 汇率 = BLANK（当期无销售）──
VAR __Result = DIVIDE(__BaseValue, __ExchangeRate)

// 空值按 0 返回：数值类 Value 直接进表格（三段格式），当期无销售时显示 0 而不是空白
RETURN
    COALESCE(__Result, 0)
```

### 4.2 Top SKUs SLS Amt Display（当期净销售金额显示）

```dax
Top SKUs SLS Amt Display =
// ========================================
// 度量值: Top SKUs SLS Amt Display
// 中文名: 当期净销售金额显示
// Display Folder: Top & OPP SKUs Analysis\Top\Formatting
// 用途: currency 格式化（币种符号 + 千分位整数，符号由币种切片器决定）
//       页面当前绑定 Value，本度量未使用，保留作扩展
// 依赖: [Top SKUs SLS Amt Value], Slicer_Currency_Selection[Currency_Symbol]
// 数据格式: 币种符号 & #,##0（如 ¥1,000 / $1,000）
// 空值规则（两套写法二选一，见 RETURN；Value 已按 0 返回，这里的空值分支
//       用于 Value 仍可能为空的扩展场景，如改回不补 0 的 Value）:
//   方案一（当前启用）: 空值显示 币种符号 & 0
//   方案二（停用）  : 空值显示 "-"
// 极小负值: 负数四舍五入后为 0 时 FORMAT 不输出负号，在文本前补负号
// ========================================
    VAR __RawValue = [Top SKUs SLS Amt Value]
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

### 4.3 Top SKUs SKU Rank（category 组内 SPU 排名，Top3 筛选依据）

```dax
Top SKUs SKU Rank =
// ========================================
// 度量值: Top SKUs SKU Rank
// 中文名: category 组内 SPU 排名（Top3 筛选依据，度量名称沿用）
// Display Folder: Top & OPP SKUs Analysis\Top\Rank
// 用途: 当前行 spu_id（AXC）在其 category 分组内按 This Period SLS Units
//       sum(product_qty) 降序的名次；视觉筛选器「小于或等于 3」取每类前三
// 依赖: Slicer_Time_Frame_Min_This[TimeFrame_Min] / Slicer_Time_Frame_Max_This[TimeFrame_Max]
// 排名语义: RANKX，数量降序，DENSE——数量相同的 SPU 并列同名次（1, 2, 2, 3），
//           「≤ 3」放行名次 ≤ 3 的所有行（含并列，每类可多于 3 行）
// 候选集（和谁比）: 当前 category 内、本期有销售记录的全部 SPU
//           · REMOVEFILTERS(spu_id)：清除当前行的 spu 筛选，才能看到同组其他 SPU
//           · category = __CurrentCategory：只在本组内比
//           · dt 区间：只算本期销售
//           外部筛选（framework / 渠道等）自然保留
// 空白/无销售拦截: category / spu_id 空白或本期无销售数量 → BLANK
//           （「Sort Key 不为空」筛选器将该类行排除）
// ========================================

// ── This Period 时间区间 ──
VAR __PeriodMin = SELECTEDVALUE( Slicer_Time_Frame_Min_This[TimeFrame_Min] )
VAR __PeriodMax = SELECTEDVALUE( Slicer_Time_Frame_Max_This[TimeFrame_Max] )

// ── 当前行分组值 ──
VAR __CurrentCategory = SELECTEDVALUE( 's02_trade_sku_data_d'[category] )
VAR __CurrentSpuId    = SELECTEDVALUE( 's02_trade_sku_data_d'[spu_id] )

// ── 当前行组合的 This Period 净销售数量（SLS Units）──
VAR __CurrentUnits =
    CALCULATE(
        SUM( 's02_trade_sku_data_d'[product_qty] ),
        's02_trade_sku_data_d'[dt] >= __PeriodMin,
        's02_trade_sku_data_d'[dt] <= __PeriodMax
    )

RETURN
IF(
    // ── 短路：category / spu_id / 数量任一为空直接退出 ──
    NOT ISBLANK( __CurrentCategory )
        && NOT ISBLANK( __CurrentSpuId )
        && NOT ISBLANK( __CurrentUnits ),

    // ── RANKX 排名 ──
    // 参数 1 - 迭代表（候选集）: 当前 category 内本期有数据的全部 SPU
    // 参数 2 - 排名表达式: 对每个候选 SPU 求 This Period sum(product_qty)
    //           （RANKX 迭代时自动将候选 SPU 注入行上下文，CALCULATE 上下文转换）
    // 参数 3 - 当前行值: __CurrentUnits（已预计算，避免重复聚合）
    // 参数 4/5 - DESC = 数量降序（最大 = 第 1 名）；DENSE = 并列不跳号
    RANKX(
        CALCULATETABLE(
            VALUES( 's02_trade_sku_data_d'[spu_id] ),
            REMOVEFILTERS( 's02_trade_sku_data_d'[spu_id] ),
            's02_trade_sku_data_d'[category] = __CurrentCategory,
            's02_trade_sku_data_d'[dt] >= __PeriodMin,
            's02_trade_sku_data_d'[dt] <= __PeriodMax
        ),
        CALCULATE(
            SUM( 's02_trade_sku_data_d'[product_qty] ),
            's02_trade_sku_data_d'[dt] >= __PeriodMin,
            's02_trade_sku_data_d'[dt] <= __PeriodMax
        ),
        __CurrentUnits,
        DESC,
        DENSE
    )
)
```

### 4.4 Top SKUs Sort Key（表格行排序键，名次编码）

```dax
Top SKUs Sort Key =
// ========================================
// 度量值: Top SKUs Sort Key
// 中文名: 表格行排序键（名次编码，非排名计算）
// Display Folder: Top & OPP SKUs Analysis\Top\Rank
// 用途: 表格行排序依据——category 块按本期 SLS Units 合计降序，块内 SPU 按
//       SLS Units 降序；表格按此度量值「升序」排列
// 依赖: Slicer_Time_Frame_Min_This[TimeFrame_Min] / Slicer_Time_Frame_Max_This[TimeFrame_Max]
//       [Top SKUs SKU Rank]
// 排序键 = category 名次 × 1,000,000 + SPU 组内名次
//   L1 category 名次: 各 category 本期 SLS Units 合计降序的 DENSE 名次（最大 = 1）
//   L2 SPU 组内名次: 直接取 [Top SKUs SKU Rank]（度量内部已净化候选集，
//      名次不受 Top3 筛选器影响）
//   权重 1,000,000 的唯一前提：单个 category 内 SPU 数 < 1,000,000
//   例：Knit(900) 名次 1，块内 SPU-A(500)/SPU-C(300) 名次 1/2
//       → 排序键 1,000,001 / 1,000,002，升序 = Knit 块在前、块内 500 在 300 前
// 三种求值上下文（分组表格必踩，禁止简化合并）:
//   ① category 空白（总计行 / 空白组）→ BLANK
//   ② 分组表头（spu_id 不在作用域）→ 组内名次记 0，返回 category 名次 × 1,000,000
//      ——块与块之间的顺序由这里决定；若此处返回 BLANK，全部块头排序键并列，
//      块序回退 category 字母序
//   ③ SPU 行但本期无销售（组内名次 BLANK）→ BLANK（空行防线，禁止删除——
//      配合「Sort Key 不为空」筛选器排除空行）
// category 名次候选集（和谁比）: 外部筛选下本期有销售的全部 category
//      · 候选表 REMOVEFILTERS(category, spu_id)：清除行字段带来的两列筛选
//      · 排名表达式内 REMOVEFILTERS(spu_id)：上卷到 category 合计
//        （候选 category 由 RANKX 上下文转换带入）
// ========================================

// ── 当前行分组值 ──
VAR __CurrentCategory =
    SELECTEDVALUE( 's02_trade_sku_data_d'[category] )
VAR __CurrentSpuId =
    SELECTEDVALUE( 's02_trade_sku_data_d'[spu_id] )

RETURN
IF(
    // ── 短路 ①：category 空白或空字符串直接退出（总计行 / 空白组）──
    ISBLANK( __CurrentCategory )
        || LEN( TRIM( __CurrentCategory ) ) = 0,
    BLANK(),

    // ── ②③ SPU 行 / 分组表头：VAR 全部声明后统一 RETURN
    //    （DAX 规则：表达式内 VAR 块必须以 RETURN 结束才能接表达式）──
    VAR __PeriodMin = SELECTEDVALUE( Slicer_Time_Frame_Min_This[TimeFrame_Min] )
    VAR __PeriodMax = SELECTEDVALUE( Slicer_Time_Frame_Max_This[TimeFrame_Max] )

    // ── 当前行是否 SPU 行（分组表头上下文 spu_id 不在作用域）──
    VAR __IsSpuRow =
        NOT ISBLANK( __CurrentSpuId )
            && LEN( TRIM( __CurrentSpuId ) ) > 0

    // ── SPU 组内名次：SPU 行取 [Top SKUs SKU Rank]，分组表头记 0 ──
    VAR __SpuRank =
        IF( __IsSpuRow, [Top SKUs SKU Rank], 0 )

    // ── category 名次：各 category 本期 SLS Units 合计降序的 DENSE 名次 ──
    // 候选表清除 category / spu_id 两列筛选（当前外部筛选下本期有销售的全部 category）
    // 排名表达式对每个候选 category 求合计（上下文转换带入候选 category，
    // REMOVEFILTERS(spu_id) 保证上卷到 category 粒度而非当前行 SPU）
    // 候选表与各候选的求值上下文跨行相同 → SE 缓存全表共享
    VAR __CatRank =
        RANKX(
            CALCULATETABLE(
                VALUES( 's02_trade_sku_data_d'[category] ),
                REMOVEFILTERS(
                    's02_trade_sku_data_d'[category],
                    's02_trade_sku_data_d'[spu_id]
                ),
                's02_trade_sku_data_d'[dt] >= __PeriodMin,
                's02_trade_sku_data_d'[dt] <= __PeriodMax
            ),
            CALCULATE(
                SUM( 's02_trade_sku_data_d'[product_qty] ),
                REMOVEFILTERS( 's02_trade_sku_data_d'[spu_id] ),
                's02_trade_sku_data_d'[dt] >= __PeriodMin,
                's02_trade_sku_data_d'[dt] <= __PeriodMax
            ),
            // ── 当前 category 的合计（行上下文的 category 筛选天然保留）──
            CALCULATE(
                SUM( 's02_trade_sku_data_d'[product_qty] ),
                REMOVEFILTERS( 's02_trade_sku_data_d'[spu_id] ),
                's02_trade_sku_data_d'[dt] >= __PeriodMin,
                's02_trade_sku_data_d'[dt] <= __PeriodMax
            ),
            DESC,
            DENSE
        )

    RETURN
    IF(
        // ── 短路 ③（空行防线，禁止删除）──
        __IsSpuRow && ISBLANK( __SpuRank ),
        BLANK(),

        // ── 排序键 = category 名次 × 1,000,000 + 组内名次（升序排列）──
        // 分组表头：__SpuRank = 0 → category 名次 × 1,000,000，块头升序 = 类别销量降序
        IF(
            NOT ISBLANK( __CatRank ),
            __CatRank * 1000000 + __SpuRank
        )
    )
)
```

### 4.5 Top SKUs Product Photo（商品图片，属性列）

```dax
Top SKUs Product Photo =
// ========================================
// 度量值: Top SKUs Product Photo
// 中文名: 商品图片（属性列）
// Display Folder: Top & OPP SKUs Analysis\Top\Attributes
// 用途: 当前行 category + spu_id（AXC）组合的 spu_img_url 图片链接
//       （度量设置数据类别 = 图像 URL 后值区域显示图片）
// 数据底表: s02_trade_sku_data_d
// 取值规则（§1.3）: 最新日期（区间内该组合最大 dt）当天 spu_img_url distinct
//       值升序顿号拼接（spu 级属性通常单值，跨 sku 不一致时全部拼接）；
//       区间无记录回退全历史最新 dt；全历史无记录 / 当天全空白返回 "-"
// 行维度传递: 行字段（category + spu_id）筛选自动限定取值范围，
//       framework / 渠道等外部切片器自动传导
// 配置: 度量工具 → 数据类别 → 图像 URL
// 空值规则: 文本类属性度量空值返回 "-"（IF(LEN(__Result) = 0, "-", __Result)），直接进表格
// ========================================

// ── This Period 时间区间 ──
VAR __PeriodMin = SELECTEDVALUE(Slicer_Time_Frame_Min_This[TimeFrame_Min])
VAR __PeriodMax = SELECTEDVALUE(Slicer_Time_Frame_Max_This[TimeFrame_Max])

// ── 最新日期：区间内最大 dt；无记录回退全历史最大 dt ──
// （零销售行兜底：OPP 表复用本度量，本期无 trade 记录的 SPU 仍可展示最近已知属性；
//   Top 表行必有当期销售，回退分支不触发）
VAR __MaxDt =
    COALESCE(
        CALCULATE(
            MAX('s02_trade_sku_data_d'[dt]),
            's02_trade_sku_data_d'[dt] >= __PeriodMin,
            's02_trade_sku_data_d'[dt] <= __PeriodMax
        ),
        CALCULATE(MAX('s02_trade_sku_data_d'[dt]))
    )

VAR __Result =
    IF(
        ISBLANK(__MaxDt),
        BLANK(),
        CONCATENATEX(
            FILTER(
                CALCULATETABLE(
                    VALUES('s02_trade_sku_data_d'[spu_img_url]),
                    's02_trade_sku_data_d'[dt] = __MaxDt
                ),
                NOT ISBLANK('s02_trade_sku_data_d'[spu_img_url])
                    && LEN(TRIM('s02_trade_sku_data_d'[spu_img_url])) > 0
            ),
            's02_trade_sku_data_d'[spu_img_url], "、",
            's02_trade_sku_data_d'[spu_img_url], ASC
        )
    )

// 空值返回 "-"：文本类属性度量直接进表格；用 LEN 判断，空白和空字符串都会显示 "-"
//       （CONCATENATEX 没有可拼接的值时返回空白，写 COALESCE(__Result, "-") 同样有效）
RETURN
    IF(LEN(__Result) = 0, "-", __Result)
```

### 4.6 Top SKUs Product Type（产品类型，属性列）

```dax
Top SKUs Product Type =
// ========================================
// 度量值: Top SKUs Product Type
// 中文名: 产品类型（属性列）
// Display Folder: Top & OPP SKUs Analysis\Top\Attributes
// 用途: 当前行 category + spu_id（AXC）组合的 product_type 属性值
// 数据底表: s02_trade_sku_data_d
// 取值规则（§1.3）: 最新日期（区间内最大 dt；无记录回退全历史最新 dt）当天
//       product_type distinct 值顿号拼接（spu 级属性通常单值，
//       同一 spu 跨 sku 不一致时全部拼接，如 "Jacket、T-shirt"）
// 空值规则: 文本类属性度量空值返回 "-"（IF(LEN(__Result) = 0, "-", __Result)），直接进表格
// ========================================

// ── This Period 时间区间 ──
VAR __PeriodMin = SELECTEDVALUE(Slicer_Time_Frame_Min_This[TimeFrame_Min])
VAR __PeriodMax = SELECTEDVALUE(Slicer_Time_Frame_Max_This[TimeFrame_Max])

// ── 最新日期 ──
VAR __MaxDt =
    COALESCE(
        CALCULATE(
            MAX('s02_trade_sku_data_d'[dt]),
            's02_trade_sku_data_d'[dt] >= __PeriodMin,
            's02_trade_sku_data_d'[dt] <= __PeriodMax
        ),
        CALCULATE(MAX('s02_trade_sku_data_d'[dt]))
    )

VAR __Result =
    IF(
        ISBLANK(__MaxDt),
        BLANK(),
        CONCATENATEX(
            FILTER(
                CALCULATETABLE(
                    VALUES('s02_trade_sku_data_d'[product_type]),
                    's02_trade_sku_data_d'[dt] = __MaxDt
                ),
                NOT ISBLANK('s02_trade_sku_data_d'[product_type])
                    && LEN(TRIM('s02_trade_sku_data_d'[product_type])) > 0
            ),
            's02_trade_sku_data_d'[product_type], "、",
            's02_trade_sku_data_d'[product_type], ASC
        )
    )

// 空值返回 "-"：文本类属性度量直接进表格；用 LEN 判断，空白和空字符串都会显示 "-"
//       （CONCATENATEX 没有可拼接的值时返回空白，写 COALESCE(__Result, "-") 同样有效）
RETURN
    IF(LEN(__Result) = 0, "-", __Result)
```

### 4.7 Top SKUs Price（价格，属性列）

```dax
Top SKUs Price =
// ========================================
// 度量值: Top SKUs Price
// 中文名: 价格（属性列，md_price 最新值）
// Display Folder: Top & OPP SKUs Analysis\Top\Attributes
// 用途: 当前行 category + spu_id（AXC）组合的 md_price 最新值——折扣价
// 依赖: Slicer_Time_Frame_Min_This[TimeFrame_Min] / Slicer_Time_Frame_Max_This[TimeFrame_Max]
//       Slicer_Currency_Selection[Currency_ExchangeRate] / [Currency_Symbol]
// 数据底表: s02_trade_sku_data_d
// 取值规则（§1.3）: 最新日期（区间内最大 dt；无记录回退全历史最新 dt）当天
//       md_price distinct 值逐个换算格式化后顿号拼接
// 币种: md_price 为 CNY 单价，逐值 ÷ Currency_ExchangeRate 换算 + 币种符号
//       + #,##0（如 ¥599）；md_price 为 0 的行展示 ¥0，NULL 行排除；
//       全历史无记录 / 当天全空白返回 币种符号 & 0（如 ¥0 / $0）
// 空值规则: 价格为金额类属性，空值显示 币种符号 & 0（IF(LEN(__Result) = 0, __CurrencySymbol & "0", __Result)；
//       用 LEN 判断，空白和空字符串都会显示 币种符号 & 0；CONCATENATEX 没有可拼接的值时返回空白，
//       写 COALESCE(__Result, __CurrencySymbol & "0") 同样有效），
//       与 md_price 为 0 的行显示一致，直接进表格；不做 Display
// ========================================

// ── This Period 时间区间 ──
VAR __PeriodMin = SELECTEDVALUE(Slicer_Time_Frame_Min_This[TimeFrame_Min])
VAR __PeriodMax = SELECTEDVALUE(Slicer_Time_Frame_Max_This[TimeFrame_Max])

// ── 币种汇率与符号 ──
VAR __ExchangeRate = SELECTEDVALUE(Slicer_Currency_Selection[Currency_ExchangeRate], 1)
VAR __CurrencySymbol = SELECTEDVALUE(Slicer_Currency_Selection[Currency_Symbol], "¥")

// ── 最新日期 ──
VAR __MaxDt =
    COALESCE(
        CALCULATE(
            MAX('s02_trade_sku_data_d'[dt]),
            's02_trade_sku_data_d'[dt] >= __PeriodMin,
            's02_trade_sku_data_d'[dt] <= __PeriodMax
        ),
        CALCULATE(MAX('s02_trade_sku_data_d'[dt]))
    )

VAR __Result =
    IF(
        ISBLANK(__MaxDt),
        BLANK(),
        CONCATENATEX(
            FILTER(
                CALCULATETABLE(
                    VALUES('s02_trade_sku_data_d'[md_price]),
                    's02_trade_sku_data_d'[dt] = __MaxDt
                ),
                NOT ISBLANK('s02_trade_sku_data_d'[md_price])
            ),
            __CurrencySymbol & FORMAT(DIVIDE('s02_trade_sku_data_d'[md_price], __ExchangeRate), "#,##0"),
            "、",
            's02_trade_sku_data_d'[md_price], ASC
        )
    )

// 空值显示 币种符号 & 0（如 ¥0 / $0）：金额类属性直接进表格，有值时自带币种符号
RETURN
    IF(LEN(__Result) = 0, __CurrencySymbol & "0", __Result)
```

### 4.8 Top SKUs Predictive Buy（Predictive Buy 标签，属性列）

```dax
Top SKUs Predictive Buy =
// ========================================
// 度量值: Top SKUs Predictive Buy
// 中文名: Predictive Buy 标签（属性列）
// Display Folder: Top & OPP SKUs Analysis\Top\Attributes
// 用途: 当前行 category + spu_id（AXC）组合的 predictive_buy 最新值映射标签
//       ——1 → "Y"、0 → "N"、其余为空
// 数据底表: s02_trade_sku_data_d
// 取值规则（§1.3）: 最新日期（区间内最大 dt；无记录回退全历史最新 dt）当天
//       predictive_buy distinct 值中仅 1 / 0 参与映射；NULL 不参与；
//       全历史无记录 / 当天无有效值返回 "-"
// 类型口径: predictive_buy 为整数类型（Nullable(Int32)，值 1 / 0 / NULL）——
//       比较使用整数字面量；禁止 String 比较（"1" ≠ 1 恒不成立，会输出全空）
// 空值规则: 文本类属性度量空值返回 "-"（IF(LEN(__Result) = 0, "-", __Result)），直接进表格
// ========================================

// ── This Period 时间区间 ──
VAR __PeriodMin = SELECTEDVALUE(Slicer_Time_Frame_Min_This[TimeFrame_Min])
VAR __PeriodMax = SELECTEDVALUE(Slicer_Time_Frame_Max_This[TimeFrame_Max])

// ── 最新日期 ──
VAR __MaxDt =
    COALESCE(
        CALCULATE(
            MAX('s02_trade_sku_data_d'[dt]),
            's02_trade_sku_data_d'[dt] >= __PeriodMin,
            's02_trade_sku_data_d'[dt] <= __PeriodMax
        ),
        CALCULATE(MAX('s02_trade_sku_data_d'[dt]))
    )

VAR __Result =
    IF(
        ISBLANK(__MaxDt),
        BLANK(),
        CONCATENATEX(
            FILTER(
                CALCULATETABLE(
                    VALUES('s02_trade_sku_data_d'[predictive_buy]),
                    's02_trade_sku_data_d'[dt] = __MaxDt
                ),
                's02_trade_sku_data_d'[predictive_buy] = 1
                    || 's02_trade_sku_data_d'[predictive_buy] = 0
            ),
            SWITCH('s02_trade_sku_data_d'[predictive_buy], 1, "Y", 0, "N"),
            "、",
            's02_trade_sku_data_d'[predictive_buy], ASC
        )
    )

// 空值返回 "-"：文本类属性度量直接进表格；用 LEN 判断，空白和空字符串都会显示 "-"
//       （CONCATENATEX 没有可拼接的值时返回空白，写 COALESCE(__Result, "-") 同样有效）
RETURN
    IF(LEN(__Result) = 0, "-", __Result)
```

### 4.9 Top SKUs SLS Units Value（当期净销售数量）

```dax
Top SKUs SLS Units Value =
// ========================================
// 度量值: Top SKUs SLS Units Value
// 中文名: 当期净销售数量
// Display Folder: Top & OPP SKUs Analysis\Top\Base Metrics
// 用途: 当前行 category + spu_id（AXC）组合 This Period 净销售数量
//       ——Top3 排名（SKU Rank）与行排序（Sort Key）的依据指标
// 依赖: Slicer_Time_Frame_Min_This[TimeFrame_Min] / Slicer_Time_Frame_Max_This[TimeFrame_Max]
// 口径: §41——该 category + spu_id 分组下 sum(product_qty)
// 数据底表: s02_trade_sku_data_d
// 行维度传递: 行字段（category + spu_id）筛选自动传导，无需分支
// 说明: 数量类指标，不涉及币种换算
// 空值规则: 数值类 Value 空值返回 0（COALESCE(__Result, 0)），表格直接绑定
//       本度量并用三段数字格式；Top SKUs SKU Rank / Sort Key 的排名与空行拦截
//       用各自度量内的 SUM(product_qty)，不引用本度量，补 0 不影响 Top3 筛选与排序
// ========================================

// ── This Period 时间区间 ──
VAR __PeriodMin = SELECTEDVALUE(Slicer_Time_Frame_Min_This[TimeFrame_Min])
VAR __PeriodMax = SELECTEDVALUE(Slicer_Time_Frame_Max_This[TimeFrame_Max])

// ── 当前行组合 This Period 净销售数量 ──
VAR __Result =
    CALCULATE(
        SUM('s02_trade_sku_data_d'[product_qty]),
        's02_trade_sku_data_d'[dt] >= __PeriodMin,
        's02_trade_sku_data_d'[dt] <= __PeriodMax
    )

// 空值按 0 返回：数值类 Value 直接进表格（三段格式），当期无销售时显示 0 而不是空白
RETURN
    COALESCE(__Result, 0)
```

### 4.10 Top SKUs SLS Units Display（当期净销售数量显示）

```dax
Top SKUs SLS Units Display =
// ========================================
// 度量值: Top SKUs SLS Units Display
// 中文名: 当期净销售数量显示
// Display Folder: Top & OPP SKUs Analysis\Top\Formatting
// 用途: integer 格式化（千分位整数）；页面当前绑定 Value，本度量未使用，保留作扩展
// 依赖: [Top SKUs SLS Units Value]
// 数据格式: #,##0（如 12,345）
// 空值规则（两套写法二选一，见 RETURN）:
//   方案一（当前启用）: 空值显示 "0"
//   方案二（停用）  : 空值显示 "-"
// 极小负值: 负数四舍五入后为 0 时 FORMAT 不输出负号，在文本前补负号
// ========================================
    VAR __RawValue = [Top SKUs SLS Units Value]
    VAR __IsEmpty = ISBLANK(__RawValue)
    VAR __Text = FORMAT(__RawValue, "#,##0")
    VAR __SignedText =
        IF(
            ISNUMBER(__RawValue) && __RawValue < 0 && NOT CONTAINSSTRING(__Text, "-"),
            "-" & __Text,
            __Text
        )
RETURN
    // ── 方案一（启用）：空值显示 0 ──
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

### 4.11 Top SKUs EOH Value（期末库存数量）

```dax
Top SKUs EOH Value =
// ========================================
// 度量值: Top SKUs EOH Value
// 中文名: 期末库存数量
// Display Folder: Top & OPP SKUs Analysis\Top\Base Metrics
// 用途: 当前行 spu_id（AXC）的期末库存数量（This 期末快照日单日时点）
// 依赖: Slicer_Time_Frame_Max_This[TimeFrame_Max]（end period 最后一天，直接单日过滤）
// 口径: §42——该 spu_id 下 sum(inv_qty)
// 数据底表: s02_inventory_stock_sales_detail_d_spu（SPU 预聚合表，快照日每 spu 单行）
// 行维度传递: 两表无模型关系——TREATAS(trade[spu_id] → inv_spu[spu_id]) 单列桥接
//       （spu_id 单列即唯一锚定快照日行，无需 IF 分支）
// 渠道: inv_spu 表无 platform / shop_name 字段，本指标不受渠道筛选影响
// 说明: 期末时点只取快照日单日，对区间求和会重复计数库存
// 空值规则: 数值类 Value 空值返回 0（COALESCE(__Result, 0)），表格直接绑定
//       本度量并用三段数字格式；快照日无该 spu 记录 / inv_qty 为空时显示 0
// ========================================

// ── 期末日期：end period 最后一天 = Max_This 表 TimeFrame_Max（直接单日过滤）──
VAR __EndPeriodDate_This = SELECTEDVALUE(Slicer_Time_Frame_Max_This[TimeFrame_Max])

// ── 当前行 spu_id 的期末库存数量 ──
VAR __Result =
    CALCULATE(
        SUM('s02_inventory_stock_sales_detail_d_spu'[inv_qty]),
        TREATAS(
            VALUES('s02_trade_sku_data_d'[spu_id]),
            's02_inventory_stock_sales_detail_d_spu'[spu_id]
        ),
        's02_inventory_stock_sales_detail_d_spu'[dt] = __EndPeriodDate_This
    )

// 空值按 0 返回：数值类 Value 直接进表格（三段格式），无库存记录时显示 0 而不是空白
RETURN
    COALESCE(__Result, 0)
```

### 4.12 Top SKUs EOH Display（期末库存数量显示）

```dax
Top SKUs EOH Display =
// ========================================
// 度量值: Top SKUs EOH Display
// 中文名: 期末库存数量显示
// Display Folder: Top & OPP SKUs Analysis\Top\Formatting
// 用途: integer 格式化（千分位整数）；页面当前绑定 Value，本度量未使用，保留作扩展
// 依赖: [Top SKUs EOH Value]
// 数据格式: #,##0（如 45,678）
// 空值规则（两套写法二选一，见 RETURN）:
//   方案一（当前启用）: 空值显示 "0"
//   方案二（停用）  : 空值显示 "-"
// 极小负值: 负数四舍五入后为 0 时 FORMAT 不输出负号，在文本前补负号
// ========================================
    VAR __RawValue = [Top SKUs EOH Value]
    VAR __IsEmpty = ISBLANK(__RawValue)
    VAR __Text = FORMAT(__RawValue, "#,##0")
    VAR __SignedText =
        IF(
            ISNUMBER(__RawValue) && __RawValue < 0 && NOT CONTAINSSTRING(__Text, "-"),
            "-" & __Text,
            __Text
        )
RETURN
    // ── 方案一（启用）：空值显示 0 ──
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

### 4.13 Top SKUs Weeks Cover Value（库存周转周数）

```dax
Top SKUs Weeks Cover Value =
// ========================================
// 度量值: Top SKUs Weeks Cover Value
// 中文名: 库存周转周数
// Display Folder: Top & OPP SKUs Analysis\Top\Base Metrics
// 用途: 当前行 spu_id（AXC）的库存周转周数（数仓预计算 weeks_cover 字段直读）
// 依赖: Slicer_Time_Frame_Max_This[TimeFrame_Max]（end period 最后一天，直接单日过滤）
// 口径: weeks_cover 为数仓预计算字段，直接读取——取 end period 最后一天（快照日
//       该 spu 的值；"(期末库存 + 在途) / 销售数量"类计算不在度量内做，数值为数仓固化口径
// 防御性写法: 聚合取 MAX(weeks_cover)——快照日每 spu 单行，MAX 退化为行值
// 数据底表: s02_inventory_stock_sales_detail_d_spu
// 行维度传递: TREATAS(trade[spu_id] → inv_spu[spu_id]) 单列桥接（同 EOH Value）
// 空值处理: 快照日无对应表行（或 weeks_cover 为 NULL）时 Value 返回 0（COALESCE(__Result, 0)），
//       表格直接绑定本度量并用三段数字格式；OPP 条件 3 判定用 Rank / Qualify 内的
//       weeks_cover 直读，不引用本度量，补 0 不影响资格判定
// 渠道: inv_spu 表无渠道字段，本指标不受渠道筛选影响
// ========================================

// ── 期末日期：end period 最后一天 = Max_This 表 TimeFrame_Max（直接单日过滤）──
VAR __EndPeriodDate_This = SELECTEDVALUE(Slicer_Time_Frame_Max_This[TimeFrame_Max])

// ── 当前行 spu_id 的库存周转周数 ──
VAR __Result =
    CALCULATE(
        MAX('s02_inventory_stock_sales_detail_d_spu'[weeks_cover]),
        TREATAS(
            VALUES('s02_trade_sku_data_d'[spu_id]),
            's02_inventory_stock_sales_detail_d_spu'[spu_id]
        ),
        's02_inventory_stock_sales_detail_d_spu'[dt] = __EndPeriodDate_This
    )

// 空值按 0 返回：数值类 Value 直接进表格（三段格式），无周转周数时显示 0 而不是空白
RETURN
    COALESCE(__Result, 0)
```

### 4.14 Top SKUs Weeks Cover Display（库存周转周数显示）

```dax
Top SKUs Weeks Cover Display =
// ========================================
// 度量值: Top SKUs Weeks Cover Display
// 中文名: 库存周转周数显示
// Display Folder: Top & OPP SKUs Analysis\Top\Formatting
// 用途: decimal_1dp 格式化（1 位小数，千分位）；页面当前绑定 Value，本度量未使用，保留作扩展
// 依赖: [Top SKUs Weeks Cover Value]
// 数据格式: #,##0.0（如 12.3；按周数语义取 1 位小数）
// 空值规则（两套写法二选一，见 RETURN）:
//   方案一（当前启用）: 空值显示 "0"
//   方案二（停用）  : 空值显示 "-"
// 极小负值: 负数四舍五入后为 0 时 FORMAT 不输出负号，在文本前补负号
// ========================================
    VAR __RawValue = [Top SKUs Weeks Cover Value]
    VAR __IsEmpty = ISBLANK(__RawValue)
    VAR __Text = FORMAT(__RawValue, "#,##0.0")
    VAR __SignedText =
        IF(
            ISNUMBER(__RawValue) && __RawValue < 0 && NOT CONTAINSSTRING(__Text, "-"),
            "-" & __Text,
            __Text
        )
RETURN
    // ── 方案一（启用）：空值显示 0 ──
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

### 4.15 Top SKUs SPU ID（AXC）

```dax
Top SKUs SPU ID =
// ========================================
// 度量值: Top SKUs SPU ID
// 中文名: AXC（属性列）
// Display Folder: Top & OPP SKUs Analysis\Top\Attributes
// 用途: 当前行 category + spu_id 组合的 spu_id——行字段本身就是 spu_id，
//       本度量返回值与行字段一致，用于比对核对（度量代码不随颗粒度调整变化）
// 数据底表: s02_trade_sku_data_d
// 取值规则（§1.3）: 最新日期（区间内最大 dt；无记录回退全历史最新 dt）当天
//       spu_id distinct 值升序顿号拼接（行字段已限定单个 spu_id，退化为单值）；
//       全历史无记录 / 当天全空白返回 "-"
// 行维度传递: 行字段（category + spu_id）筛选自动限定取值范围；
//       framework / 渠道等外部切片器自动传导
// 说明: 返回结果为文本，不做数值聚合；空值返回 "-"（IF(LEN(__Result) = 0, "-", __Result)），直接进表格
// ========================================

// ── This Period 时间区间 ──
VAR __PeriodMin =
    SELECTEDVALUE ( Slicer_Time_Frame_Min_This[TimeFrame_Min] )
VAR __PeriodMax =
    SELECTEDVALUE ( Slicer_Time_Frame_Max_This[TimeFrame_Max] )

// ── 最新日期：区间内最大 dt；无记录回退全历史最大 dt ──
VAR __MaxDt =
    COALESCE (
        CALCULATE (
            MAX ( 's02_trade_sku_data_d'[dt] ),
            's02_trade_sku_data_d'[dt] >= __PeriodMin,
            's02_trade_sku_data_d'[dt] <= __PeriodMax
        ),
        CALCULATE ( MAX ( 's02_trade_sku_data_d'[dt] ) )
    )

VAR __Result =
    IF (
        ISBLANK ( __MaxDt ),
        BLANK (),
        CONCATENATEX (
            FILTER (
                CALCULATETABLE (
                    VALUES ( 's02_trade_sku_data_d'[spu_id] ),
                    's02_trade_sku_data_d'[dt] = __MaxDt
                ),
                NOT ISBLANK ( 's02_trade_sku_data_d'[spu_id] )
                    && LEN ( TRIM ( 's02_trade_sku_data_d'[spu_id] & "" ) ) > 0
            ),
            's02_trade_sku_data_d'[spu_id] & "",
            "、",
            's02_trade_sku_data_d'[spu_id],
            ASC
        )
    )

// 空值返回 "-"：文本类属性度量直接进表格；用 LEN 判断，空白和空字符串都会显示 "-"
//       （CONCATENATEX 没有可拼接的值时返回空白，写 COALESCE(__Result, "-") 同样有效）
RETURN
    IF(LEN(__Result) = 0, "-", __Result)
```

---

## 5. 度量值清单

| #   | 度量值                               | 类型                                                | 用于视觉对象                              |
| --- | ------------------------------------- | --------------------------------------------------- | ----------------------------------------- |
| 1   | Top SKUs SLS Amt Value / Display      | currency（对数辅助；Value 空值返回 0）              | 值区域（绑定 Value，三段格式）             |
| 2   | Top SKUs SKU Rank                     | RANKX（DENSE 并列，SLS Units 降序）                 | 视觉级筛选器「小于或等于 3」              |
| 3   | Top SKUs Sort Key                     | 名次编码（category 名次 × 1e6 + 组内名次）         | 行排序依据（升序）+ 筛选器「不为空」      |
| 4   | Top SKUs SPU ID                       | trade 属性（最新日期拼接，空值 "-"）                | 值区域（AXC 列，比对核对）                |
| 5   | Top SKUs Product Photo                | trade 属性（最新日期拼接，空值 "-"）                | 值区域（数据类别 = 图像 URL）             |
| 6   | Top SKUs Product Type                 | trade 属性（最新日期拼接，空值 "-"）                | 值区域                                    |
| 7   | Top SKUs Price                        | trade 属性（最新日期值，带币种符号，空值 币种符号 & 0） | 值区域                                    |
| 8   | Top SKUs Predictive Buy              | trade 属性（最新日期值映射 Y/N，空值 "-"）          | 值区域                                    |
| 9   | Top SKUs SLS Units Value / Display    | integer（Value 空值返回 0）                          | 值区域（绑定 Value，三段格式）             |
| 10  | Top SKUs EOH Value / Display          | integer（inv_spu，TREATAS 桥接；Value 空值返回 0）  | 值区域（绑定 Value，三段格式）             |
| 11  | Top SKUs Weeks Cover Value / Display  | decimal_1dp（weeks_cover 字段直读；Value 空值返回 0） | 值区域（绑定 Value，三段格式）           |

- 全部度量值存放于 `_Measures` 隐藏表；Display Folder：`Top & OPP SKUs Analysis\Top\Rank`、`Top & OPP SKUs Analysis\Top\Base Metrics`、`Top & OPP SKUs Analysis\Top\Attributes`、`Top & OPP SKUs Analysis\Top\Formatting`
- 四个数值指标各 Value / Display 成对输出（8 个）；Rank / Sort Key 2 个；属性度量 5 个——合计 15 个度量值
- 页面绑定 Value（数值类空值返回 0 + 三段数字格式）；Display 度量值页面未使用，保留作扩展
- trade 侧指标与属性零分支（行字段筛选自动传导）；inv 侧指标 TREATAS spu_id 单列桥接

---

## 6. 视觉对象配置

### 6.1 表格

| 配置项           | 内容                                                                                                                                          |
| ---------------- | --------------------------------------------------------------------------------------------------------------------------------------------- |
| 视觉对象类型     | 表格（平铺——category 与 spu_id 均为行字段，每行一个组合，无父行小计；总计行交由视觉对象默认生成，可按需关闭）                                 |
| 字段井（行字段） | s02_trade_sku_data_d[category]、s02_trade_sku_data_d[spu_id]（页面列名 AXC）                                                                 |
| 视觉级筛选器 1   | Slicer_Framework[framework] = Foundation（前置筛选，经一对多关系自动传导双表）                                                                |
| 视觉级筛选器 2   | Top SKUs SKU Rank 小于或等于 3（每个 category 分组保留组内 SLS Units 前三）                                                                   |
| 视觉级筛选器 3   | Top SKUs Sort Key 不为空（空行防线，与筛选器 2 成对——「≤ 3」会把 BLANK 视为 0 放行无销售行）                                                 |
| 视觉级筛选器 4   | s02_trade_sku_data_d[category] 不为空（排除空白 category 组）                                                                                |
| 视觉级筛选器 5   | s02_trade_sku_data_d[spu_id] 不为空（排除空白主键行）                                                                                         |
| 禁止配置         | 原生「前 N 个」列筛选器（全局 TopN，不按 category 分组）；单用「小于或等于 3」而去掉「Sort Key 不为空」                                         |
| 行排序           | Top SKUs Sort Key 升序（列标题点击排序；Sort Key 列须留在值区域，收窄列宽）                                                                   |

值区域建议列序（对齐当前表格配置）：

| 顺序 | 列                  | 度量                                                        |
| ---- | ------------------- | ----------------------------------------------------------- |
| 1    | Sort Key（排序依据）| Top SKUs Sort Key（收窄列宽）                               |
| 2    | Top Rank（可选）    | Top SKUs SKU Rank（筛选器引用即可；拖入可核对组内名次）     |
| 3    | SLS Amt             | Top SKUs SLS Amt Value（三段格式 #,##0;-#,##0;0）          |
| 4    | AXC                 | Top SKUs SPU ID（与行字段 spu_id 比对核对；文本，空值 "-"） |
| 5    | 图片                | Top SKUs Product Photo（数据类别 = 图像 URL；空值 "-"）    |
| 6    | 类型 / 价格 / 标签  | Top SKUs Product Type、Top SKUs Predictive Buy（文本，空值 "-"）；Top SKUs Price（带币种符号，空值 币种符号 & 0） |
| 7    | Weeks Cover         | Top SKUs Weeks Cover Value（三段格式 #,##0.0;-#,##0.0;0.0） |
| 8    | SLS Units           | Top SKUs SLS Units Value（三段格式 #,##0;-#,##0;0）        |
| 9    | EOH                 | Top SKUs EOH Value（三段格式 #,##0;-#,##0;0）             |

配置要点：

- **行字段双列**：category / spu_id 进字段井，其余字段全部经值区域度量输出——属性列不进字段井
- **数值列绑定 Value + 三段数字格式**：数值类 Value 空值返回 0，列格式用三段格式（正数;负数;零）——负数段的负号是固定字符，负数四舍五入后为 0 时仍显示负号（如 -0）；SLS Amt 列显示纯数字，不带币种符号
- **不挂「空值变 0」计算组**：表格同时含数值列与文本列，计算组对文本列同样生效，会把属性列的 "-" 也变成 0；空值显示全部由各度量值自己处理
- **文本列空值 "-"**：属性度量（SPU ID / Product Photo / Product Type / Predictive Buy）空值返回 "-"，直接进表格，不做 Display；Price 空值显示 币种符号 & 0（如 ¥0 / $0）
- **行排序绑定 Sort Key 列升序**：category 块按 SLS Units 降序、块内 SPU 按数量降序；同 category 内数量并列行排序键相同、行序不定
- **总计行不做特判**：交由表格视觉对象默认生成（总计行 category / spu_id 为 BLANK，Rank / Sort Key 返回 BLANK，属性度量返回 "-"，数值指标为全量聚合）；需总计 = 展示行之和时关闭总计行

### 6.2 切片器

| 切片器                                        | 类型             | 作用                                                                                       |
| --------------------------------------------- | ---------------- | ------------------------------------------------------------------------------------------ |
| Slicer_Time_Frame                             | 主时间筛选器     | 驱动 Min_This / Max_This 断开维度表，经 SELECTEDVALUE 读入度量值（属性"最新日期"判定同读） |
| Slicer_Framework                              | 一对多关系切片器 | 前置筛选 framework = 'Foundation' 经模型关系自动传导双表（按视觉对象筛选器配置）          |
| Slicer_Platform_Selection / Slicer_Store_Name | 一对多关系切片器 | 经模型关系自动传导至 trade 侧（指标与 Top3 候选随渠道收窄）；inv 侧不受影响              |
| 其余商品维度切片器                            | 一对多关系切片器 | 与两张事实表已建关系的自动传导（候选数量与指标同口径收窄）                                 |
| Slicer_Currency_Selection                     | 断开维度         | SLS Amt / Price 的汇率与符号来源；数量 / 周数类不受影响                                   |

---

## 7. 验证方法

测试 SQL 本轮未要求输出，还原要点如下（可按需补 test_Top_SKUs_Analysis_Table.sql，字面量直嵌、按视觉对象单文件）：

| 指标 / 机制            | 测试 SQL 还原                                                                                                                              |
| ---------------------- | ------------------------------------------------------------------------------------------------------------------------------------------ |
| SLS Amt / SLS Units    | trade GROUP BY category, spu_id（net_sales_amt = ROUND(product_qty × sales_price, 6) 行级还原），WHERE framework = 'Foundation' AND dt ∈ This Period |
| SPU Rank               | DENSE_RANK() OVER (PARTITION BY category ORDER BY SUM(product_qty) DESC)——DENSE 并列对齐；值域排除空白键与 NULL 数量行     |
| category 名次           | DENSE_RANK() OVER (ORDER BY category 粒度 SUM(product_qty) DESC)                                                                           |
| Sort Key               | sort_key = category_rank × 1000000 + spu_rank，ORDER BY sort_key ASC；数量并列行键相同（行序不定）                                        |
| Top3 行筛选            | 外层 WHERE spu_rank <= 3 且 sls_unit 非空（「Sort Key 不为空」对应排除无销售行）                                                          |
| 属性五列               | (category, spu_id) 分组 MAX(dt) → 当天 distinct 值拼接；Predictive Buy CASE 1 → 'Y' / 0 → 'N' / 其余 NULL；Price 输出原始 CNY 值（换算与符号在度量值内，不在 SQL 范围）；区间无记录的组合改在全历史 MAX(dt) 取值；空值行 SQL 输出 NULL，对应 PBI 文本属性显示 "-"、Price 显示 币种符号 & 0 |
| 数值指标空值            | SLS Amt / SLS Units / EOH / Weeks Cover 无记录时 SQL 输出 NULL，对应 PBI Value 显示 0（空值按 0 返回） |
| EOH                    | inv_spu WHERE dt = 快照日 直接取该 spu 单行 inv_qty（framework 条件视与 inv_spu 的模型关系对齐）                                  |
| Weeks Cover            | inv_spu 快照日该 spu 的 weeks_cover 直读（无记录 / NULL → NULL，对应 PBI 显示 0）                                                                          |

- 参数区（对齐同看板惯例）：framework = 'Foundation'、Platform / Store 全选（等价不筛选）、This Period dt ∈ ['2026-03-29', '2026-07-25']、快照日 '2026-07-25'
- 对数路径：PBI 表格行（category 块按数量降序 × 每块 3 行）vs SQL spu_rank <= 3 结果按 sort_key 升序逐列比对；AXC 列与行字段 spu_id 逐一核对一致

---

## 8. 注意事项

1. **行字段为 category + spu_id（AXC 颗粒度）**：最终展示行 = 不重复的 category + spu_id 组合；全部指标按该组合粒度聚合（跨尺码 / 渠道明细汇总）；inv 桥接锚点仅需 spu_id 单列（inv_spu 快照日每 spu 单行）
2. **度量名称不变**：页面配置已绑定度量名（Top SKUs SKU Rank / Sort Key 等），颗粒度调整只改度量内部逻辑，禁止改名
3. **Top3 行筛选两条筛选器成对**：「Top SKUs SKU Rank 小于或等于 3」取每类前三；「Top SKUs Sort Key 不为空」排除无销售行（Rank 对无销售行返回 BLANK，数值筛选中 BLANK 视为 0，「≤ 3」会放行）——禁止只留前者；改用「大于 0 且 小于或等于 3」可去掉后者
4. **原生「前 N 个」列筛选器不可用**：为全局 TopN（跨 category 取全表前 N），不按 category 分组
5. **Sort Key 三种上下文（禁止简化合并）**：①category 空白 → BLANK；②分组表头（spu_id 不在作用域）→ 组内名次记 0，返回 category 名次 × 1,000,000——块与块的顺序由该上下文的值决定，返回 BLANK 会使全部块头排序键并列、块序回退 category 字母序；③SPU 行本期无销售 → BLANK（空行防线，禁止删除）
6. **Sort Key 名次编码**：category 名次 × 1,000,000 + 组内名次，不再有"单行数值超过权重"的问题；唯一前提是单 category 内 SPU 数 < 1,000,000；DENSE 并列时排序键相同、行序不定（块归属与块序不受影响，业务可接受；要求并列行序确定需另行确认决胜键）
7. **候选上下文净化**：视觉级度量筛选器落地为 (category, spu_id) 跨列组合筛选——Rank / Sort Key 的候选集用 `REMOVEFILTERS(spu_id)` + category 等值条件（或两列整体 REMOVEFILTERS）净化，保留 framework / 渠道等外部筛选；禁止改回逐候选重建或只清一列的写法
8. **DAX 语法**：表达式内 VAR 块必须以 RETURN 结束才能接表达式——嵌套分支内声明 VAR 后漏写 RETURN 会报误导性的"找不到名称 _Xxx"
9. **predictive_buy 类型口径**：字段为整数类型（Nullable(Int32)，值 1 / 0 / NULL），DAX 按整数字面量比较（1 → "Y"、0 → "N"、NULL 空）——禁止 String 比较
10. **inv 桥接为 TREATAS spu_id 单列**：本模块行粒度单一（category + spu_id，桥接锚点 spu_id）；期末日期 = end period 最后一天，直接读 SELECTEDVALUE(Slicer_Time_Frame_Max_This[TimeFrame_Max]) 单日过滤；inv_spu 表需建立与原 inv 表同款的外部维度关系（Slicer_Framework 等），否则库存侧丢失切片器收窄
11. **framework 前置筛选传导**：Slicer_Framework 与两张事实表一对多关联，framework = 'Foundation' 经关系自动传导双表，DAX 不显式处理
12. **渠道口径不对称**：Platform / Store 切片器仅作用于 trade 侧（SLS 系列指标 + Top3 候选数量）；inv_spu 表无渠道字段，库存侧指标（EOH / Weeks Cover）全量口径——模型物理限制，业务需知悉
13. **Weeks Cover 字段直读**：数仓预计算 weeks_cover 字段，取 end period 最后一天（快照日）该 spu 的值，防御性 MAX（快照日每 spu 单行时退化为行值）；快照日无对应表行 / 字段 NULL → Value 返回 0（页面绑定 Value）；OPP 条件 3 判定用的是 Rank / Qualify 内的 weeks_cover 直读，仍按 BLANK 处理；与 Item Stockout 模块同款调整
14. **net_sales_amt 列来源**：模型内为 Power Query 行级计算列（ROUND(product_qty × sales_price, 6)），数据库无此列——测试 SQL 验证时按行级乘积还原
15. **币种**：SLS Amt / Price 为 currency 类（Value 层 ÷ 汇率换算；Price 在度量内拼币种符号，SLS Amt Display 层拼符号——页面当前绑定 SLS Amt Value，显示纯数字）；Top3 排名与 Sort Key 使用 SLS Units 数量聚合（不涉及币种）
16. **总计行为**：总计行不做特判，交由表格视觉对象默认生成（总计行 category / spu_id 为 BLANK，Rank / Sort Key 返回 BLANK，属性度量返回 "-"，数值指标为全量聚合）；需总计 = 展示行之和时关闭总计行
17. **口径与语法**：口径文档中定义的所有指标必须遵守其数据类型与数据格式，与解决方案存在争议时一切以口径文档为准；DAX 文本常量使用双引号，单引号仅用于表名，列名使用方括号
18. **性能结构**：度量筛选器架构下 Rank 对全部 (category, spu_id) 行组求值为固有成本——本期无销售行组经 `__CurrentUnits` BLANK 短路（VAR 惰性求值），有销售行组 RANKX 候选集走 category 级 SE 缓存；SPU 粒度下行组数远小于 SKU；若仍卡顿：定位手段为性能分析器 → 复制 DAX 查询看 SE / FE 耗时占比，递进方案为建 (dt, category, spu_id) 粒度聚合表或源侧预计算 Top3
19. **空值显示规则（v3.1）**：表格同时含数值列与文本列，不能挂「空值变 0」计算组（计算组对文本列同样生效，会把属性列的空值也变成 0），空值改在度量值内按类型处理（与 Item Stockout 模块同款）：
    - **EOH 取数字段**：`s02_inventory_stock_sales_detail_d_spu[inv_qty]`（库存数量），不再是 `stock_inv_qty`；`Top SKUs EOH Value` / `Top SKUs EOH Display` 与 OPP 的 Qualify / Rank / Sort Key 内全部 SUM 同步改字段
    - **数值类 Value 空值返回 0**（`COALESCE(__Result, 0)`）：SLS Amt / SLS Units / EOH / Weeks Cover，表格直接绑定 Value，列格式用三段数字格式（正数;负数;零）
    - **文本类属性度量空值返回 "-"**（`IF(LEN(__Result) = 0, "-", __Result)`）：SPU ID / Product Photo / Product Type / Predictive Buy，文本类不做 Display；CONCATENATEX 没有可拼接的值时返回空白，写 `COALESCE(__Result, "-")` 同样有效，两种写法结果相同（`COALESCE("", "-")` 不会替换空字符串，但这里不会出现这种情况）
    - **Price 空值显示 币种符号 & 0**（`IF(LEN(__Result) = 0, __CurrencySymbol & "0", __Result)`，如 ¥0 / $0）：价格为金额类属性，与 md_price 为 0 的行显示一致
    - **四个 Display 度量值页面未使用，保留作扩展**：空值按 0 显示（金额 → 币种符号 & 0，数量 / 周数 → "0"），原 "-" 写法以注释保留（两套写法二选一），并处理极小负值（负数四舍五入后为 0 时补负号）；Value 已补 0，Display 的空值分支当前不会触发
    - **Top3 筛选与排序不受补 0 影响**：`Top SKUs SKU Rank` / `Top SKUs Sort Key` 的数量与空行拦截用各自度量内的 SUM(product_qty)，不引用 `Top SKUs SLS Units Value`；这两个度量必须继续对无销售行返回 BLANK，禁止补 0
