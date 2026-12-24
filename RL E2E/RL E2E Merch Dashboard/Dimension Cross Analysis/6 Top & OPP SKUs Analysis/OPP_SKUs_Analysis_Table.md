# OPP_SKUs_Analysis_Table 解决方案（OPP 部分）

> **版本**: v3.1（EOH 取数字段改为 inv_qty：OPP SKUs Qualify / SKU Rank / Sort Key 内全部 SUM(inv_qty)（排序依据、条件 4 判定值与分组均值）；展示列改为绑定 Top SKUs 数值类 Value（空值返回 0，三段数字格式），文本类属性列空值显示 "-"，Price 空值显示 币种符号 & 0，见 §4.4 / 注意事项 25。度量名称全部不变。逐次修改点见 changelog.md，本文只描述当前实现）
> v3.0——AXC 颗粒度：行维度 category + spu_id（页面列名 AXC），五项资格判定与资格集合内 EOH Top3 均为 SPU 粒度；库存类取数源切换为 SPU 预聚合表 s02_inventory_stock_sales_detail_d_spu；条件 2 ST% 销售侧分子整表移除 Platform / Store 两张渠道维度表（全渠道，与库存侧对齐）；Sort Key 为名次编码 = category 名次 × 1,000,000 + 组内名次
> **模块**: RL E2E Merch Dashboard - Dimension Cross Analysis Tab - Top & OPP SKUs Analysis（OPP 部分）
> **关联口径**: 口径文档/口径Markdown格式/Dimension Cross Analysis.md - 子模块九模块说明（OPP 定义 + 参与判断的计算：launch_time / ST%（金额））+ §40 Weeks Cover / §41 SLS Units / §42 EOH；§40~§42 与属性列口径同 Top 部分复用
> **数据底表（库存为主）**: s02_inventory_stock_sales_detail_d_spu（SPU 粒度预聚合表，快照日每 spu 单行——排序依据 inv_qty / 资格判定 launch_time / brand / ax_class / msrp_inv_amt / weeks_cover 同表直聚合或直读）
> **数据底表（销售/属性类）**: s02_trade_sku_data_d（ST% 销售侧 + Top3 排除集排名基准 SLS Units + 属性列取值）
> **关联维度**: Slicer_Time_Frame_Min_This / Max_This（时间，断开维度）；Slicer_Framework（framework 一对多关系，前置筛选 'Foundation' 自动传导双表）；Slicer_Platform_Selection / Slicer_Store_Name（一对多关系，ST% 销售侧整表移除）；Slicer_Currency_Selection（币种，断开维度）
> **筛选影响范围**: dt（断开维度，DAX 显式筛选）+ framework 前置筛选 + Platform / Store Name（模型关系自动传导，仅 Top3 排除集与展示列受影响）+ 其余与两张事实表已建关系的商品维度切片器

---

## 1. 需求理解

### 1.1 模块定位与视觉对象结构

Top & OPP SKUs Analysis 板块含 TOP 与 OPP 两部分，经页面按钮 + 书签切换显隐（不在度量值范围）。本方案覆盖 **OPP 部分**：单张平铺表格，前置筛选 framework = 'Foundation'，行 = category + spu_id（AXC）组合，先按五项资格条件过滤出「机会 SPU」（低售罄、高库存、慢周转的新上架商品，且排除 Top 表 Top3 SPU），再在**资格 SPU 集合内**按 EOH（在库库存数量，快照日时点）降序取每个 category 的 Top3：

| 配置项           | 内容                                                                                                                 |
| ---------------- | -------------------------------------------------------------------------------------------------------------------- |
| 视觉对象类型     | 表格（平铺，无层级小计，总计行交由视觉对象默认生成）                                                                 |
| 字段井（行字段） | s02_trade_sku_data_d[category]、s02_trade_sku_data_d[spu_id]（页面列名 AXC，与 Top 表格同构）                      |
| 值区域（属性列） | AXC / Product Photo / Product Type / Price / Predictive Buy（复用 Top SKUs 度量，见 §4.4）                           |
| 值区域（指标列） | EOH / SLS Units / Weeks Cover（复用 Top SKUs 数值类 Value，空值返回 0）+ Sort Key（行排序依据）                        |
| 视觉级筛选器     | framework = 'Foundation'（前置）+ **OPP SKUs SKU Rank 大于 0 且 小于或等于 3（资格 + Top3 单通道）** + 空白键排除 |
| 行排序           | OPP SKUs Sort Key 升序（category 块按 EOH 降序 + 块内 SPU 按 EOH 降序，名次编码）                                   |

- **以库存表为主**：排序依据指标（EOH = sum(inv_qty)）与资格判定的库存侧（launch_time / brand / ax_class / msrp_inv_amt / stock / weeks_cover）全部取自 s02_inventory_stock_sales_detail_d_spu——库存侧判定**同表直聚合 / 直读，无需桥接**；仅销售侧标量（净销售金额）与 Top3 排除集排名基准（SLS Units）取自 trade 表
- **行字段沿用 trade 字段**：与 Top 表格同构（行字段双列 trade[category] + trade[spu_id]），展示指标与属性列度量直接复用 Top SKUs 系列（行字段筛选自动传导 trade 侧聚合）；库存指标经 TREATAS 桥接
- **资格筛选与 Top3 单通道**：五条件判定内嵌 OPP SKUs SKU Rank 度量，视觉级仅挂 Rank 一条度量筛选器；Qualify 度量保留作对数 / 调试，不挂视觉（两条度量筛选器并行会触发内存不足，禁止恢复）

### 1.2 OPP 资格判定规则（五条件）

在外部切片器（framework 等）+ 时间筛选下，当前行 SPU 须**同时满足**以下五项（条件 1~4 判定值与均值的比较方向为口径核心，任一不成立即无资格；条件 5 为 SPU 级集合排除）：

| #   | 条件             | SPU 判定值                                                                                                  | 比较对象（均值）——现在的"全部"均指全部 SPU                                                           | 数据源                          |
| --- | ---------------- | ----------------------------------------------------------------------------------------------------------- | ---------------------------------------------------------------------------------------------------- | ------------------------------- |
| 1   | 上架超 2 周      | launch_time（String 转日期）：上架日期至 end period 最后一天的天数                                          | > 14 天（严格大于）                                                                                   | inv_spu[launch_time]（快照日行） |
| 2   | 售罄率低于均值   | ST% = SLS Amt / (SLS Amt + msrp_inv_amt)（销售侧 this period 全渠道区间，库存侧快照日，金额口径）            | 全部 SPU 比值均值 = sum(SLS Amt) / (sum(SLS Amt) + sum(msrp_inv_amt))（比值均值，先求总和再相除）    | trade + inv_spu                  |
| 3   | 周转周数高于均值 | weeks_cover 字段直读：快照日 MAX(weeks_cover)                                                               | 全部 SPU 算术平均 = 各 SPU 直读值 Σ ÷ 参与计算 SPU 数（BLANK 不参与分子分母）                        | inv_spu[weeks_cover]（快照日行） |
| 4   | 库存高于同组均值 | EOH = sum(inv_qty)（快照日）                                                                         | 同 Label & CLASS（brand + ax_class）分组均值 = 分组 EOH 合计 / 分组 SPU 个数                            | inv_spu（brand / ax_class 同表） |
| 5   | 非 Top Top3 SPU  | 当前 spu_id ∉ Top 表各 category 组内 SLS Units Top3 集合（SPU 级排除，非 category 级）                   | —（集合排除，无比较对象）                                                                             | trade（SLS Units，复用 Top 口径） |

大白话对照（判定值 vs 比较对象，帮助理解 DAX 里在比什么）：

| 条件 | 左边（当前 SPU）                            | 比较 | 右边（全部 / 同组）怎么算                                             | 举例                                              |
| ---- | ------------------------------------------- | ---- | --------------------------------------------------------------------- | ------------------------------------------------- |
| 1    | 快照日 − 上架日期（天数）                   | >    | 常数 14                                                               | 上架 30 天 → 30 > 14 通过                         |
| 2    | 本期 SLS Amt /（本期 SLS Amt + 吊牌库存金额）| <    | 全部 SPU 本期 SLS Amt 合计 /（合计 + 吊牌库存金额合计）——不是各行 ST% 的平均 | 行 20% vs 均值 35% → 通过                    |
| 3    | 该 SPU 的 weeks_cover                       | >    | 每个 SPU 各取 weeks_cover，再求平均（BLANK 的 SPU 不算）                | 8.5 vs 6.2 → 通过                                  |
| 4    | 该 SPU 的 EOH                               | >    | 同 Label + ax_class：EOH 合计 ÷ 该组 SPU 数                            | 500 vs 250 → 通过                                  |
| 5    | 该 spu_id 是否在 Top3 集合内                | 不在 | 每个 category 本期 SLS Units 最多的前 3 个 SPU                          | 不在 → 通过                                       |

口径细节：

- **条件 1**：launch_time 值形如 "2022-09-02 00:00:00.000"（String），取前 10 位转日期（DATEVALUE(LEFT(...,10))）；上架日期 BLANK 或无法解析 → 资格不成立；`__EndPeriodDate_This - __LaunchDate > 14`（严格大于 14 天）；SPU 下取 MAX(launch_time)（字符串取最晚上架日期）
- **条件 2 均值**：比值均值（先各自全量 sum 再相除），非 SPU 值的算术平均；trade 侧与 inv 侧的全量 sum 各自独立（两侧 SPU 域不必对齐——比值公式原始口径）
- **条件 2 渠道（全渠道）**：销售侧分子（当前行 ST% 与均值两处同步）整表 `REMOVEFILTERS('Slicer_Platform_Selection')`、`REMOVEFILTERS('Slicer_Store_Name')`——库存侧无渠道字段天然全渠道，销售侧不移除会造成分子被渠道收窄、分母全渠道的错配；只移除两张渠道维度表，禁止对事实表整表 REMOVEFILTERS（会连带清掉行字段与商品维度经关系传入的筛选）
- **条件 3 判定值与均值**：判定值 = 快照日该 SPU 的 MAX(weeks_cover)（与 Top 展示度量同源同款）；均值 = **算术平均**——各 SPU 先按同一逻辑取直读值，再聚合除以参与计算的 SPU 数（值 BLANK 的 SPU 不参与分子与分母，AVERAGEX 自动跳过）；均值域 = 外部筛选下 inv_spu 全部 SPU，与判定值同源同侧
- **条件 3 边界**：weeks_cover BLANK（快照日无 inv_spu 记录 / 字段 NULL）→ 判定值 BLANK → 严格大于比较不成立 → 资格不通过；零销售高库存 SPU 不被条件 3 天然排除（数仓预计算 weeks_cover 可为高值），是否放行取决于其余条件
- **条件 4 的分组与 SPU 个数**：分组键 = inv_spu[brand]（Label）+ inv_spu[ax_class]（CLASS）；分组 EOH 合计与 SPU 个数均为**快照日 inv 侧口径**（分组内有库存记录的 distinct spu 数）；SPU 的分组归属按其 inv_spu 快照日行的 brand / ax_class 取值
- **条件 5（Top Top3 排除）**：排除集 = Top 表格**实际展示行**的 spu 全体——各 category 组内 This Period SLS Units（SUM(product_qty)）降序 DENSE 排名 ≤ 3（含并列放行），且无数量 SPU 与空白 category 组不入集（对齐 Top 表空行防线）；排除为 **SPU 级**——Top3 SPU 不出现在 OPP 任何行，而非排除其所属 category（该 category 其余 SPU 正常参与）；Top3 排名口径跟随 Top 模块当前实现（基准 SLS Units，受渠道筛选），Top 口径再调整时本排除集必须同步
- ST%（金额口径）仅参与判定、不在前端展示（口径文档 §633 说明）；Weeks Cover / SLS Units / EOH 展示口径同 Top（§40~§42 复用）

### 1.3 Top3 与排序机制

- **Top3 行筛选**：在**资格 SPU 集合内**（已经条件 5 排除 Top Top3 SPU）按 category 分组、组内 EOH 降序取前三——视觉级「OPP SKUs SKU Rank 大于 0 且 小于或等于 3」度量筛选器（下界排除无资格的 BLANK 行），Rank 候选集限定资格通过的 SPU（与 Top 的全量组内排名不同，资格过滤内嵌于排名候选集）
- **SKU Rank**：RANKX 迭代器（候选集 = 当前 category 内资格 SPU 物化表），EOH 降序、DENSE 并列共享名次（含并列放行）
- **Sort Key（名次编码）**：`category 名次 × 1,000,000 + SPU 组内名次`，表格升序排列——category 块按快照日 EOH 合计降序（库存最大的 category 在最前）、块内 SPU 按 EOH 降序；唯一前提：单个 category 内 SPU 数 < 1,000,000。**分组表头上下文（spu_id 不在作用域）返回 category 名次 × 1,000,000**——块头升序 = 类别 EOH 降序（禁止恢复 spu 空白即 BLANK 的拦截写法）；**排除逻辑（条件 3 直读 / 条件 5 排除）落位资格与排名筛选层，排序键不感知**——被排除行不进入视觉，无排序求值
- **BLANK 防护（单通道）**：Rank 对无资格行（五条件任一不成立）返回 BLANK（「大于 0」排除）；Qualify 度量对无资格行返回 0（对数辅助，不挂视觉）

### 1.4 时间口径

| 口径                     | 时间范围                                                                                     | 适用指标                                                                                                      |
| ------------------------ | -------------------------------------------------------------------------------------------- | ------------------------------------------------------------------------------------------------------------- |
| This Period（区间类）    | dt ∈ [Slicer_Time_Frame_Min_This[TimeFrame_Min], Slicer_Time_Frame_Max_This[TimeFrame_Max]] | ST% 销售侧（全渠道）、Top3 排除集排名基准（SLS Units）、SLS Units 展示、属性"最新日期"判定                   |
| End Period（期末时点类） | end period 最后一天 = Slicer_Time_Frame_Max_This[TimeFrame_Max]（直接单日过滤）             | EOH（排序与判定）、launch 判定基准日、ST% 库存侧、**Weeks Cover（判定值直读 + 均值 + 展示复用 Top 直读）**  |

说明：

- 两张 s02 表日期字段均为 dt；期末时点为 end period 最后一天（Max_This 表 TimeFrame_Max，直接单日过滤），只取单日；该日快照缺数时判定值按空处理，不回退取范围内最近一天
- 全局均值（条件 2 / 3）与分组均值（条件 4）的时间口径与 SPU 判定值同口径（条件 2 销售侧 this period、库存侧快照日；条件 3 判定值与均值全量取自快照日）
- 属性字段"最新日期"以 This Period 区间内该组合实际最大 dt 为准（复用 Top 度量，同 Top §1.3 规则）

### 1.5 渠道与币种口径

- **条件 2 ST% 全渠道**：销售侧分子（行值与均值）整表移除 Platform / Store 两张渠道维度表，与库存侧（无渠道字段）对齐——条件 2 不再有渠道口径不对称
- **渠道仍作用于**：Top3 排除集 SLS Units（跟随 Top 表）与展示列 SLS Units / SLS Amt（跟随 Top 度量，trade 侧受渠道筛选）；库存侧指标（EOH / WC 判定值与均值 / ST% 库存侧）不受渠道筛选——模型物理限制，业务需知悉
- OPP 判定（ST% / WC / EOH / launch）均为数量与原始金额的比值或数量，不涉及币种换算；展示列复用 Top SKUs 度量（Price / 币种规则同 Top §1.5）
- framework = 'Foundation' 经一对多关系自动传导双表（framework 字段两表齐备），DAX 不显式处理

---

## 2. 现状分析

- inv_spu 表 `s02_inventory_stock_sales_detail_d_spu`（SPU 粒度预聚合表，dt 日快照，快照日每 spu 单行，取数源 = s02_inventory_stock_sales_detail_result_d 且 data_type = 'spu'）**字段齐备**（已逐一核对数据字典）：brand（Label）、ax_class、category、framework、launch_time（Nullable(String)，值形如 "2022-09-02 00:00:00.000"）、msrp_inv_amt（吊牌库存金额）、inv_qty（库存数量，EOH 口径）、weeks_cover（数仓预计算库存周转周数）——OPP 判定与排序的库存侧全部同表直聚合 / 直读，无桥接
- **建模前提**：inv_spu 表需建立与原 inv 表同款的外部维度关系（Slicer_Framework 等），否则库存侧丢失切片器收窄（Item Stockout 模块 SPU 分支已按此配置）
- trade 表 `s02_trade_sku_data_d`：net_sales_amt（PQ 行级列 ROUND(product_qty × sales_price, 6)）、product_qty（Top3 排除集排名基准 SLS Units）、category / spu_id / net_sales_amt 与属性字段齐备；ST% 销售侧需经 TREATAS 桥接（行字段筛选自动传导），Top3 排除集在 trade 侧按当前 category 物化
- 两张事实表无模型关系：trade 行筛选向 inv 传递经 TREATAS 单列桥接（同 Top §3.4）
- 资格判定所需的 brand / ax_class 取自 **inv_spu 表**（快照日行值）——trade 表虽有同名字段，但条件 4 的分组均值域在 inv 侧（EOH 同源），分组归属与均值口径保持同表一致
- weeks_cover 直读的防御性 MAX：快照日同 spu 多行时取 MAX（每 spu 单行下自然单值），字段 NULL / 无记录 → BLANK → 条件 3 不成立

---

## 3. 方案设计

### 3.1 度量值分层

```
Rank（资格 + Top3 单通道筛选 + 排名，1 个度量，自包含）
←  第 0 层（每行标量聚合）：空白键 / EOH / launch / ST% / WC
      判定——inv_spu 侧 TREATAS 桥接聚合 + trade 侧全渠道聚合 +
      全局均值（__T_St / __T_Inv / __WcBySpu，上下文跨行相同
      → SE 缓存共享）；任一不成立 → BLANK，候选表零物化
←  第 1 层（第 0 层通过后）：条件 4 分组均值（TREATAS(ROW) 4 次聚合）
←  第 2 层（仅资格候选行到达，同 category 缓存共享）：
      条件 5 排除集（当前 category 分组查询 + RANKX 内存排名）+
      资格集合候选表（__CandSpus / __InvAgg / __TradeAgg /
      __GrpAvg 各一次分组查询 + 内存匹配）→ RANKX 排名
←  视觉级筛选器「Rank 大于 0 且 小于或等于 3」：单通道一遍求值
↓
Qualify（对数 / 调试辅助，不挂视觉）
←  五条件判定当前行版（每行常数次聚合），用于核对资格
↓
Sort Key（行排序，1 个度量，名次编码）
←  category 名次 × 1,000,000 + 组内名次（[OPP SKUs SKU Rank]）
←  category 名次 = 各 category 快照日 EOH 合计降序的 DENSE 名次
←  分组表头 → category 名次 × 1e6（块序 EOH 降序）
←  SPU 行无资格 / 无库存 → BLANK（空行防线，禁止删除）
↓
展示指标（复用 Top SKUs 系列，见 §4.4；OPP 不新建展示度量）
←  数值类 Value（SLS Amt / SLS Units / EOH / Weeks Cover）空值返回 0，
      表格直接绑定 Value，列格式用三段数字格式
←  表格同时含数值列与文本列，不挂「空值变 0」计算组（会把文本列也变成 0）
←  文本类（4 个属性度量：SPU ID / Product Photo / Product Type / Predictive Buy）
      空值返回 "-"，直接进表格；Price 为金额类属性，空值显示 币种符号 & 0
←  展示层补 0 只影响展示：资格判定 / 排名 / 排序键在本模块 Qualify / Rank /
      Sort Key 内自行聚合，不引用 Top SKUs 的 Value 度量
```

### 3.2 行筛选机制

每个表格视觉对象配置四条视觉级筛选器：

| 筛选器                          | 类型       | 条件                     | 作用                                                                                      |
| ------------------------------- | ---------- | ------------------------ | ----------------------------------------------------------------------------------------- |
| Slicer_Framework[framework]     | 列筛选器   | = Foundation             | 前置筛选（用户配置）——经一对多关系自动传导双表                                           |
| OPP SKUs SKU Rank               | 度量筛选器 | 大于 0 且 小于或等于 3   | **资格 + Top3 单通道**——五条件内嵌 Rank 度量，非资格行 Rank 为 BLANK（「大于 0」排除）    |
| s02_trade_sku_data_d[category]  | 列筛选器   | 不为空                   | 排除空白 category 组                                                                      |
| s02_trade_sku_data_d[spu_id]    | 列筛选器   | 不为空                   | 排除空白主键行（Rank 对空白键返回 BLANK 已被上条排除，此条双保险）                        |

机制说明：

- **「大于 0 且 小于或等于 3」是正确配置**：等价于「介于 1 与 3」——下界把无资格的 BLANK 行排除（数值筛选中 BLANK 视为 0，单用「小于或等于 3」会放行无资格行）；资格过滤与 Top3 截断都在 Rank 度量内部完成，不需要另挂 Qualify 筛选器
- **单通道（内存不足根治）**：「Qualify = 1」+「Rank 介于 1 与 3」双度量筛选器会迫使引擎对全部 (category, spu) 分组跑两遍完整度量求值，全表行组规模下 FE 物化叠加 → 内存不足；五条件判定内嵌 Rank，一遍求值完成资格过滤 + Top3 排名，**禁止恢复 Qualify 筛选器双通道**
- **判定分层惰性短路**：第 0 层每行标量聚合（空白键 / EOH / launch / ST% / WC）任一不成立 → BLANK，候选表零物化；第 1 层条件 4 分组均值；第 2 层（仅资格候选行到达）条件 5 排除集 + 资格集合候选表 + RANKX——非资格行（绝大多数）成本从重表物化降到标量聚合
- **Top3 必须在资格集合内取**：口径为「通过条件 1~5 的 SPU 中按 EOH 取 Top3」——Rank 候选集内嵌资格过滤（先 FILTER 资格再排名），非「全量排名后再过滤」
- **Qualify 度量角色**：保留不删除（名称不变），仅作对数 / 调试（临时拖入表格核对资格判定），**不挂视觉级筛选器**

### 3.3 资格判定口径细化

**全局均值（条件 2 / 3）**：

- 条件 2 trade 侧全量：`CALCULATE(SUM(net_sales_amt), REMOVEFILTERS(trade[category], trade[spu_id]), REMOVEFILTERS(两张渠道维度表), dt 区间)`——**两列整体清除**：视觉级 Rank 筛选器落地为 (category, spu_id) 跨列组合筛选，不清除会把均值收窄为当前行自身（判定恒不成立）；**渠道维度表整表移除**：全渠道分子与库存侧对齐；framework 等其余外部筛选保留
- 条件 2 inv 侧全量：`CALCULATE(SUM(msrp_inv_amt), inv_spu[dt] = 快照日)`——组合筛选落在 trade 列上，不影响 inv 聚合；外部切片器（framework 等已建关系）自动传导
- 条件 2 均值 = 比值均值（两侧各自全量 sum 后相除），两侧 SPU 域独立（原始口径）
- **条件 3 均值**：inv_spu 侧 `SUMMARIZE(inv_spu, spu_id) + @Wc = MAX(weeks_cover)`（快照日）一次分组物化 + `AVERAGEX(@Wc)`——各 SPU 直读值（与判定值同逻辑）求算术平均，自动跳过 BLANK 行（BLANK 不参与分子分母，参与计算 SPU 数 = 快照日 weeks_cover 非 BLANK 的 distinct spu 数）；上下文 = 快照日 + 外部筛选，跨行相同 → SE 缓存共享；组合筛选落在 trade 列上不影响 inv 聚合，无需 REMOVEFILTERS

**分组均值（条件 4）**：

- 分组键 = inv_spu[brand] + inv_spu[ax_class]；分组 EOH 合计 = `CALCULATE(SUM(inv_spu[inv_qty]), inv_spu[dt] = 快照日, TREATAS(ROW(brand, ax_class), inv_spu[brand], inv_spu[ax_class]))`
- 分组 SPU 个数 = 快照日该分组内有库存记录的 distinct spu 数（`DISTINCTCOUNT(inv_spu[spu_id])` 同上下文）
- SPU 的分组归属 = 该 spu 快照日行的 brand / ax_class（TREATAS(VALUES(trade[spu_id]), inv_spu[spu_id]) 桥接取值）

**Top Top3 排除集（条件 5，按当前 category 构建）**：

- 候选物化：`CALCULATETABLE(SUMMARIZE(trade, spu_id, "@Units", SUM(product_qty)), REMOVEFILTERS(spu_id), category = 当前行 category, dt 区间)`——一次**当前 category** 分组查询（spu→category 一一对应下与全类目构建等价——Top3 spu 归属唯一 category，跨类目无交集；若数据存在同一 spu 跨多 category，需回退全类目构建）
- 组内排名：候选先 FILTER 排除 Units BLANK，ADDCOLUMNS 内存 RANKX 按 Units 降序 DENSE 排名（与 Top 模块 Top SKUs SKU Rank 同构）
- 排除集 = `SELECTCOLUMNS(FILTER(排名表, Rank ≤ 3), "@TopSpu", spu_id)`——含并列放行（DENSE ≤3 可多于 3 行，与 Top 表展示一致）；无数量 SPU 不入集（对齐 Top 表空行防线）
- 判定：`NOT CONTAINSROW(排除集, 当前行 spu_id)`——SPU 级排除（Top3 SPU 不出现在 OPP 任何行，非排除其所属 category）

**候选表物化（Rank 度量内，每 category 一次、缓存共享）**：

| 物化表         | 结构                                                                                                                      | 成本                     |
| -------------- | ------------------------------------------------------------------------------------------------------------------------- | ------------------------ |
| __CandSpus     | 当前 category **全部** SPU（VALUES + 等值条件，**不滤 dt**——对齐视觉行域：行组不受 dt 筛选，候选域滤 dt 会掏空零销售 category 候选表 → RANKX 全 1） | 一次值域查询             |
| __InvAgg       | SUMMARIZE(inv_spu, spu_id, brand, ax_class) 分组 + ADDCOLUMNS 扩展（@EOH / @InvAmt / @Wc / @Launch）——快照日 + TREATAS 候选集，一次分组查询 | 一条 SE 查询（库存为主） |
| __GrpAvg       | SUMMARIZE(inv_spu, brand, ax_class) 分组 + ADDCOLUMNS 扩展（@GrpEOH / @GrpCnt）——快照日全量，一次分组查询（几十行级）         | 一条 SE 查询             |
| __TopSet       | trade 当前 category (spu_id, @Units) 一次分组查询 + RANKX 内存排名 ≤ 3（同 Qualify 排除集，按当前 category 构建）          | 一条 category 级 SE 查询 |
| __TradeAgg     | trade 候选集 (spu_id, @StAmt) 一次分组查询（@StAmt 为全渠道本期 SLS Amt；REMOVEFILTERS(spu_id) 防当前行筛选泄漏）            | 一条 SE 查询             |
| __CandTable    | __InvAgg + ADDCOLUMNS：@StAmt（MAXX 匹配 __TradeAgg，纯内存查找）+ @GrpAvgEOH（MAXX 匹配 __GrpAvg）                         | 纯内存匹配               |
| __Qualified    | FILTER(__CandTable, 五条件)——资格候选集                                                                                   | 纯内存过滤               |

- 全部物化表统一写法：「SUMMARIZE 仅分组列 + CALCULATETABLE(ADDCOLUMNS(..., CALCULATE(...)), 筛选参数)」分组/扩展分离——传统 SUMMARIZE 扩展列在 CALCULATETABLE + TREATAS 组合下求值上下文脆弱，扩展列值一旦成 BLANK，资格 FILTER 筛光全部候选 → 空表 → RANKX 全 1
- 判定在 FILTER 内以除法比较直接书写（DIVIDE 边界清晰：分母 0 / BLANK → BLANK → 比较不成立）；条件 5 以 `NOT CONTAINSROW(__TopSet, spu)` 排除；Qualify 度量与 Rank 候选判定**逻辑同构**（两处代码需同步维护，见注意事项 3）

### 3.4 度量值命名与组织

- 命名规则：模块前缀 `OPP SKUs` + 用途（Qualify / SKU Rank / Sort Key）；展示指标复用 Top SKUs 系列度量（命名不变，列头在视觉对象中可重命名）
- Display Folder：`Top & OPP SKUs Analysis\OPP\Qualify`、`Top & OPP SKUs Analysis\OPP\Rank`（与 Top 部分度量隔离）
- 度量值统一存放于 `_Measures` 隐藏表

---

## 4. 度量值实现

### 4.1 OPP SKUs Qualify（资格判定，对数 / 调试辅助，不挂视觉）

```dax
OPP SKUs Qualify =
// ========================================
// 度量值: OPP SKUs Qualify
// 中文名: OPP 资格判定（五条件，对数 / 调试辅助）
// Display Folder: Top & OPP SKUs Analysis\OPP\Qualify
// 用途: 当前行 SPU 是否为 OPP 机会商品——五条件全通过返回 1，否则 0。
//       仅作对数 / 调试（临时拖入表格核对某行资格），不挂任何视觉级筛选器——
//       表格的资格过滤 + Top3 排名由 [OPP SKUs SKU Rank] 一个度量单通道完成
// 依赖: Slicer_Time_Frame_Min_This[TimeFrame_Min] / Slicer_Time_Frame_Max_This[TimeFrame_Max]
//       （期末日期 = end period 最后一天，直接单日过滤）
// 五条件（当前行 SPU 必须全部满足；判定逻辑与 [OPP SKUs SKU Rank] 同构，改口径两处同步）:
//   1 上架超 2 周: 快照日 - 上架日期 > 14 天（上架日期 = inv_spu[launch_time] 前 10 位转日期）
//   2 ST% 低于均值: 当前 SPU ST% < 全部 SPU 的比值均值（见下方注释 2）
//   3 周转周数高于均值: 当前 SPU weeks_cover > 全部 SPU weeks_cover 算术平均
//   4 EOH 高于同组均值: 当前 SPU EOH > 同 brand + ax_class 分组的 (EOH 合计 / SPU 数)
//   5 非 Top Top3: 当前 spu_id 不在 Top 表各 category 的 SLS Units Top3 集合内
// ========================================

// ── This Period 时间区间（销售侧）──
VAR __PeriodMin = SELECTEDVALUE(Slicer_Time_Frame_Min_This[TimeFrame_Min])
VAR __PeriodMax = SELECTEDVALUE(Slicer_Time_Frame_Max_This[TimeFrame_Max])

// ── 期末日期：end period 最后一天 = Max_This 表 TimeFrame_Max（直接单日过滤）──
VAR __EndPeriodDate_This = SELECTEDVALUE(Slicer_Time_Frame_Max_This[TimeFrame_Max])

// ── 当前行分组值 ──
VAR __CurrentCategory = SELECTEDVALUE('s02_trade_sku_data_d'[category])
VAR __CurrentSpuId = SELECTEDVALUE('s02_trade_sku_data_d'[spu_id])

// ── 当前 SPU 判定值 ──
// 库存侧：TREATAS spu_id 单列桥接（两表无模型关系），快照日单日
VAR __SpuFilter =
    TREATAS(
        VALUES('s02_trade_sku_data_d'[spu_id]),
        's02_inventory_stock_sales_detail_d_spu'[spu_id]
    )
VAR __EOH =
    CALCULATE(
        SUM('s02_inventory_stock_sales_detail_d_spu'[inv_qty]),
        __SpuFilter,
        's02_inventory_stock_sales_detail_d_spu'[dt] = __EndPeriodDate_This
    )
VAR __InvAmt =
    CALCULATE(
        SUM('s02_inventory_stock_sales_detail_d_spu'[msrp_inv_amt]),
        __SpuFilter,
        's02_inventory_stock_sales_detail_d_spu'[dt] = __EndPeriodDate_This
    )
VAR __SpuWc =
    CALCULATE(
        MAX('s02_inventory_stock_sales_detail_d_spu'[weeks_cover]),
        __SpuFilter,
        's02_inventory_stock_sales_detail_d_spu'[dt] = __EndPeriodDate_This
    )
VAR __Launch =
    CALCULATE(
        MAX('s02_inventory_stock_sales_detail_d_spu'[launch_time]),
        __SpuFilter,
        's02_inventory_stock_sales_detail_d_spu'[dt] = __EndPeriodDate_This
    )

// 销售侧：本期 SLS Amt，全渠道——库存侧无渠道字段，分子整表移除两张渠道维度表对齐
VAR __StAmt =
    CALCULATE(
        SUM('s02_trade_sku_data_d'[net_sales_amt]),
        REMOVEFILTERS('Slicer_Platform_Selection'),
        REMOVEFILTERS('Slicer_Store_Name'),
        's02_trade_sku_data_d'[dt] >= __PeriodMin,
        's02_trade_sku_data_d'[dt] <= __PeriodMax
    )

// ── 条件 1：上架日期（String 前 10 位转日期；BLANK / 解析失败容错）──
VAR __LaunchDate = IFERROR(DATEVALUE(LEFT(__Launch, 10)), BLANK())

// ── 条件 2 均值：全部 SPU 比值均值 ──
// trade 侧全量（REMOVEFILTERS 两列清除行筛选与视觉级组合筛选 + 全渠道）
VAR __T_St =
    CALCULATE(
        SUM('s02_trade_sku_data_d'[net_sales_amt]),
        REMOVEFILTERS('s02_trade_sku_data_d'[category], 's02_trade_sku_data_d'[spu_id]),
        REMOVEFILTERS('Slicer_Platform_Selection'),
        REMOVEFILTERS('Slicer_Store_Name'),
        's02_trade_sku_data_d'[dt] >= __PeriodMin,
        's02_trade_sku_data_d'[dt] <= __PeriodMax
    )
// inv 侧全量（快照日单日；trade 列组合筛选不影响 inv 聚合）
VAR __T_Inv =
    CALCULATE(
        SUM('s02_inventory_stock_sales_detail_d_spu'[msrp_inv_amt]),
        's02_inventory_stock_sales_detail_d_spu'[dt] = __EndPeriodDate_This
    )
// 均值 = 全部 SPU 的 ST%（合计销售 / (合计销售 + 合计库存金额)），非各行 ST% 的平均
VAR __AvgSt = DIVIDE(__T_St, __T_St + __T_Inv)

// ── 条件 3 均值：全部 SPU weeks_cover 算术平均 ──
// 各 SPU 直读值（MAX(weeks_cover)，与判定值同逻辑）一次分组查询物化后 AVERAGEX
// ——自动跳过 BLANK 行；上下文 = 快照日 + 外部筛选，跨行相同 → SE 缓存共享
VAR __WcBySpu =
    CALCULATETABLE(
        ADDCOLUMNS(
            SUMMARIZE(
                's02_inventory_stock_sales_detail_d_spu',
                's02_inventory_stock_sales_detail_d_spu'[spu_id]
            ),
            "@Wc", CALCULATE(MAX('s02_inventory_stock_sales_detail_d_spu'[weeks_cover]))
        ),
        's02_inventory_stock_sales_detail_d_spu'[dt] = __EndPeriodDate_This
    )
VAR __AvgWc = AVERAGEX(__WcBySpu, [@Wc])

// ── 条件 4 分组均值：SPU 分组归属（inv_spu 快照日行的 brand / ax_class）──
VAR __MyBrand =
    CALCULATE(
        MAX('s02_inventory_stock_sales_detail_d_spu'[brand]),
        __SpuFilter,
        's02_inventory_stock_sales_detail_d_spu'[dt] = __EndPeriodDate_This
    )
VAR __MyAx =
    CALCULATE(
        MAX('s02_inventory_stock_sales_detail_d_spu'[ax_class]),
        __SpuFilter,
        's02_inventory_stock_sales_detail_d_spu'[dt] = __EndPeriodDate_This
    )
VAR __GrpFilter =
    TREATAS(
        ROW("@B", __MyBrand, "@A", __MyAx),
        's02_inventory_stock_sales_detail_d_spu'[brand],
        's02_inventory_stock_sales_detail_d_spu'[ax_class]
    )
VAR __GrpEOH =
    CALCULATE(
        SUM('s02_inventory_stock_sales_detail_d_spu'[inv_qty]),
        's02_inventory_stock_sales_detail_d_spu'[dt] = __EndPeriodDate_This,
        __GrpFilter
    )
VAR __GrpCnt =
    CALCULATE(
        DISTINCTCOUNT('s02_inventory_stock_sales_detail_d_spu'[spu_id]),
        's02_inventory_stock_sales_detail_d_spu'[dt] = __EndPeriodDate_This,
        __GrpFilter
    )
// 分组均值 = 同 Label + ax_class 的 EOH 合计 ÷ 该组 SPU 数
VAR __GrpAvgEOH = DIVIDE(__GrpEOH, __GrpCnt)

// ── 条件 5：Top Top3 排除集（按当前 category 构建）──
// 排除集 = 当前 category 组内 SLS Units 降序 DENSE 排名 ≤ 3 的 spu
// （无数量 SPU 不入集，对齐 Top 表实际展示行；口径跟随 Top 模块，Top 调整须同步）
VAR __TopCandSpus =
    CALCULATETABLE(
        ADDCOLUMNS(
            SUMMARIZE(
                's02_trade_sku_data_d',
                's02_trade_sku_data_d'[spu_id]
            ),
            "@Units", CALCULATE(SUM('s02_trade_sku_data_d'[product_qty]))
        ),
        REMOVEFILTERS('s02_trade_sku_data_d'[spu_id]),
        's02_trade_sku_data_d'[category] = __CurrentCategory,
        's02_trade_sku_data_d'[dt] >= __PeriodMin,
        's02_trade_sku_data_d'[dt] <= __PeriodMax
    )
VAR __TopCand = FILTER(__TopCandSpus, NOT ISBLANK([@Units]))
VAR __TopSet =
    SELECTCOLUMNS(
        FILTER(
            ADDCOLUMNS(
                __TopCand,
                "@Rank", RANKX(__TopCand, [@Units], , DESC, DENSE)
            ),
            [@Rank] <= 3
        ),
        "@TopSpu", 's02_trade_sku_data_d'[spu_id]
    )
VAR __NotInTop = NOT CONTAINSROW(__TopSet, __CurrentSpuId)

// ── 五条件判定（除法比较：分母 0 / BLANK → BLANK → 比较不成立）──
VAR __PassLaunch =
    NOT ISBLANK(__LaunchDate)
        && (__EndPeriodDate_This - __LaunchDate) > 14
VAR __PassSt = DIVIDE(__StAmt, __StAmt + __InvAmt) < __AvgSt
VAR __PassWc =
    NOT ISBLANK(__SpuWc) && __SpuWc > __AvgWc
VAR __PassEoh =
    NOT ISBLANK(__EOH) && NOT ISBLANK(__GrpAvgEOH)
        && __EOH > __GrpAvgEOH

RETURN
    IF(
        NOT ISBLANK(__CurrentCategory) && LEN(TRIM(__CurrentCategory)) > 0
            && NOT ISBLANK(__CurrentSpuId) && LEN(TRIM(__CurrentSpuId)) > 0
            && __NotInTop
            && __PassLaunch && __PassSt && __PassWc && __PassEoh,
        1,
        0
    )
```

### 4.2 OPP SKUs SKU Rank（资格集合内组内排名，Top3 筛选依据）

```dax
OPP SKUs SKU Rank =
// ========================================
// 度量值: OPP SKUs SKU Rank
// 中文名: 资格 SPU 集合内 category 组内 EOH 排名（Top3 筛选依据，度量名称沿用）
// Display Folder: Top & OPP SKUs Analysis\OPP\Rank
// 用途: 当前行 spu_id（AXC）通过五项资格条件后，在其 category 的「资格 SPU 集合」
//       内按快照日 EOH（sum(inv_qty)）降序的名次；视觉筛选器「大于 0 且
//       小于或等于 3」取每类资格 SPU 的前三。无资格行返回 BLANK，不占名次
// 依赖: Slicer_Time_Frame_Min_This[TimeFrame_Min] / Slicer_Time_Frame_Max_This[TimeFrame_Max]
//
// ── 五项资格条件（当前行 SPU 必须全部满足）──
//   条件 1 上架超 2 周: 快照日 - 上架日期 > 14 天
//        上架日期 = inv_spu[launch_time]（String，形如 2022-09-02 00:00:00.000）前 10 位转日期
//        BLANK / 无法解析 → 不通过（IFERROR 容错）
//   条件 2 ST% 低于均值（金额口径，全渠道）:
//        当前 SPU ST% = 本期 SLS Amt / (本期 SLS Amt + 快照日吊牌库存金额)
//        均值         = 全部 SPU 本期 SLS Amt 合计 / (合计 + 快照日吊牌库存金额合计)
//        ——比值均值：先各自求总和再相除，不是各行 ST% 的平均
//        举例: 行卖了 100、库存 400 → 20%；全部合计卖 3000、库存 12000 → 20%
//              20% < 20% 不成立 → 不通过（严格小于才通过）
//        渠道: 销售金额分子整表移除 Platform / Store 两张切片器表（全渠道），
//              与无渠道字段的库存侧对齐——行值与均值两处同步
//   条件 3 周转周数高于均值: 当前 SPU weeks_cover > 全部 SPU 的 weeks_cover 算术平均
//        ——每个 SPU 先取快照日 weeks_cover，再对这些值求平均（BLANK 的 SPU 不参与）
//   条件 4 EOH 高于同组均值: 当前 SPU EOH > 同 brand + ax_class 分组的
//        (EOH 合计 / 该组 SPU 数)——分组归属取该 SPU 快照日行的 brand / ax_class
//        举例: 行 EOH 500；分组 EOH 合计 5000 / SPU 数 20 = 250 → 500 > 250 通过
//   条件 5 非 Top Top3: 当前 spu_id 不在 Top 表各 category 的 SLS Units Top3 集合内
//        ——排除集按当前 category 构建（本期 SLS Units 降序 DENSE ≤ 3，含并列）
//
// ── 求值分层（为性能：便宜的判定先做，任一不成立立即返回 BLANK）──
//   第 0 层（每行标量聚合）: 空白键 / EOH / 条件 1 / 条件 2 / 条件 3
//   第 1 层: 条件 4 分组均值
//   第 2 层（仅前四关都过的行到达）: 条件 5 排除集 + 资格集合候选表 + RANKX
//   ——只有资格候选行才物化候选表，非资格行不触发；候选表求值上下文只含
//      category + 外部筛选，同 category 各行共享 SE 缓存
// ── 候选域（和谁比）──
//   __CandSpus = 当前 category 内全部 SPU（VALUES，不滤 dt）——时间切片器是断开维度，
//   表格行组不受 dt 筛选，本期零销售的 SPU 照常显示，候选域必须与行域一致；
//   否则零销售 category 的候选表为空 → RANKX 空表对全行返回 1、Top3 截断失效
//   dt 只约束 __TradeAgg（@StAmt 本期口径，无记录候选 BLANK → ST% = 0 < 均值，
//   与行级判定一致）与 __TopCandSpus（排除集本期 SLS Units 口径）
// ── 全局均值的净化 ──
//   trade 侧全量（条件 2 分子）REMOVEFILTERS(category, spu_id 两列) 清除行筛选与
//   视觉级组合筛选（否则均值被收窄为当前行自身）；排除集构建 = REMOVEFILTERS(spu_id)
//   + category 等值（等值覆盖组合筛选 category 部分、REMOVEFILTERS 清除 spu 部分）；
//   inv_spu 侧聚合不受 trade 列筛选影响（两表无关系）
// ========================================

// ── This Period 时间区间（销售侧）──
VAR __PeriodMin = SELECTEDVALUE(Slicer_Time_Frame_Min_This[TimeFrame_Min])
VAR __PeriodMax = SELECTEDVALUE(Slicer_Time_Frame_Max_This[TimeFrame_Max])

// ── 期末日期：end period 最后一天 = Max_This 表 TimeFrame_Max（直接单日过滤）──
VAR __EndPeriodDate_This = SELECTEDVALUE(Slicer_Time_Frame_Max_This[TimeFrame_Max])

// ── 当前行分组值 ──
VAR __CurrentCategory = SELECTEDVALUE('s02_trade_sku_data_d'[category])
VAR __CurrentSpuId = SELECTEDVALUE('s02_trade_sku_data_d'[spu_id])

// ══ 第 0 层：当前行判定值（每行少量标量查询，候选表不物化）══
// TREATAS spu_id 单列桥接（trade 行筛选 → inv_spu）
VAR __SpuFilter =
    TREATAS(
        VALUES('s02_trade_sku_data_d'[spu_id]),
        's02_inventory_stock_sales_detail_d_spu'[spu_id]
    )
// 库存侧（快照日单日）
VAR __CurrentEOH =
    CALCULATE(
        SUM('s02_inventory_stock_sales_detail_d_spu'[inv_qty]),
        __SpuFilter,
        's02_inventory_stock_sales_detail_d_spu'[dt] = __EndPeriodDate_This
    )
VAR __InvAmt =
    CALCULATE(
        SUM('s02_inventory_stock_sales_detail_d_spu'[msrp_inv_amt]),
        __SpuFilter,
        's02_inventory_stock_sales_detail_d_spu'[dt] = __EndPeriodDate_This
    )
VAR __SpuWc =
    CALCULATE(
        MAX('s02_inventory_stock_sales_detail_d_spu'[weeks_cover]),
        __SpuFilter,
        's02_inventory_stock_sales_detail_d_spu'[dt] = __EndPeriodDate_This
    )
VAR __Launch =
    CALCULATE(
        MAX('s02_inventory_stock_sales_detail_d_spu'[launch_time]),
        __SpuFilter,
        's02_inventory_stock_sales_detail_d_spu'[dt] = __EndPeriodDate_This
    )
VAR __LaunchDate = IFERROR(DATEVALUE(LEFT(__Launch, 10)), BLANK())

// 销售侧：本期 SLS Amt（全渠道，行字段筛选自动传导 trade）
VAR __StAmt =
    CALCULATE(
        SUM('s02_trade_sku_data_d'[net_sales_amt]),
        REMOVEFILTERS('Slicer_Platform_Selection'),
        REMOVEFILTERS('Slicer_Store_Name'),
        's02_trade_sku_data_d'[dt] >= __PeriodMin,
        's02_trade_sku_data_d'[dt] <= __PeriodMax
    )

// ══ 全局均值（条件 2 / 3 的比较对象；求值上下文跨行相同 → SE 缓存跨行共享）══
// 条件 2：全部 SPU 比值均值
VAR __T_St =
    CALCULATE(
        SUM('s02_trade_sku_data_d'[net_sales_amt]),
        REMOVEFILTERS('s02_trade_sku_data_d'[category], 's02_trade_sku_data_d'[spu_id]),
        REMOVEFILTERS('Slicer_Platform_Selection'),
        REMOVEFILTERS('Slicer_Store_Name'),
        's02_trade_sku_data_d'[dt] >= __PeriodMin,
        's02_trade_sku_data_d'[dt] <= __PeriodMax
    )
VAR __T_Inv =
    CALCULATE(
        SUM('s02_inventory_stock_sales_detail_d_spu'[msrp_inv_amt]),
        's02_inventory_stock_sales_detail_d_spu'[dt] = __EndPeriodDate_This
    )
VAR __AvgSt = DIVIDE(__T_St, __T_St + __T_Inv)

// 条件 3：全部 SPU weeks_cover 算术平均
// 各 SPU 直读值一次分组查询物化后 AVERAGEX——自动跳过 BLANK 行
// （参与计算 SPU 数 = 快照日 weeks_cover 非 BLANK 的 distinct spu 数）
VAR __WcBySpu =
    CALCULATETABLE(
        ADDCOLUMNS(
            SUMMARIZE(
                's02_inventory_stock_sales_detail_d_spu',
                's02_inventory_stock_sales_detail_d_spu'[spu_id]
            ),
            "@Wc", CALCULATE(MAX('s02_inventory_stock_sales_detail_d_spu'[weeks_cover]))
        ),
        's02_inventory_stock_sales_detail_d_spu'[dt] = __EndPeriodDate_This
    )
VAR __AvgWc = AVERAGEX(__WcBySpu, [@Wc])

RETURN
IF(
    // ── 第 0 层短路（VAR 惰性求值：任一不成立，下方候选表全部不物化）──
    // 空白键 → EOH 非空 → 条件 1 launch → 条件 2 ST% → 条件 3 WC
    NOT ISBLANK(__CurrentCategory) && LEN(TRIM(__CurrentCategory)) > 0
        && NOT ISBLANK(__CurrentSpuId) && LEN(TRIM(__CurrentSpuId)) > 0
        && NOT ISBLANK(__CurrentEOH)
        && NOT ISBLANK(__LaunchDate)
        && (__EndPeriodDate_This - __LaunchDate) > 14
        && DIVIDE(__StAmt, __StAmt + __InvAmt) < __AvgSt
        && NOT ISBLANK(__SpuWc) && __SpuWc > __AvgWc,

    // ── 第 1 层：条件 4 分组均值（TREATAS(ROW) 4 次聚合）──
    VAR __MyBrand =
        CALCULATE(
            MAX('s02_inventory_stock_sales_detail_d_spu'[brand]),
            __SpuFilter,
            's02_inventory_stock_sales_detail_d_spu'[dt] = __EndPeriodDate_This
        )
    VAR __MyAx =
        CALCULATE(
            MAX('s02_inventory_stock_sales_detail_d_spu'[ax_class]),
            __SpuFilter,
            's02_inventory_stock_sales_detail_d_spu'[dt] = __EndPeriodDate_This
        )
    VAR __GrpFilter =
        TREATAS(
            ROW("@B", __MyBrand, "@A", __MyAx),
            's02_inventory_stock_sales_detail_d_spu'[brand],
            's02_inventory_stock_sales_detail_d_spu'[ax_class]
        )
    VAR __GrpEOH =
        CALCULATE(
            SUM('s02_inventory_stock_sales_detail_d_spu'[inv_qty]),
            's02_inventory_stock_sales_detail_d_spu'[dt] = __EndPeriodDate_This,
            __GrpFilter
        )
    VAR __GrpCnt =
        CALCULATE(
            DISTINCTCOUNT('s02_inventory_stock_sales_detail_d_spu'[spu_id]),
            's02_inventory_stock_sales_detail_d_spu'[dt] = __EndPeriodDate_This,
            __GrpFilter
        )
    VAR __GrpAvgEOH = DIVIDE(__GrpEOH, __GrpCnt)

    RETURN
    IF(
        NOT ISBLANK(__GrpAvgEOH) && __CurrentEOH > __GrpAvgEOH,

        // ── 第 2 层：条件 5 排除集（按当前 category 构建）──
        // 仅通过前四判定的行到达此处（资格候选规模），同 category 缓存共享
        // 候选 = 当前 category 本期各 SPU 的 SLS Units；无数量 SPU 不入集
        VAR __TopCandSpus =
            CALCULATETABLE(
                ADDCOLUMNS(
                    SUMMARIZE(
                        's02_trade_sku_data_d',
                        's02_trade_sku_data_d'[spu_id]
                    ),
                    "@Units", CALCULATE(SUM('s02_trade_sku_data_d'[product_qty]))
                ),
                REMOVEFILTERS('s02_trade_sku_data_d'[spu_id]),
                's02_trade_sku_data_d'[category] = __CurrentCategory,
                's02_trade_sku_data_d'[dt] >= __PeriodMin,
                's02_trade_sku_data_d'[dt] <= __PeriodMax
            )
        VAR __TopCand = FILTER(__TopCandSpus, NOT ISBLANK([@Units]))
        VAR __TopSet =
            SELECTCOLUMNS(
                FILTER(
                    ADDCOLUMNS(
                        __TopCand,
                        "@Rank", RANKX(__TopCand, [@Units], , DESC, DENSE)
                    ),
                    [@Rank] <= 3
                ),
                "@TopSpu", 's02_trade_sku_data_d'[spu_id]
            )

        RETURN
        IF(
            NOT CONTAINSROW(__TopSet, __CurrentSpuId),

            // ── 资格集合候选表物化 + 排名（仅全五条件通过的行到达）──
            // 当前行通过全部五判定 → 必在 __Qualified 中（同判定同候选域）；
            // 候选表 = 当前 category 全部 SPU 的判定列（排名需要完整资格集合）
            // 候选 spu 域不滤 dt（对齐视觉行域，见头注释「候选域」）
            VAR __CandSpus =
                CALCULATETABLE(
                    VALUES('s02_trade_sku_data_d'[spu_id]),
                    REMOVEFILTERS('s02_trade_sku_data_d'[spu_id]),
                    's02_trade_sku_data_d'[category] = __CurrentCategory
                )
            // 库存侧候选列：快照日 + TREATAS 候选集，一次分组查询
            VAR __InvAgg =
                CALCULATETABLE(
                    ADDCOLUMNS(
                        SUMMARIZE(
                            's02_inventory_stock_sales_detail_d_spu',
                            's02_inventory_stock_sales_detail_d_spu'[spu_id],
                            's02_inventory_stock_sales_detail_d_spu'[brand],
                            's02_inventory_stock_sales_detail_d_spu'[ax_class]
                        ),
                        "@EOH", CALCULATE(SUM('s02_inventory_stock_sales_detail_d_spu'[inv_qty])),
                        "@InvAmt", CALCULATE(SUM('s02_inventory_stock_sales_detail_d_spu'[msrp_inv_amt])),
                        "@Wc", CALCULATE(MAX('s02_inventory_stock_sales_detail_d_spu'[weeks_cover])),
                        "@Launch", CALCULATE(MAX('s02_inventory_stock_sales_detail_d_spu'[launch_time]))
                    ),
                    's02_inventory_stock_sales_detail_d_spu'[dt] = __EndPeriodDate_This,
                    TREATAS(__CandSpus, 's02_inventory_stock_sales_detail_d_spu'[spu_id])
                )
            // 销售侧候选列：本期 SLS Amt（全渠道），一次分组查询
            // REMOVEFILTERS(spu_id)：清除当前行 spu 筛选——缺它时 __TradeAgg
            // 仅含当前 spu，其余候选 @StAmt 全 BLANK，候选 ST% 退化为 0 < 均值恒真
            VAR __TradeAgg =
                CALCULATETABLE(
                    ADDCOLUMNS(
                        SUMMARIZE(
                            's02_trade_sku_data_d',
                            's02_trade_sku_data_d'[spu_id]
                        ),
                        "@StAmt",
                            CALCULATE(
                                SUM('s02_trade_sku_data_d'[net_sales_amt]),
                                REMOVEFILTERS('Slicer_Platform_Selection'),
                                REMOVEFILTERS('Slicer_Store_Name')
                            )
                    ),
                    REMOVEFILTERS('s02_trade_sku_data_d'[spu_id]),
                    's02_trade_sku_data_d'[dt] >= __PeriodMin,
                    's02_trade_sku_data_d'[dt] <= __PeriodMax,
                    TREATAS(__CandSpus, 's02_trade_sku_data_d'[spu_id])
                )
            // 分组均值表：快照日全量 (brand, ax_class) → EOH 合计 / SPU 数
            VAR __GrpAvg =
                CALCULATETABLE(
                    ADDCOLUMNS(
                        SUMMARIZE(
                            's02_inventory_stock_sales_detail_d_spu',
                            's02_inventory_stock_sales_detail_d_spu'[brand],
                            's02_inventory_stock_sales_detail_d_spu'[ax_class]
                        ),
                        "@GrpEOH", CALCULATE(SUM('s02_inventory_stock_sales_detail_d_spu'[inv_qty])),
                        "@GrpCnt", CALCULATE(DISTINCTCOUNT('s02_inventory_stock_sales_detail_d_spu'[spu_id]))
                    ),
                    's02_inventory_stock_sales_detail_d_spu'[dt] = __EndPeriodDate_This
                )
            // 候选宽表：库存列 + 销售金额（内存匹配）+ 分组均值（内存匹配）
            VAR __CandTable =
                ADDCOLUMNS(
                    __InvAgg,
                    "@StAmt",
                        VAR __S = 's02_inventory_stock_sales_detail_d_spu'[spu_id]
                        RETURN
                            MAXX(
                                FILTER(__TradeAgg, 's02_trade_sku_data_d'[spu_id] = __S),
                                [@StAmt]
                            ),
                    "@GrpAvgEOH",
                        VAR __B = 's02_inventory_stock_sales_detail_d_spu'[brand]
                        VAR __A = 's02_inventory_stock_sales_detail_d_spu'[ax_class]
                        VAR __GrpRow =
                            FILTER(
                                __GrpAvg,
                                's02_inventory_stock_sales_detail_d_spu'[brand] = __B
                                    && 's02_inventory_stock_sales_detail_d_spu'[ax_class] = __A
                            )
                        RETURN
                            DIVIDE(
                                MAXX(__GrpRow, [@GrpEOH]),
                                MAXX(__GrpRow, [@GrpCnt])
                            )
                )
            // 资格集合：对每个候选 SPU 重跑与当前行相同的五条件判定
            // （全局均值 __AvgSt / __AvgWc 复用当前行的——上下文跨行相同）
            VAR __Qualified =
                FILTER(
                    __CandTable,
                    VAR __S = 's02_inventory_stock_sales_detail_d_spu'[spu_id]
                    VAR __LD = IFERROR(DATEVALUE(LEFT([@Launch], 10)), BLANK())
                    RETURN
                        NOT ISBLANK(__LD)
                            && (__EndPeriodDate_This - __LD) > 14          // 条件 1
                            && DIVIDE([@StAmt], [@StAmt] + [@InvAmt]) < __AvgSt   // 条件 2
                            && NOT ISBLANK([@Wc]) && [@Wc] > __AvgWc       // 条件 3
                            && [@EOH] > [@GrpAvgEOH]                        // 条件 4
                            && NOT CONTAINSROW(__TopSet, __S)               // 条件 5
                )

            // 资格集合内按 EOH 降序排名（DENSE 并列同名次）
            RETURN
                RANKX(
                    __Qualified,
                    [@EOH],
                    __CurrentEOH,
                    DESC,
                    DENSE
                )
        )
    )
)
```

### 4.3 OPP SKUs Sort Key（表格行排序键，名次编码）

```dax
OPP SKUs Sort Key =
// ========================================
// 度量值: OPP SKUs Sort Key
// 中文名: 表格行排序键（名次编码，非排名计算）
// Display Folder: Top & OPP SKUs Analysis\OPP\Rank
// 用途: 表格行排序依据——category 块按快照日 EOH 合计降序（库存最大的
//       category 在最前），块内 SPU 按 EOH 降序；表格按此度量值「升序」排列
// 依赖: Slicer_Time_Frame_Max_This[TimeFrame_Max]（end period 最后一天，直接单日过滤）
//       [OPP SKUs SKU Rank]
// 排序键 = category 名次 × 1,000,000 + SPU 组内名次
//   L1 category 名次: 各 category 快照日 EOH 合计降序的 DENSE 名次（最大 = 1）
//   L2 SPU 组内名次: 直接取 [OPP SKUs SKU Rank]（资格集合内的 EOH 名次）
//   权重 1,000,000 的唯一前提：单个 category 内 SPU 数 < 1,000,000
//   例：Pants EOH 合计最大 → 名次 1，块内 SPU 名次 1/2 → 排序键 1,000,001 / 1,000,002
// 三种求值上下文（分组表格必踩，禁止简化合并）:
//   ① category 空白（总计行 / 空白组）→ BLANK
//   ② 分组表头（spu_id 不在作用域）→ 组内名次记 0，返回 category 名次 × 1,000,000
//      ——块与块之间的顺序由这里决定；若此处返回 BLANK，全部块头排序键并列，
//      块序回退 category 字母序
//   ③ SPU 行无资格 / 快照日无库存（[OPP SKUs SKU Rank] 为 BLANK）→ BLANK
//      （空行防线，禁止删除）
// category 名次候选集（和谁比）: 全部 category（trade 值域，清除 category / spu_id
//      两列筛选）；每个候选 category 的 EOH 合计经
//      TREATAS(VALUES(trade[category]) → inv_spu[category]) 单值桥接求出
//      （候选 category 由 RANKX 上下文转换带入）；候选表与各候选的求值上下文
//      跨行相同 → SE 缓存全表共享
// ========================================

// ── 当前行分组值 ──
VAR __CurrentCategory = SELECTEDVALUE('s02_trade_sku_data_d'[category])
VAR __CurrentSpuId = SELECTEDVALUE('s02_trade_sku_data_d'[spu_id])

RETURN
IF(
    // ── 短路 ①：category 空白或空字符串直接退出（总计行 / 空白组）──
    ISBLANK( __CurrentCategory )
        || LEN( TRIM( __CurrentCategory ) ) = 0,
    BLANK(),

    // ── ②③ SPU 行 / 分组表头：VAR 全部声明后统一 RETURN ──
    //    （DAX 规则：表达式内 VAR 块必须以 RETURN 结束才能接表达式）──
    // ── 期末日期：end period 最后一天 = Max_This 表 TimeFrame_Max（直接单日过滤）──
    VAR __EndPeriodDate_This = SELECTEDVALUE(Slicer_Time_Frame_Max_This[TimeFrame_Max])

    // ── 当前行是否 SPU 行（分组表头上下文 spu_id 不在作用域）──
    VAR __IsSpuRow =
        NOT ISBLANK( __CurrentSpuId )
            && LEN( TRIM( __CurrentSpuId ) ) > 0

    // ── SPU 组内名次：SPU 行取 [OPP SKUs SKU Rank]，分组表头记 0 ──
    VAR __SpuRank =
        IF( __IsSpuRow, [OPP SKUs SKU Rank], 0 )

    // ── 当前 category 的 EOH 合计（category 单值桥接 inv_spu 上卷）──
    VAR __CatEOH =
        CALCULATE(
            SUM('s02_inventory_stock_sales_detail_d_spu'[inv_qty]),
            TREATAS(
                VALUES('s02_trade_sku_data_d'[category]),
                's02_inventory_stock_sales_detail_d_spu'[category]
            ),
            's02_inventory_stock_sales_detail_d_spu'[dt] = __EndPeriodDate_This
        )

    // ── category 名次：各 category 快照日 EOH 合计降序的 DENSE 名次 ──
    VAR __CatRank =
        RANKX(
            // 候选表：全部 category（清除行字段两列筛选）
            CALCULATETABLE(
                VALUES('s02_trade_sku_data_d'[category]),
                REMOVEFILTERS(
                    's02_trade_sku_data_d'[category],
                    's02_trade_sku_data_d'[spu_id]
                )
            ),
            // 排名表达式：候选 category 的 EOH 合计（上下文转换带入候选 category）
            CALCULATE(
                SUM('s02_inventory_stock_sales_detail_d_spu'[inv_qty]),
                TREATAS(
                    VALUES('s02_trade_sku_data_d'[category]),
                    's02_inventory_stock_sales_detail_d_spu'[category]
                ),
                's02_inventory_stock_sales_detail_d_spu'[dt] = __EndPeriodDate_This
            ),
            // 当前 category 的 EOH 合计
            __CatEOH,
            DESC,
            DENSE
        )

    RETURN
    IF(
        // ── 短路 ③：SPU 行无资格 / 无库存 → BLANK（空行防线，禁止删除）──
        __IsSpuRow && ISBLANK( __SpuRank ),
        BLANK(),

        // ── 排序键 = category 名次 × 1,000,000 + 组内名次（升序排列）──
        // 分组表头：__SpuRank = 0 → category 名次 × 1,000,000，块头升序 = 类别 EOH 降序
        IF(
            NOT ISBLANK( __CatRank ),
            __CatRank * 1000000 + __SpuRank
        )
    )
)
```

### 4.4 复用度量清单（Top SKUs 系列）

OPP 表格展示指标与属性列直接复用 Top 部分已建度量（行字段双列同为 trade[category] + trade[spu_id]，行字段筛选传导与桥接机制完全同构，无需新建）：

| 展示列         | 复用度量（见 Top_SKUs_Analysis_Table.md）                              |
| -------------- | ---------------------------------------------------------------------- |
| AXC            | Top SKUs SPU ID（与行字段 spu_id 一致，比对核对；文本，空值 "-"）      |
| Product Photo  | Top SKUs Product Photo（数据类别 = 图像 URL；文本，空值 "-"）         |
| Product Type   | Top SKUs Product Type（文本，空值 "-"）                                |
| Price          | Top SKUs Price（带币种符号；金额类属性，空值 币种符号 & 0）          |
| Predictive Buy | Top SKUs Predictive Buy（整数比较，1 → "Y"、0 → "N"；空值 "-"）       |
| SLS Units      | Top SKUs SLS Units Value（空值返回 0；三段格式 #,##0;-#,##0;0）       |
| EOH            | Top SKUs EOH Value（空值返回 0；TREATAS 桥接 inv_spu；三段格式 #,##0;-#,##0;0） |
| Weeks Cover    | Top SKUs Weeks Cover Value（空值返回 0；字段直读——与 OPP 条件 3 判定值同源；三段格式 #,##0.0;-#,##0.0;0.0） |
| SLS Amt（对数辅助，可选） | Top SKUs SLS Amt Value（空值返回 0；OPP 不参与排序，对数时拖入；注意 OPP 条件 2 的 ST% 销售侧为全渠道，与该列的渠道筛选口径不同） |

- 复用度量的时间口径与 OPP 判定一致（SLS 侧 this period、库存侧快照日）——**Weeks Cover 展示与条件 3 判定同源直读（快照日 MAX(weeks_cover)），对数可直接互验**；区别只在空值：展示列 Value 返回 0，条件 3 判定仍按 BLANK 处理（BLANK 不满足"严格大于均值"，资格不成立）
- **属性列零销售行兜底**：AXC / Product Photo / Product Type / Price / Predictive Buy 的"最新日期"在 This Period 区间无记录时回退取该组合全历史 MAX(dt) 当天值——本期零销售 SPU 可凭 EOH 前三展示（ST% = 0 恒低于均值天然过条件 2），其属性列凭此回退展示最近已知值，全历史无记录 / 回退日当天全空白时文本属性显示 "-"，Price 显示 币种符号 & 0
- **空值显示在 Top SKUs 度量内处理**：数值类 Value 空值返回 0、文本类空值返回 "-"、Price 空值显示 币种符号 & 0，OPP 表格不挂「空值变 0」计算组（会把文本列也变成 0）；Top SKUs 的 Display 度量值页面未使用
- 列头在视觉对象中可重命名（度量名不改）；如后续要求 OPP 指标集独立演化（如展示 ST%），再按需新建 OPP 前缀度量，勿改 Top 度量语义

---

## 5. 度量值清单

| #  | 度量值             | 类型                                                     | 用于视觉对象                  |
| -- | ------------------ | -------------------------------------------------------- | ----------------------------- |
| 1  | OPP SKUs Qualify   | 资格判定布尔（五条件，1 / 0；对数 / 调试辅助，不挂视觉） | 对数核对（临时拖入）          |
| 2  | OPP SKUs SKU Rank  | RANKX 自包含（五条件资格 + 组内 EOH 降序，DENSE 并列）   | 视觉级筛选器「大于 0 且 ≤ 3」 |
| 3  | OPP SKUs Sort Key  | 名次编码排序键（三种上下文）                              | 行排序依据（升序）            |
| 4  | 展示指标           | 复用 Top SKUs 系列（见 §4.4）                             | 值区域                         |

- 本模块新建度量 3 个，全部存放于 `_Measures` 隐藏表；Display Folder：`Top & OPP SKUs Analysis\OPP\Qualify`、`Top & OPP SKUs Analysis\OPP\Rank`
- 与 Top 部分合计：Top 15 个 + OPP 新建 3 个（展示指标复用不重复建）——子模块九共 18 个独立度量

---

## 6. 视觉对象配置

### 6.1 表格

| 配置项           | 内容                                                                                        |
| ---------------- | ------------------------------------------------------------------------------------------- |
| 视觉对象类型     | 表格（平铺，无层级小计；总计行交由视觉对象默认生成，可按需关闭）                             |
| 字段井（行字段） | s02_trade_sku_data_d[category]、s02_trade_sku_data_d[spu_id]（页面列名 AXC）                |
| 视觉级筛选器 1   | Slicer_Framework[framework] = Foundation（前置筛选，一对多关系自动传导双表）                 |
| 视觉级筛选器 2   | OPP SKUs SKU Rank 大于 0 且 小于或等于 3（五条件资格 + 组内 EOH 前三单通道；勿加 Qualify 筛选器） |
| 视觉级筛选器 3   | s02_trade_sku_data_d[category] 不为空                                                       |
| 视觉级筛选器 4   | s02_trade_sku_data_d[spu_id] 不为空（双保险）                                               |
| 行排序           | OPP SKUs Sort Key 升序（列标题点击排序；Sort Key 列须留在值区域，收窄列宽）                  |

值区域建议列序（EOH 为 OPP 核心指标前置）：

| 顺序 | 列                  | 度量                                                          |
| ---- | ------------------- | ------------------------------------------------------------- |
| 1    | Sort Key（排序依据）| OPP SKUs Sort Key（收窄列宽）                                 |
| 2    | Top Rank（可选）    | OPP SKUs SKU Rank（核对组内名次）                             |
| 3    | SLS Amt（可选）     | Top SKUs SLS Amt Value（三段格式 #,##0;-#,##0;0）             |
| 4    | AXC                 | Top SKUs SPU ID（文本，空值 "-"）                               |
| 5    | 图片                | Top SKUs Product Photo（数据类别 = 图像 URL；空值 "-"）        |
| 6    | 类型 / 价格 / 标签  | Top SKUs Product Type、Top SKUs Predictive Buy（文本，空值 "-"）；Top SKUs Price（带币种符号，空值 币种符号 & 0） |
| 7    | Weeks Cover         | Top SKUs Weeks Cover Value（三段格式 #,##0.0;-#,##0.0;0.0）   |
| 8    | SLS Units           | Top SKUs SLS Units Value（三段格式 #,##0;-#,##0;0）            |
| 9    | EOH（核心指标）     | Top SKUs EOH Value（三段格式 #,##0;-#,##0;0）                  |

- **数值列绑定 Top SKUs 数值类 Value + 三段数字格式**：Value 空值返回 0（OPP 典型场景是零销售、高库存的 SPU，SLS Units 列会显示 0）；列格式用三段格式（正数;负数;零），负数四舍五入后为 0 时仍显示负号
- **不挂「空值变 0」计算组**：表格同时含数值列与文本列，计算组会把属性列的空值也变成 0；空值显示由 Top SKUs 各度量值自己处理（数值 0、文本 "-"）
- **总计行不做特判**：交由表格视觉对象默认生成（总计行 category / spu_id 为 BLANK，Rank / Sort Key 返回 BLANK，属性度量返回 "-"，数值指标为全量聚合）；需总计 = 展示行之和时关闭总计行

### 6.2 按钮切换与切片器

- **按钮切换**：TOP / OPP 两按钮经书签控制两张表格显隐（每按钮一书签：显示对应表格 + 隐藏另一张）
- **切片器**：Slicer_Time_Frame 主时间 / Slicer_Framework 前置 / Platform / Store / 币种——渠道对判定与展示列的影响见 §1.5

---

## 7. 验证方法

测试 SQL 本轮未要求输出，还原要点如下（可按需补 test_OPP_SKUs_Analysis_Table.sql，字面量直嵌）：

| 指标 / 机制   | 测试 SQL 还原                                                                                                                       |
| ------------- | ----------------------------------------------------------------------------------------------------------------------------------- |
| inv_agg       | inv_spu WHERE dt = 快照日（每 spu 单行）：SUM(inv_qty) EOH / SUM(msrp_inv_amt) / MAX(weeks_cover) WC / MAX(launch_time)；GROUP BY spu_id, brand, ax_class |
| grp_avg       | inv_spu WHERE dt = 快照日 GROUP BY brand, ax_class：SUM(inv_qty) / COUNT(DISTINCT spu_id)                                   |
| trade_agg     | trade WHERE framework='Foundation' AND dt ∈ This（**不附加渠道条件**，ST% 全渠道）GROUP BY spu_id：SUM(ROUND(product_qty×sales_price,6)) sls_amt / SUM(product_qty) sls_unit |
| 全局均值      | ST% 均值 = SUM(销售) / (SUM(销售) + SUM(msrp_inv_amt))（两侧各自全量）；WC 均值 = AVG(weeks_cover)（快照日，AVG 自动忽略 NULL） |
| Top3 排除集   | 各 category 组内 DENSE_RANK() OVER (PARTITION BY category ORDER BY sls_unit DESC) ≤ 3 且 sls_unit 非空 → spu 全集（Top 表实际展示行；排除集受渠道筛选时 SQL 的 trade_agg 按渠道条件另算一份） |
| 资格判定      | JOIN 三 CTE（on spu_id）+ 五条件：DATEDIFF(快照日, DATE(launch_time), day) > 14 && ST% < 均值 && WC > 均值 && EOH > 分组均值 && spu NOT IN Top3 排除集 |
| Rank / Top3   | DENSE_RANK() OVER (PARTITION BY category ORDER BY EOH DESC) on 资格 SPU 集合；外层 WHERE rank > 0 AND rank <= 3                 |
| Sort Key / 行序 | category EOH 合计降序 DENSE 名次 × 1000000 + 组内名次；ORDER BY sort_key ASC（分组表头返回 category 名次 × 1e6，块序修复）   |
| 展示列        | 同 Top 测试还原（属性最新日期拼接 / 币种换算不在 SQL 范围，输出原值）；数值列无记录时 SQL 输出 NULL，对应 PBI Value 显示 0；属性列空值对应 PBI 显示 "-" |

- NULL 语义对齐 DAX：ST% 的 DIVIDE 边界（分母 0 / NULL → NULL → 判定不成立）；WC 直读 NULL → 判定不成立；launch_time NULL / 解析失败 → 无资格；EOH 无 inv_spu 记录 → 无资格
- 参数区（对齐同看板惯例）：framework = 'Foundation'、Platform / Store 全选（等价不筛选）、This Period dt ∈ ['2026-03-29', '2026-07-25']、快照日 '2026-07-25'
- 对数路径：PBI 表格行（资格 + 每 category 3 行、Sort Key 升序）vs SQL 资格集合（五条件过滤 + rank ≤ 3）结果按 sort_key 升序逐列比对；另核对 OPP 全表无任何 Top 表 Top3 行（跨 category 逐一检查 spu_id 不在排除集）

---

## 8. 注意事项

1. **AXC 颗粒度**：行 = category + spu_id 组合，五条件判定、资格集合排名、Top3 排除集全部为 SPU 级——行字段换为 spu_id 后度量内部字段引用全部同步为 spu_id，inv 侧取数源为 s02_inventory_stock_sales_detail_d_spu（快照日每 spu 单行）
2. **度量名称不变**：页面配置已绑定度量名（OPP SKUs SKU Rank / Qualify / Sort Key），禁止改名
3. **Top3 在资格集合内取（口径核心）**：先五条件过滤（四判定 + Top Top3 SPU 排除）、再组内 EOH 排名取前三——Rank 候选集内嵌资格过滤（FILTER 后 RANKX）；非「全量排名后按 Qualify 过滤」（后者语义为全量 EOH 前三 ∩ 资格行，不符口径）
4. **单通道筛选器（禁止恢复 Qualify 双通道）**：视觉级只挂「OPP SKUs SKU Rank 大于 0 且 小于或等于 3」一条度量筛选器——五条件判定内嵌 Rank，一遍求值完成资格过滤 + Top3；「Qualify = 1」+「Rank 区间」双筛选器会对全部行组跑两遍完整度量求值，内存不足
5. **均值与排除集净化**：视觉级 Rank 筛选器落地为 (category, spu_id) 跨列组合筛选——trade 侧全量均值（条件 2 分子）必须 `REMOVEFILTERS(两列)` 整体清除，否则均值被收窄为当前行自身（判定恒不成立）；Top3 排除集构建用 REMOVEFILTERS(spu_id) + category 等值（等值覆盖组合筛选 category 部分、REMOVEFILTERS 清除 spu 部分）；inv_spu 侧聚合不受 trade 列组合筛选影响（两表无关系），无需清除
6. **ST% 全渠道（条件 2）**：销售侧分子（行值与均值两处）整表 `REMOVEFILTERS('Slicer_Platform_Selection')`、`REMOVEFILTERS('Slicer_Store_Name')`，与无渠道字段的库存侧对齐；禁止对事实表整表 REMOVEFILTERS（会连带清掉行字段与商品维度经关系传入的筛选）；展示列 SLS Amt / SLS Units 仍受渠道筛选，对数时注意口径不同
7. **Qualify 与 Rank 判定同构双写**：五条件判定在两个度量中各写一份（Qualify 当前行版 / Rank 候选表版）——DAX 无表达式共享机制，**口径调整必须两处同步修改**（含全局均值口径、WC 直读逻辑与 Top3 排除集）
8. **两条件均值口径不同（勿互改）**：条件 2 均值 = 比值均值（trade / inv 两侧各自全量 sum 后相除，SPU 域独立不对齐——原始口径）；条件 3 均值 = SPU 值算术平均（Σ 直读值 ÷ 参与计算 SPU 数，BLANK 不参与分子分母）
9. **候选域与行域对齐（Rank 全 1 的根因）**：时间切片器为断开维度 → 视觉行组 (category, spu) 不受 dt 筛选、全历史 SPU 照常显示；候选域 `__CandSpus` 必须 = 当前 category 全部 SPU（不滤 dt）——若带本期 dt 筛选，本期无 trade 记录的 SPU（OPP 典型场景：旧季零销售库存）缺席候选表 → 零销售 category 候选表为空 → RANKX 空表对全行返回 1、Top3 截断失效；dt 只约束销售侧当期口径（__TradeAgg / __TopCandSpus）
10. **Rank 全 1 签名与调试配方**：全行 Rank 1 = 候选表 __Qualified 为空——空表无值可比较，RANKX 对所有行返回 1，不是排名基准错，是「和谁比」不存在。调试三步：① 临时把 §4.2 末尾 RANKX 换成 `COUNTROWS(__Qualified)`（0 = 资格 FILTER 筛光候选，查 [@Wc]/[@Launch] 等扩展列是否成 BLANK）；② 换成 `COUNTROWS(__InvAgg)`（0 = 候选 spu 无快照日 inv_spu 记录，查快照日数据）；③ 核对该 category SLS Units 展示列与 inv_spu 快照行是否存在
11. **候选物化统一写法**：全部物化表用「SUMMARIZE 仅分组列 + CALCULATETABLE(ADDCOLUMNS + CALCULATE)」分组/扩展分离——传统 SUMMARIZE 扩展列在 CALCULATETABLE + TREATAS 组合下求值上下文脆弱，扩展列值一旦成 BLANK，资格 FILTER 筛光全部候选 → 空表 → 全 1；__TradeAgg 必须带 REMOVEFILTERS(spu_id)（否则仅含当前 spu，其余候选 @StAmt 全 BLANK）
12. **零销售 SPU 边界**：WC 改直读后条件 3 不再天然排除零销售 SPU（数仓预计算 weeks_cover 可为高值）——零销售高库存 SPU 若满足其余条件将通过判定，业务需知悉；其属性列靠"区间无记录回退全历史最新 dt"展示，全历史也无记录时显示 "-"
13. **launch_time 解析**：String 前 10 位 DATEVALUE（"2022-09-02 00:00:00.000" → 2022-09-02）；BLANK / 格式异常经 IFERROR 容错为无资格；判定基准日为 end period 最后一天（= Max_This 表 TimeFrame_Max，直接单日过滤）
14. **条件 4 分组口径**：分组键 inv_spu[brand] + inv_spu[ax_class]（同表，Label / CLASS）；分组 EOH 合计与 SPU 个数均为快照日 inv 侧口径（分组内有库存记录的 distinct spu 数）——SPU 分组归属取 inv_spu 快照日行值（勿改用 trade 侧 brand / ax_class，避免与 EOH 均值域错位）
15. **排序键三种上下文（禁止简化合并）**：①category 空白 → BLANK；②分组表头（spu_id 不在作用域）→ 组内名次记 0，返回 category 名次 × 1e6——块与块的顺序由该上下文的值决定，返回 BLANK 会使全部块头排序键并列、块序回退 category 字母序；③SPU 行无资格 / 无库存 → BLANK 空行防线禁止删除。排序键为名次编码，唯一前提是单 category 内 SPU 数 < 1,000,000；排除逻辑落位资格 / 排名筛选层，被排除行不进入视觉，无排序求值
16. **DENSE 并列语义**：EOH 相同的资格 SPU 共享名次，名次 ≤ 3 的行可能超过 3 行 / 分组（含并列放行）；Top3 排除集同样 DENSE 含并列（≤ 3 放行并列行，与 Top 表实际展示一致）；并列行排序键相同、行序不定
17. **Top3 排除集口径跟随（关键）**：排除集口径 = Top 模块当前实现（基准 This Period SLS Units 降序、DENSE、名次 ≤ 3、无数量行不入集、受渠道筛选）——**Top 模块口径再调整时本模块排除集必须同步**，否则 OPP 会漏排 / 误排 Top 表实际展示的 spu；排除为 **SPU 级**；排除集按当前 category 构建——spu→category 一一对应下与全类目并集等价，**若存在同一 spu 跨多 category 的数据须回退全类目构建**
18. **性能结构（单通道 + 分层惰性短路）**：Rank 第 0 层每行少量标量查询（空白键 / EOH / launch / ST% / WC + 缓存命中的全局均值），任一不成立 → BLANK、候选表零物化——非资格行（绝大多数）不触发重表；第 2 层候选表仅资格候选行触发且求值上下文仅含 category + 外部筛选 → 同 category 跨行 SE 缓存共享；__WcBySpu / __T_St / __T_Inv 上下文跨行相同 → 全局缓存共享；SPU 粒度下行组数与候选集规模远小于 SKU；若仍卡顿 / OOM 递进：Top3 排除标签与资格标签数仓预计算 / 建 (dt, spu_id, brand, ax_class) 聚合表 / 缩短 This Period 默认区间
19. **复用度量边界**：展示指标复用 Top SKUs 系列（行字段传导同构成立）；OPP 独立演化指标集时新建 OPP 前缀度量，勿改 Top 度量语义
20. **ST% 仅参与判定不展示**（口径文档 §633 说明）；如需展示可后续新增（金额口径全渠道 SLS Amt / (SLS Amt + msrp_inv_amt)）
21. **期末时点口径**：期末日期 = end period 最后一天（Max_This 表 TimeFrame_Max，直接单日过滤）；快照表按日存储只取单日，对区间求和会重复计数库存；该日快照缺数时判定值 / 指标为空，不回退取范围内最近一天；weeks_cover 直读同口径
22. **inv_spu 建模前提**：inv_spu 表需建立与原 inv 表同款的外部维度关系（Slicer_Framework 等），否则库存侧判定与排序丢失切片器收窄；inv_spu 无 platform / shop_name 字段，库存侧天然全渠道
23. **DAX 语法**：表达式内 VAR 块必须以 RETURN 结束才能接表达式——嵌套分支内声明 VAR 后漏写 RETURN 会报误导性的"找不到名称 _Xxx"；DAX 文本常量使用双引号，单引号仅用于表名，列名使用方括号
24. **口径优先**：口径文档中定义的所有指标必须遵守其数据类型与数据格式，与解决方案存在争议时一切以口径文档为准
25. **EOH 取数字段与展示列空值规则（v3.1）**：EOH 取数改为 `s02_inventory_stock_sales_detail_d_spu[inv_qty]`（库存数量），不再是 `stock_inv_qty`——`OPP SKUs Qualify` / `OPP SKUs SKU Rank` / `OPP SKUs Sort Key` 内全部 `SUM(inv_qty)`（排序依据、条件 4 判定值与分组均值、category 块序）同步改字段，判定逻辑不变；展示列复用 Top SKUs 度量：数值类 Value（SLS Amt / SLS Units / EOH / Weeks Cover）空值返回 0 并绑定 Value + 三段数字格式，文本类属性度量（SPU ID / Product Photo / Product Type / Predictive Buy）空值返回 "-"（`IF(LEN(__Result) = 0, "-", __Result)`，不用 COALESCE——它不替换空字符串），Price 空值显示 币种符号 & 0；表格不挂「空值变 0」计算组（会把文本列也变成 0）。资格判定、排名、排序键在本模块度量内自行聚合，不引用 Top SKUs 的 Value 度量，展示层补 0 不影响资格与 Top3
