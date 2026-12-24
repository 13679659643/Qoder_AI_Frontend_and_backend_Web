# Handbags Sales_ms 解决方案

> **版本**: v1.4
> **功能说明**: Handbags Sales Analysis by Dimension：行 = 字段参数 Field_Parameter_Store_Name（Model / Subclass / Season / Category / Size 五选，可多选）展开为事实表字段实际值；店铺按钮切片器（TTL 为全部店铺合计）；指标为 SLS Amt / SLS Amt% / SLS Amt% vs LP（金额同比，沿用旧度量值名称）/ SLS Unit / EOH Unit / EOH Unit vs LP / ST%，每个指标输出 Value + Display 度量值；空值由各 Display 度量值按格式显示对应的 0（金额为 币种符号 & 0、数量为 0、百分比为 0%），极小负值补负号，Value 度量值保持返回空（不使用计算组）；EOH Unit 取 This Period 最后一天 inv_qty（LP 侧取 Last Period 最后一天 inv_qty）；LP 基线的商品维度按 product_type 上年同季映射；ST% 为全渠道口径；视觉对象级别筛选 [Handbags Sales Row IsVisible] = 1 隐藏本期 / LP 均无销售金额且期末库存数量不大于 0 的行；以 SLS Amt Value 作为排序键（列宽 0）
> **模块**: RL E2E Merch Dashboard - Dimension Cross Analysis Tab - Handbags Sales Analysis by Dimension
> **关联口径**: 口径文档/口径Markdown格式/Dimension Cross Analysis.md - 子模块十一（§48~§52）
> **数据底表（销售类）**: s02_trade_sku_data_d
> **数据底表（库存类）**: s02_inventory_stock_sales_detail_d
> **关联维度**: Slicer_Time_Frame_Min_This / Max_This / Min_Last / Max_Last（时间，断开维度）；Field_Parameter_Store_Name（字段参数，行维度来源，字段值直接取自 s02_trade_sku_data_d）；Button_Store_Name（渠道按钮，断开维度）；Slicer_Platform_Selection / Slicer_Store_Name（全局渠道切片器，与 trade 表一对多关系）；Slicer_AX_Class（Handbags 前置筛选）；Slicer_Product_Type（全局多选商品维度切片器，与含 product_type 的事实表一对多关系；vs LP 基线经 product_type_prev 上年同季映射）；Slicer_Currency_Selection（币种，断开维度）
> **筛选影响范围**: dt（断开维度，DAX 显式筛选）+ shop_name（Button_Store_Name 单选，DAX 显式施加）+ 全局渠道切片器 Slicer_Platform_Selection / Slicer_Store_Name（经 1:N 关系传导到 trade 表）；**ST% 例外：销售侧全渠道，整表 REMOVEFILTERS 两张渠道维度表且不施加 Button_Store_Name 过滤** + ax_class = "Handbags"（页面视觉对象筛选器，Slicer_AX_Class 经关系传导）+ Slicer_Product_Type 全局选中值（经关系传导到 trade / inv 的 product_type）+ 其余与两表已建关系的商品维度切片器；**vs LP 基线例外：上述 product_type 筛选在 Last Period 聚合内被替换为 product_type_prev 上年同季（两层移除，见 §3.5）**

---

## 1. 需求理解

### 1.1 模块定位与视觉对象结构

本板块为 Handbags 品类的多维销售分析矩阵，行维度通过字段参数（Field_Parameter_Store_Name）在五个商品维度间动态切换，渠道通过按钮切片器（Button_Store_Name）单选切换：

| 配置项         | 内容                                                                                                                                      |
| -------------- | ----------------------------------------------------------------------------------------------------------------------------------------- |
| 矩阵行         | Field_Parameter_Store_Name[Field_Parameter_Store_Name]（字段参数列，引擎自动展开）——行值 = 当前所选维度字段的实际值，多选时各选中字段并列展开                             |
| 字段参数切片器 | 单选 / 多选均可，可选 Model（spu_model）/ Subclass（ax_sub_class）/ Season（product_type）/ Category（ax_class）/ Size（sku_size）                         |
| 渠道按钮切片器 | Button_Store_Name 单选：TTL / Tmall（TM）/ JD / RLE（RLE_CN）/ DY_Family / DY_W / DY_MN（DY_M），ActualValue 对应 trade 表 shop_name 字段 |
| 前置筛选       | 视觉对象筛选器 Slicer_AX_Class[ax_class] = "Handbags"（经关系传导限定 trade 侧）                                                          |
| 值列           | 七个指标的 Display 列（SLS Amt、SLS Amt%、SLS Amt% vs LP、SLS Unit、EOH Unit、EOH Unit vs LP、ST%）                                       |

- **字段参数行维度机制**：切片器选中字段后，行区域按所选字段的实际值展开行，行筛选自动落在 s02_trade_sku_data_d 对应列上（单选 = 单列筛选；多选 = 多列筛选交集）——trade 侧指标（SLS Amt / SLS Unit / SLS Amt% 分子）随行维度切换自动重算，无需度量值路由
- **度量值感知当前维度（天然路由，不读参数表）**：`ISINSCOPE(trade 表五个动态维度列)` 判定当前行展开到哪些字段，`VALUES(trade[字段])` 读取当前行该字段值（行上字段 = 当前行值单值）；多选时多个字段同时处于行上，任意字段组合同一套逻辑
- **inv 侧显式桥接**：两张事实表之间无模型关系，行维度值（来自 trade 表字段）对库存类指标（EOH Unit、ST% 库存分母）不自动传递，经 DAX 行上字段谓词匹配（SUMX + FILTER）显式桥接——行上字段精确匹配当前行值、非行字段放行，并叠加 inv[ax_class] = "Handbags" 前置条件
- **行可见性**：IsEmpty 度量值（§4.17）配置为视觉级筛选器（IsEmpty = 1），七个指标全空的行不显示

### 1.2 指标清单

| 序号 | 指标           | 口径章节  | 时间口径                           | 计算公式                                                                                                                 | 数据类型 / 格式                       |
| ---- | -------------- | --------- | ---------------------------------- | ------------------------------------------------------------------------------------------------------------------------ | ------------------------------------- |
| 1    | SLS Amt        | §48      | This Period（区间）                | 该 dimension 下 sum(net_sales_amt)                                                                                       | currency → 币种符号 + `#,##0`      |
| 2    | SLS Amt%       | §49      | This Period（区间）                | 分子：该 dimension 下 sum(net_sales_amt)；分母：Handbags 筛选范围内 sum(net_sales_amt)（ALLSELECTED 五个动态维度列）       | percent_0dp → `#,##0%`             |
| 3    | SLS Amt% vs LP | §49 附属 | This / Last Period（金额同比）   | 本期销售金额 / LP 销售金额 − 1（度量值名称沿用旧名）；LP 为 0 或空返回空（显示 0%），本期为 0 或空且 LP 有值返回 -1（显示 -100%）   | percent_0dp → `#,##0%`（不含正号） |
| 4    | SLS Unit       | §50      | This Period（区间）                | 该 dimension 下 sum(product_qty)                                                                                         | integer → `#,##0`                  |
| 5    | EOH Unit       | §51      | End Period（期末时点）             | 该 dimension 下 sum(inv_qty)（快照日单日，行上字段谓词桥接）                                                           | integer → `#,##0`                  |
| 6    | EOH Unit vs LP | §51 附属 | 快照日 this / 快照日 LP − 1       | EOH Unit（this 快照日）/ EOH Unit（LP 快照日）− 1                                                                       | percent_0dp → `#,##0%`（不含正号） |
| 7    | ST%            | §52      | This Period + End Period（跨双表） | sales.sum(net_sales_amt) / (sales.sum(net_sales_amt) + inv.sum(msrp_inv_amt))；销售侧 this period 区间且全渠道（整表 REMOVEFILTERS 两张渠道维度表 + 不施加 Button_Store_Name 过滤），库存侧快照日单日 | percent_0dp → `#,##0%`             |

### 1.3 时间口径

| 口径                              | 时间范围                                                                                                                                     | 适用指标                                         |
| --------------------------------- | -------------------------------------------------------------------------------------------------------------------------------------------- | ------------------------------------------------ |
| This Period（区间类）             | dt ∈ [Slicer_Time_Frame_Min_This[TimeFrame_Min], Slicer_Time_Frame_Max_This[TimeFrame_Max]]                                                 | SLS Amt、SLS Unit、SLS Amt% 分子分母、ST% 销售侧（全渠道） |
| Last Period（vs LP 基线，区间类） | dt ∈ [Slicer_Time_Frame_Min_Last[TimeFrame_Min], Slicer_Time_Frame_Max_Last[TimeFrame_Max]]（商品维度为 product_type_prev 上年同季：Season 行按当前行值、其余行按切片器选中值）                                                 | LP SLS Amt（vs LP 金额同比的基期）、LP SLS Amt%（中间度量值，当前无引用） |
| End Period This（期末时点类）     | end period 最后一天 = Slicer_Time_Frame_Max_This[TimeFrame_Max]（直接单日过滤）    | EOH Unit、ST% 库存侧                             |
| End Period LP（期末时点类）       | end period LP 最后一天 = Slicer_Time_Frame_Max_Last[TimeFrame_Max]（直接单日过滤；商品维度为 product_type_prev 上年同季） | LP EOH Unit（vs LP 的 last 侧）                  |

说明：

- 两张 s02 表日期字段均为 dt（非 data_date）
- 期末时点为 end period 最后一天（This = Max_This 表 TimeFrame_Max、LP = Max_Last 表 TimeFrame_Max，直接单日过滤），与口径描述一致；快照表按日存储，期末时点只取单日，对整段区间求和会把库存重复计数；该日快照缺数时指标为空，不回退取范围内最近一天

### 1.4 币种口径

- SLS Amt 为 currency 类指标：货币符号由币种切片器（Slicer_Currency_Selection）决定，千分位整数；数据底表金额仅存储 CNY，Value 层完成汇率换算（原始值 ÷ Currency_ExchangeRate，RMB 汇率 = 1 时换算前后值相同），Display 层仅拼接币种符号
- 占比 / 数量 / 比率类指标不涉及币种换算：占比分子分母同币种，换算与否比值不变

### 1.5 占比分母机制

口径「该 dimension 占 Handbags total 的比例」的分母实现：

- 分母对 trade 表五个动态维度列（spu_model / ax_sub_class / product_type / ax_class / sku_size）整体施加 `ALLSELECTED`：移除行区域分组筛选（单选移除单列、多选移除多列），恢复外部查询筛选状态——**Handbags 前置筛选（Slicer_AX_Class 经模型关系传导）与全部外部切片器筛选保留**
- Handbags 前置筛选经 Slicer_AX_Class 与 s02_trade_sku_data_d 的一对多关系传导（筛选器位于 Slicer_AX_Class 表列，不在 trade[ax_class] 列上），ALLSELECTED(trade 五列) 不触及该筛选器，分母恒为 Handbags 范围；Category 模式下分母 = Handbags total（行值唯一 → 该行占比 100%，为口径正确语义）
- 不使用 REMOVEFILTERS(五列)——其会移除列上全部筛选器（含外部显式筛选），在 Handbags 前置筛选被直接配置于 trade[ax_class] 列（而非经 Slicer_AX_Class 关系传导）的场景下会误删，ALLSELECTED 恢复外部筛选状态无此风险
- **LP 侧差异**：LP 基线把 product_type 的选择替换为 product_type_prev 上年同季，分母不能沿用 ALLSELECTED(trade[product_type])（会与 prev 过滤器对同一列产生语义冲突）。写法改为 ALLSELECTED(四个非 product_type 动态维度列) + REMOVEFILTERS('s02_trade_sku_data_d'[product_type])，再追加外部选中值的 prev 过滤器——分母 = Last Period 中 prev 落在切片器选中值内的全量；Season 行分子按行值取 prev（行 FA26 → 去年 FA25），各行占比之和仍为 100%（见 §3.5）

### 1.6 渠道上下文机制

Button_Store_Name 为断开维度表（DATATABLE），单选，ActualValue 对应 trade 表 shop_name 字段：

- 渠道上下文以 `FILTER(ALL(trade[shop_name]), 条件)` 实现：ALL 提取 shop_name 全值域，FILTER 按当前选择保留目标值，作为 CALCULATE 筛选参数整体替换 shop_name 列筛选——IF 分支均为 FILTER 迭代表，表语义完整传递（TREATAS 经 IF 分支会被降级为标量，禁用）
- 非 TTL：`FILTER(ALL(trade[shop_name]), trade[shop_name] = 实际值)` 精确限定单店铺
- TTL：`FILTER(ALL(trade[shop_name]), trade[shop_name] IN 六个实际值)` 显式 IN 全部店铺值（TM / JD / RLE_CN / DY_Family / DY_W / DY_M，排除 TTL 自身与非枚举值），等价全渠道口径且排除 shop_name 空白 / 非枚举记录
- 渠道上下文作用于除 ST% 外的全部 trade 侧指标（SLS Amt / SLS Unit / SLS Amt% 分子分母）；inv 表无渠道字段，库存侧指标（EOH Unit、ST% 库存侧）不受渠道选择影响
- **ST% 例外**：ST% 销售侧分子既不施加 `__StoreFilter`，也整表 `REMOVEFILTERS('Slicer_Platform_Selection')` / `REMOVEFILTERS('Slicer_Store_Name')` —— 全局渠道切片器与 trade 表是一对多关系，其筛选会经关系传导到 `s02_trade_sku_data_d`，仅去掉 `__StoreFilter` 不足以全渠道；必须整表移除两张渠道维度表（对事实表做整表移除会误删行维度 / 品类经关系传播的筛选）。库存侧 inv 无渠道字段，天然全渠道，两侧口径由此对齐

---

## 2. 现状分析

- 数据底表 `s02_trade_sku_data_d`（SKU 粒度交易表，dt 日粒度）：net_sales_amt 为 Power Query 取数新增列（行级 `ROUND(product_qty * sales_price, 6)` 生成，模型内存在，数据库无此列——测试 SQL 验证时按行级乘积还原）；product_qty 为净销售数量口径字段；维度含 dt、shop_name、ax_class、spu_model、ax_sub_class、product_type、sku_size 及其余商品维度字段
- 数据底表 `s02_inventory_stock_sales_detail_d`（库存+销售+补货 SKU 模型表，dt 日快照）：inv_qty（库存数量，EOH Unit 口径字段；v1.4 前取 stock_inv_qty）、msrp_inv_amt（吊牌库存金额，ST% 库存侧口径字段）；**五动态维度字段齐备**（spu_model / ax_sub_class / product_type / ax_class / sku_size，已逐一核对数据字典），行上字段谓词桥接全模式可行；**无 shop_name / platform 字段**（渠道筛选不影响库存侧）
- 两张事实表之间无模型关系：行维度值（trade 表字段）向库存类指标的传递经 DAX 行上字段谓词匹配（SUMX + FILTER）显式桥接——仅 ISINSCOPE 判定为行上的字段参与匹配（精确传当前行值），非行字段放行（不传递值域，纯库存无销售的组合不漏算），并叠加 inv[ax_class] = "Handbags" 条件（Size 模式下必需——尺码值跨品类通用；其余模式下防止维度值跨品类重叠的边角数据混入）
- Field_Parameter_Store_Name 字段参数表已存在：五行五字段（spu_model / ax_sub_class / product_type / ax_class / sku_size，NAMEOF 引用 s02_trade_sku_data_d 列），含 Label 显示列（Model / Subclass / Season / Category / Size）与订单排序列
- Button_Store_Name 按钮表已存在：Label / ActualValue / SortOrder 三列，TTL 与六个店铺实际值（TM / JD / RLE_CN / DY_Family / DY_W / DY_M），与事实表无关系（断开维度）
- Handbags 前置筛选由页面视觉对象筛选器（Slicer_AX_Class[ax_class] = "Handbags"）实现，依赖 Slicer_AX_Class 与 s02_trade_sku_data_d 的模型关系向 trade 侧传导；inv 侧由度量值内显式条件保证，不依赖该筛选器
- 日期筛选器（Min_This / Max_This / Min_Last / Max_Last）为断开维度，时间范围在 DAX 中显式筛选
- 字段名与日期字段（dt）已逐一核对数据字典

---

## 3. 方案设计

### 3.1 度量值分层

```
Value（口径计算）
←  分子 / 分母时间范围显式筛选（This Period / Last Period / 双期快照日）
←  渠道上下文：Button_Store_Name 单选 FILTER(ALL(trade[shop_name]), 条件)
      施加（非 TTL = 列值等于实际值；TTL = IN 六个实际值）
      例外：ST% 销售侧全渠道（不施加该过滤 + 整表 REMOVEFILTERS
      两张渠道维度表，切断全局渠道切片器经关系的传导）
←  vs LP 基线商品维度：Last Period 聚合内移除 Slicer_Product_Type 与
      trade[product_type] 列两层筛选，改按 product_type_prev 过滤
      （Season 行取当前行季度的上年同季；其余行取切片器选中值的上年同季）
←  SLS Amt% 分母：This 侧 ALLSELECTED(trade 五个动态维度列)；LP 侧
      ALLSELECTED(trade 四个非 product_type 动态维度列) + REMOVEFILTERS(trade[product_type])，
      product_type 由 prev 过滤器接管（移除行区域分组，保留 Handbags 前置筛选与外部切片器）
←  inv 侧聚合：SUMX + FILTER 行上字段谓词匹配（ISINSCOPE 判定行上字段，
      行上字段精确匹配当前行值，非行字段放行）+ inv[ax_class] = "Handbags"
      LP 变体：CALCULATETABLE 内 REMOVEFILTERS('Slicer_Product_Type')，
      Season 谓词改用 product_type_prev（对齐行值的上年同季）
←  金额类 Value 层完成币种汇率换算（原始 CNY ÷ Currency_ExchangeRate）
←  LP 中间度量值（LP SLS Amt% / LP SLS Amt / LP EOH Unit）供 vs LP 派生与行过滤引用
↓
vs LP Value
←  SLS Amt% vs LP：本期金额 / LP 金额 − 1（金额同比，沿用旧度量值名称；
      LP 为 0 或空返回 BLANK，本期为 0 或空且 LP 有值返回 -1）
←  EOH Unit vs LP：this / last − 1（变化率，空值规则与金额同比一致）
↓
Display（格式化显示）
←  currency: 币种符号 & FORMAT(#,##0)；integer: FORMAT(#,##0)
←  percent_0dp: FORMAT(#,##0%)（不含正号）
←  空值按格式显示对应的 0（金额 币种符号 & 0、数量 0、百分比 0%），空值文本不带小数位；
      极小负值在文本前补负号；Value 层保持返回 BLANK；空值显示 "-" 的写法以注释保留
↓
IsEmpty（行可见性）
←  七个 Value 全 BLANK → 0；任一有值 → 1（只判断是否为空）
    ↓
Row IsVisible（行可见性判定）
    ←  判断：SLS Amt TY / LP <> 0，EOH Unit TY / LP > 0，任一成立返回 1，否则 0
    ←  用于视觉对象级别筛选（= 1），隐藏本期 / LP 均无销售金额且期末库存数量不大于 0 的行
```

### 3.2 字段参数路由机制

- **不依赖参数表的天然路由**：行区域字段参数列（Field_Parameter_Store_Name[Field_Parameter_Store_Name]）由引擎展开为所选字段的实际值，行筛选直接落在 s02_trade_sku_data_d 对应列上（单选 = 单列筛选，多选 = 多列筛选交集）——trade 侧分子聚合自动限定当前行值，无需读参数字段名
- **行上字段判定**：`ISINSCOPE(trade 表五个动态维度列)` 逐列判定——处于行上的字段返回 TRUE（参与 inv 侧桥接匹配），非行字段返回 FALSE（放行）；判定基于 trade 表列本身，不读参数表，多选时多个字段同时为 TRUE，天然支持任意组合
- **当前行值读取**：`VALUES(trade[字段])` 在矩阵行上下文求值——行上字段返回当前行值（单值），非行字段返回当前筛选上下文可见值域（谓词短路，不参与匹配）
- **两类机制的去分支化**：① SLS Amt% 分母——This 侧 ALLSELECTED(trade 五列) 整体移除行区域分组；LP 侧 ALLSELECTED(四个非 product_type 列) + REMOVEFILTERS(trade[product_type])，product_type 由 prev 过滤器接管（见 §3.5）；② inv 侧聚合——SUMX + FILTER 五谓词（行上字段启用、非行字段短路放行；LP 侧 Season 谓词改用 product_type_prev），任意字段组合同一套逻辑
- **总计行自洽**：开启总计行时 ISINSCOPE 全 FALSE，分子聚合为全 Handbags 合计、占比分母同范围（100%）、inv 侧五谓词全放行（Handbags 全量库存），行值域与总计对齐

### 3.3 inv 侧行上字段谓词桥接

行维度值向 s02_inventory_stock_sales_detail_d 的传递（SUMX + FILTER 谓词匹配）：

- **迭代基础集**：`CALCULATETABLE(inv 表, inv[ax_class] = "Handbags", inv[dt] = 期末快照日)`——快照日单日 Handbags 全部实际行（SKU 粒度，非五列值域笛卡尔积，无组合爆炸）
- **五谓词 AND 匹配**：每个动态维度列一个谓词 `(NOT ISINSCOPE(trade[字段])) || (inv[同名字段] IN VALUES(trade[字段]))`——行上字段启用精确匹配（IN 当前行值，单值），非行字段短路放行（不传 trade 值域，纯库存无销售记录的 SPU / 子类 / 季节 / 尺码组合不漏算）
- **聚合**：SUMX 对谓词命中的行累加 inv_qty（EOH Unit）/ msrp_inv_amt（ST% 库存侧）
- 单选模式语义与逐字段 TREATAS 等价（行上字段 IN 单值 = TREATAS 传单值）；多选模式行上多字段同时匹配，任意组合同一套逻辑
- `inv[ax_class] = "Handbags"` 统一叠加：Size 模式下必需（尺码值跨品类通用，不限定会混入其他品类同尺码库存）；其余模式下为口径保险（维度值跨品类重叠时以 ax_class 为准）
- 与 inv 表已建关系的外部商品维度切片器（Division 等）经 CALCULATETABLE 自动传导，不在桥接谓词内重复处理
- 期末日期 = end period 最后一天直接读断开日期表（This = Max_This[TimeFrame_Max] / LP = Max_Last[TimeFrame_Max]，直接单日过滤），读值不随行上下文 / 切片器漂移
- 总计行（ISINSCOPE 全 FALSE）五谓词全放行 → Handbags 全量库存，行值域与总计自洽
- **LP 变体**：product_type 谓词改为 `product_type_prev` 过滤——`IF(__InSeason, prev IN __RowSeason, prev IN __SelectedPTSlicer)`（Season 行取当前行季度的上一季，其余模式 / 小计 / 总计取切片器选中值），`CALCULATETABLE` 内追加 `REMOVEFILTERS('Slicer_Product_Type')`，其余四谓词不变（见 §3.5）

### 3.4 度量值命名与组织

- 命名规则：模块前缀 `Handbags Sales` + 指标名 + 层次后缀（Value / Display）；LP 中间度量值在指标名前加 `LP`；行可见性为 `Handbags Sales IsEmpty`
- Display Folder：`Handbags Sales by Dimension\Base Metrics`、`Handbags Sales by Dimension\Formatting`、`Handbags Sales by Dimension\IsEmpty`
- 度量值统一存放于 `_Measures` 隐藏表

### 3.5 vs LP 基线的 product_type 上年同季映射（两层移除）

本模块与其余模块的关键差异：矩阵行来自字段参数，字段值**直接取自 `s02_trade_sku_data_d` 列**，不是 Slicer_ 维度表字段。因此 row 上的 Season 维度会产生一个落在事实表列上的行筛选，它与 Slicer_Product_Type 经 1:N 关系传导的筛选是**两个独立来源**：

| 筛选来源 | 作用位置 | 是否被 `REMOVEFILTERS('Slicer_Product_Type')` 移除 |
| --- | --- | --- |
| 全局切片器 Slicer_Product_Type | 经关系传导到 trade / inv 的 product_type 列 | 是 |
| 字段参数行（Season 模式） | 直接是 `s02_trade_sku_data_d[product_type]` 列上的行筛选 | **否** |

若只移除切片器、保留行筛选：行 FA26 的 LP 聚合会同时要求 `product_type = FA26` 且 `product_type_prev = FA26`，结果为空（去年是 FA25）。因此 Last Period 聚合必须**两层都移除**，再按 prev 过滤：

1. `REMOVEFILTERS('Slicer_Product_Type')`：解除全局多选切片器。
2. `REMOVEFILTERS('s02_trade_sku_data_d'[product_type])`：解除事实表列上的行筛选（Season 模式必需；其余模式无行筛选，移除后仅剩无 product_type 筛选的状态）。
3. 追加 `FILTER(ALL(trade[product_type_prev]), trade[product_type_prev] IN 选中值)`。

**选中值的取法（行级 vs 外部选中值）**：

- 分子（LP 金额）：`VAR __InSeason = ISINSCOPE(trade[product_type])`；`__RowSeason = VALUES(trade[product_type])`；`__SelectedPTSlicer = VALUES('Slicer_Product_Type'[product_type])`（在移除筛选之前捕获）。prev 过滤器内写 `IF(__InSeason, prev IN __RowSeason, prev IN __SelectedPTSlicer)`——Season 行按当前行季度取上年同季（行 FA26 → 去年 FA25），其余模式 / 小计 / 总计按切片器选中值。
- 分母（LP 占比）：必须用**切片器外部选中值**（`__SelectedPTSlicer`）构造 prev 过滤器，不能用行值；否则 Season 行占比恒 100%。分母同时用 `ALLSELECTED(trade 四个非 product_type 动态维度列)` 移除行区域分组，product_type 列用 `REMOVEFILTERS(trade[product_type])` 单独接管——避免 ALLSELECTED(product_type) 与 REMOVEFILTERS 切片器对「外部筛选是否恢复」产生歧义。

**库存侧**：Slicer_Product_Type 同样经关系传导到 `s02_inventory_stock_sales_detail_d`，LP 快照聚合的 `CALCULATETABLE` 内需 `REMOVEFILTERS('Slicer_Product_Type')`；Season 谓词由 `product_type IN 行值` 改为 `IF(__InSeason, product_type_prev IN 行值, product_type_prev IN 切片器选中值)`（行 FA26 取去年 FA25 的库存）。This 侧 EOH 不变。

**边界与约束**：

- 只移除事实表的 `product_type` 列，**禁止** `REMOVEFILTERS('s02_trade_sku_data_d')` 整表移除（会清掉 Handbags / 行维度 / 渠道经关系传播的筛选）。
- 若页面存在直接配置在 `trade[product_type]` 列上的外部筛选（而非 Slicer_Product_Type），会被一并移除；本页面的商品维度筛选均来自 Slicer_ 维度表，不受影响。
- 切片器未选 / 全选时，prev 落在切片器表值域之外的行（product_type 为空、最新一季的下一季名）不计入 LP，与既有待业务确认事项 §3 口径一致。

---

## 4. 度量值实现

### 4.1 Handbags Sales SLS Amt Value（当期净销售金额）

```dax
Handbags Sales SLS Amt Value =
// ========================================
// 度量值: Handbags Sales SLS Amt Value
// 中文名: 当期净销售金额
// Display Folder: Handbags Sales by Dimension\Base Metrics
// 用途: 当前行维度值（字段参数动态切换：spu_model / ax_sub_class / product_type /
//       ax_class / sku_size）This Period 净销售金额（当前币种，当前渠道）
// 依赖: Slicer_Time_Frame_Min_This[TimeFrame_Min] / Slicer_Time_Frame_Max_This[TimeFrame_Max]
//       Button_Store_Name[ActualValue]
//       Slicer_Currency_Selection[Currency_ExchangeRate]
// 口径: 时间范围看 this period；该 dimension 下 sum(net_sales_amt)
// 数据底表: s02_trade_sku_data_d
// 行维度传递: 行区域字段参数列（引擎自动展开）使行筛选直接落在 trade 表当前
//       维度列上（单选单列 / 多选多列），聚合自动限定当前行值，无需路由
// 渠道: Button_Store_Name 单选——非 TTL 限定单店铺，TTL 显式 IN 六个实际值
//       （TM / JD / RLE_CN / DY_Family / DY_W / DY_M，排除空白与非枚举值）
// 前置筛选: Handbags（页面视觉对象筛选器 Slicer_AX_Class 经关系传导）自动生效
// 币种: 数据底表仅存 CNY，Value 层换算为当前币种金额（原始值 ÷ 汇率）；
//       RMB 汇率 = 1 时换算前后值相同
// ========================================

// ── This Period 时间区间 ──
VAR __PeriodMin = SELECTEDVALUE(Slicer_Time_Frame_Min_This[TimeFrame_Min])
VAR __PeriodMax = SELECTEDVALUE(Slicer_Time_Frame_Max_This[TimeFrame_Max])

// ── 渠道上下文（Button_Store_Name 单选；TTL = IN 全部店铺实际值）──
VAR __Store = SELECTEDVALUE('Button_Store_Name'[ActualValue], "TTL")
VAR __IsAllStore = (__Store = "TTL")
VAR __StoreFilter =
    FILTER(
        ALL('s02_trade_sku_data_d'[shop_name]),
        IF(__IsAllStore,
            's02_trade_sku_data_d'[shop_name] IN {"TM", "JD", "RLE_CN", "DY_Family", "DY_W", "DY_M"},
            's02_trade_sku_data_d'[shop_name] = __Store)
    )

// ── 币种汇率（RMB = 1；USD 动态取自数仓汇率表）──
VAR __ExchangeRate = SELECTEDVALUE(Slicer_Currency_Selection[Currency_ExchangeRate], 1)

// ── 当前行维度值 This Period 净销售金额（原始 CNY）──
VAR __BaseValue =
    CALCULATE(
        SUM('s02_trade_sku_data_d'[net_sales_amt]),
        __StoreFilter,
        's02_trade_sku_data_d'[dt] >= __PeriodMin,
        's02_trade_sku_data_d'[dt] <= __PeriodMax
    )

RETURN
    DIVIDE(__BaseValue, __ExchangeRate)   // BLANK ÷ 汇率 = BLANK（当期无销售数据返回空）
```

### 4.2 Handbags Sales SLS Amt Display（当期净销售金额显示）

```dax
Handbags Sales SLS Amt Display =
// ========================================
// 度量值: Handbags Sales SLS Amt Display
// 中文名: 当期净销售金额显示
// Display Folder: Handbags Sales by Dimension\Formatting
// 用途: currency 格式化（币种符号 + 千分位整数，符号由币种切片器决定）
// 依赖: [Handbags Sales SLS Amt Value], Slicer_Currency_Selection[Currency_Symbol]
// 数据格式: 币种符号 & #,##0（如 ¥1,000 / $1,000）
// 空值规则（两套写法二选一，见 RETURN；数值层 Value 保持返回 BLANK，不补 0）:
//   方案一（当前启用）: 空值显示 币种符号 & 0
//   方案二（停用）  : 空值显示 "-"
// 极小负值: 负数四舍五入后为 0 时 FORMAT 不输出负号，在文本前补负号
// ========================================
    VAR __RawValue = [Handbags Sales SLS Amt Value]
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

### 4.3 Handbags Sales SLS Amt% Value（当期销售金额占比）

```dax
Handbags Sales SLS Amt% Value =
// ========================================
// 度量值: Handbags Sales SLS Amt% Value
// 中文名: 当期销售金额占比
// Display Folder: Handbags Sales by Dimension\Base Metrics
// 用途: 当前行维度值占 Handbags total 的销售金额比例（This Period 区间，当前渠道），
//       行维度经字段参数动态切换（单选 / 多选统一）
// 依赖: Slicer_Time_Frame_Min_This[TimeFrame_Min] / Slicer_Time_Frame_Max_This[TimeFrame_Max]
//       Button_Store_Name[ActualValue]
// 口径: 时间范围看 this period；
//       分子：该 dimension 下 sum(net_sales_amt)；
//       分母：Handbags 筛选范围内 sum(net_sales_amt)
// 数据底表: s02_trade_sku_data_d
// 分母机制: ALLSELECTED(trade 五个动态维度列) 整体移除行区域分组筛选（单选移除
//       单列、多选移除多列），恢复外部查询筛选状态；Handbags 前置筛选位于
//       Slicer_AX_Class 表列（经模型关系传导），不受 trade 列 ALLSELECTED 影响，
//       分母恒为 Handbags 范围；Category 模式下分母 = Handbags total（行值唯一，
//       占比 100% 为口径正确语义）
//       不使用 REMOVEFILTERS——其会移除列上全部筛选器（含外部显式筛选），
//       Handbags 前置筛选被直接配置于 trade[ax_class] 列的场景下会误删
// 币种: 分子分母为同表同币种金额（底表 CNY），占比不受币种选择影响
// ========================================

// ── This Period 时间区间 ──
VAR __PeriodMin = SELECTEDVALUE(Slicer_Time_Frame_Min_This[TimeFrame_Min])
VAR __PeriodMax = SELECTEDVALUE(Slicer_Time_Frame_Max_This[TimeFrame_Max])

// ── 渠道上下文（TTL = IN 全部店铺实际值）──
// FILTER(ALL(shop_name), 条件)：IF 分支均为 FILTER 迭代表，表语义完整传递
VAR __Store = SELECTEDVALUE('Button_Store_Name'[ActualValue], "TTL")
VAR __IsAllStore = (__Store = "TTL")
VAR __StoreFilter =
    FILTER(
        ALL('s02_trade_sku_data_d'[shop_name]),
        IF(__IsAllStore,
            's02_trade_sku_data_d'[shop_name] IN {"TM", "JD", "RLE_CN", "DY_Family", "DY_W", "DY_M"},
            's02_trade_sku_data_d'[shop_name] = __Store)
    )

// ── 分子：当前行维度值 This Period 净销售金额（行筛选自动传导）──
VAR __Numerator =
    CALCULATE(
        SUM('s02_trade_sku_data_d'[net_sales_amt]),
        __StoreFilter,
        's02_trade_sku_data_d'[dt] >= __PeriodMin,
        's02_trade_sku_data_d'[dt] <= __PeriodMax
    )

// ── 分母：Handbags 范围内全量 This Period 净销售金额 ──
// ALLSELECTED 五列整体移除行区域分组（单选 / 多选统一），保留外部筛选
VAR __Denominator =
    CALCULATE(
        SUM('s02_trade_sku_data_d'[net_sales_amt]),
        __StoreFilter,
        ALLSELECTED(
            's02_trade_sku_data_d'[spu_model],
            's02_trade_sku_data_d'[ax_sub_class],
            's02_trade_sku_data_d'[product_type],
            's02_trade_sku_data_d'[ax_class],
            's02_trade_sku_data_d'[sku_size]
        ),
        's02_trade_sku_data_d'[dt] >= __PeriodMin,
        's02_trade_sku_data_d'[dt] <= __PeriodMax
    )

RETURN
    DIVIDE(__Numerator, __Denominator)
```

### 4.4 Handbags Sales SLS Amt% Display（当期销售金额占比显示）

```dax
Handbags Sales SLS Amt% Display =
// ========================================
// 度量值: Handbags Sales SLS Amt% Display
// 中文名: 当期销售金额占比显示
// Display Folder: Handbags Sales by Dimension\Formatting
// 用途: percent_0dp 格式化（百分比整数，不含正号）
// 依赖: [Handbags Sales SLS Amt% Value]
// 数据格式: #,##0%（如 26%）
// 空值规则（两套写法二选一，见 RETURN；数值层 Value 保持返回 BLANK，不补 0）:
//   方案一（当前启用）: 空值直接显示 "0%"（不带小数位）；后续计算值改为一位小数时，
//            计算得到的 0 显示 "0.0%"，可与空值的 "0%" 区分
//   方案二（停用）  : 空值显示 "-"
// 极小负值: 负数四舍五入后为 0 时 FORMAT 不输出负号，在文本前补负号（显示 -0%）
// ========================================
    VAR __RawValue = [Handbags Sales SLS Amt% Value]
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

### 4.5 Handbags Sales LP SLS Amt% Value（LP 销售金额占比，中间度量值）

```dax
Handbags Sales LP SLS Amt% Value =
// ========================================
// 度量值: Handbags Sales LP SLS Amt% Value
// 中文名: LP 销售金额占比（LP 占比，中间度量值）
// Display Folder: Handbags Sales by Dimension\Base Metrics
// 用途: Last Period 销售金额占比。v1.4 起 vs LP 改为金额同比，本度量值不再被任何度量值引用，
//       保留在模型中不删除、不改动；后续需要 LP 占比时可直接引用，不直接进视觉对象
// 依赖: Slicer_Time_Frame_Min_Last[TimeFrame_Min] / Slicer_Time_Frame_Max_Last[TimeFrame_Max]
//       Button_Store_Name[ActualValue]
// 口径: 与 SLS Amt% 同构（渠道上下文、分母移除行区域分组），仅时间范围替换为
//       Last Period 日期切片器；LP 基线商品维度 = product_type 上年同季
// 映射: 行来自字段参数、字段值直接取自 trade 列，Last Period 聚合需两层移除——
//       REMOVEFILTERS('Slicer_Product_Type')（全局切片器经关系传导）+
//       REMOVEFILTERS(trade[product_type])（Season 行直接落在事实表列上的行筛选），
//       再按 product_type_prev IN 选中值过滤；只移除 product_type 列，禁止整表移除事实表
// 选中值: Season 行按当前行季度的上年同季（行 FA26 → 去年 FA25）；
//       其余模式 / 小计 / 总计按切片器选中值；占比分母统一用切片器外部选中值
// ========================================

// ── Last Period 时间区间（vs LP 基线）──
VAR __PeriodMin_LP = SELECTEDVALUE(Slicer_Time_Frame_Min_Last[TimeFrame_Min])
VAR __PeriodMax_LP = SELECTEDVALUE(Slicer_Time_Frame_Max_Last[TimeFrame_Max])

// ── 渠道上下文（TTL = IN 全部店铺实际值）──
// FILTER(ALL(shop_name), 条件)：IF 分支均为 FILTER 迭代表，表语义完整传递
VAR __Store = SELECTEDVALUE('Button_Store_Name'[ActualValue], "TTL")
VAR __IsAllStore = (__Store = "TTL")
VAR __StoreFilter =
    FILTER(
        ALL('s02_trade_sku_data_d'[shop_name]),
        IF(__IsAllStore,
            's02_trade_sku_data_d'[shop_name] IN {"TM", "JD", "RLE_CN", "DY_Family", "DY_W", "DY_M"},
            's02_trade_sku_data_d'[shop_name] = __Store)
    )

// ── product_type 上年同季：必须在移除筛选【之前】捕获选中值 ──
VAR __SelectedPTSlicer = VALUES('Slicer_Product_Type'[product_type])
VAR __InSeason = ISINSCOPE('s02_trade_sku_data_d'[product_type])
VAR __RowSeason = VALUES('s02_trade_sku_data_d'[product_type])
VAR __PrevFilterTradeRow =
    FILTER(
        ALL('s02_trade_sku_data_d'[product_type_prev]),
        IF(
            __InSeason,
            's02_trade_sku_data_d'[product_type_prev] IN __RowSeason,
            's02_trade_sku_data_d'[product_type_prev] IN __SelectedPTSlicer
        )
    )
VAR __PrevFilterTradeTotal =
    FILTER(
        ALL('s02_trade_sku_data_d'[product_type_prev]),
        's02_trade_sku_data_d'[product_type_prev] IN __SelectedPTSlicer
    )

// ── 分子：当前行维度值 Last Period 净销售金额（行级 prev）──
VAR __Numerator =
    CALCULATE(
        SUM('s02_trade_sku_data_d'[net_sales_amt]),
        __StoreFilter,
        REMOVEFILTERS('Slicer_Product_Type'),
        REMOVEFILTERS('s02_trade_sku_data_d'[product_type]),
        __PrevFilterTradeRow,
        's02_trade_sku_data_d'[dt] >= __PeriodMin_LP,
        's02_trade_sku_data_d'[dt] <= __PeriodMax_LP
    )

// ── 分母：Handbags 范围内全量 Last Period 净销售金额（外部选中值的 prev）──
// ALLSELECTED 移除四个非 product_type 动态维度的行分组；product_type 由
// REMOVEFILTERS + prev 过滤器接管，避免与切片器外部筛选恢复语义冲突
VAR __Denominator =
    CALCULATE(
        SUM('s02_trade_sku_data_d'[net_sales_amt]),
        __StoreFilter,
        ALLSELECTED(
            's02_trade_sku_data_d'[spu_model],
            's02_trade_sku_data_d'[ax_sub_class],
            's02_trade_sku_data_d'[ax_class],
            's02_trade_sku_data_d'[sku_size]
        ),
        REMOVEFILTERS('Slicer_Product_Type'),
        REMOVEFILTERS('s02_trade_sku_data_d'[product_type]),
        __PrevFilterTradeTotal,
        's02_trade_sku_data_d'[dt] >= __PeriodMin_LP,
        's02_trade_sku_data_d'[dt] <= __PeriodMax_LP
    )

RETURN
    DIVIDE(__Numerator, __Denominator)
```

### 4.6 Handbags Sales SLS Amt% vs LP Value（销售金额 vs LP 金额同比，沿用旧度量值名称）

```dax
Handbags Sales SLS Amt% vs LP Value =
// ========================================
// 度量值: Handbags Sales SLS Amt% vs LP Value
// 中文名: 销售金额 vs LP（金额同比变化率）
// Display Folder: Handbags Sales by Dimension\Base Metrics
// 用途: 本期销售金额 / LP 销售金额 − 1（金额同比，原始比率，Display 层按百分比整数格式化）
//       度量值名称沿用旧名（名称中的 Amt% 不代表当前口径）：页面已按该名称配置，
//       改名需要重新拉取度量配置，因此只改计算逻辑、不改名
// 依赖: [Handbags Sales SLS Amt Value], [Handbags Sales LP SLS Amt Value],
//       Slicer_Currency_Selection[Currency_ExchangeRate]
// 币种: SLS Amt Value 已按汇率换算，LP SLS Amt Value 为 CNY 原值——本期金额先乘回
//       汇率还原为 CNY 再相除，同比不受币种选择影响
// 边界: LP 金额为空或 0 → BLANK（Display 显示 0%）；
//       本期金额为空或 0 且 LP 有值 → -1（Display 显示 -100%）；其余 → 本期 / LP − 1
// ========================================
    VAR __ExchangeRate = SELECTEDVALUE(Slicer_Currency_Selection[Currency_ExchangeRate], 1)
    VAR __ThisAmt = [Handbags Sales SLS Amt Value] * __ExchangeRate   // 还原为 CNY 原值（空值相乘仍为空）
    VAR __LastAmt = [Handbags Sales LP SLS Amt Value]

    RETURN
        IF(
            ISBLANK(__LastAmt) || __LastAmt = 0,
            BLANK(),
            IF(
                ISBLANK(__ThisAmt) || __ThisAmt = 0,
                -1,
                DIVIDE(__ThisAmt, __LastAmt) - 1
            )
        )
```

### 4.7 Handbags Sales SLS Amt% vs LP Display（销售金额 vs LP 显示，沿用旧度量值名称）

```dax
Handbags Sales SLS Amt% vs LP Display =
// ========================================
// 度量值: Handbags Sales SLS Amt% vs LP Display
// 中文名: 销售金额 vs LP 显示
// Display Folder: Handbags Sales by Dimension\Formatting
// 用途: percent_0dp 格式化（百分比整数，不含正号）；度量值名称沿用旧名，页面已配置，不改名
// 依赖: [Handbags Sales SLS Amt% vs LP Value]
// 数据格式: #,##0%（如 26% / -3%）
// 空值规则（两套写法二选一，见 RETURN；数值层 Value 保持返回 BLANK，不补 0）:
//   方案一（当前启用）: 空值直接显示 "0%"（不带小数位），计算值再格式化
//   方案二（停用）  : 空值显示 "-"
// 极小负值: 负数四舍五入后为 0 时 FORMAT 不输出负号，在文本前补负号（显示 -0%）
// ========================================
    VAR __RawValue = [Handbags Sales SLS Amt% vs LP Value]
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

### 4.8 Handbags Sales SLS Unit Value（当期净销售数量）

```dax
Handbags Sales SLS Unit Value =
// ========================================
// 度量值: Handbags Sales SLS Unit Value
// 中文名: 当期净销售数量
// Display Folder: Handbags Sales by Dimension\Base Metrics
// 用途: 当前行维度值 This Period 净销售数量（当前渠道），行维度经字段参数动态切换
// 依赖: Slicer_Time_Frame_Min_This[TimeFrame_Min] / Slicer_Time_Frame_Max_This[TimeFrame_Max]
//       Button_Store_Name[ActualValue]
// 口径: 时间范围看 this period；该 dimension 下 sum(product_qty)
// 数据底表: s02_trade_sku_data_d
// 行维度传递: 行筛选自动落在 trade 表当前维度列上（单选单列 / 多选多列），无需路由
// 说明: 数量类指标，不涉及币种换算
// ========================================

// ── This Period 时间区间 ──
VAR __PeriodMin = SELECTEDVALUE(Slicer_Time_Frame_Min_This[TimeFrame_Min])
VAR __PeriodMax = SELECTEDVALUE(Slicer_Time_Frame_Max_This[TimeFrame_Max])

// ── 渠道上下文（TTL = IN 全部店铺实际值）──
VAR __Store = SELECTEDVALUE('Button_Store_Name'[ActualValue], "TTL")
VAR __IsAllStore = (__Store = "TTL")
VAR __StoreFilter =
    FILTER(
        ALL('s02_trade_sku_data_d'[shop_name]),
        IF(__IsAllStore,
            's02_trade_sku_data_d'[shop_name] IN {"TM", "JD", "RLE_CN", "DY_Family", "DY_W", "DY_M"},
            's02_trade_sku_data_d'[shop_name] = __Store)
    )

RETURN
    CALCULATE(
        SUM('s02_trade_sku_data_d'[product_qty]),
        __StoreFilter,
        's02_trade_sku_data_d'[dt] >= __PeriodMin,
        's02_trade_sku_data_d'[dt] <= __PeriodMax
    )
```

### 4.9 Handbags Sales SLS Unit Display（当期净销售数量显示）

```dax
Handbags Sales SLS Unit Display =
// ========================================
// 度量值: Handbags Sales SLS Unit Display
// 中文名: 当期净销售数量显示
// Display Folder: Handbags Sales by Dimension\Formatting
// 用途: integer 格式化（千分位整数）
// 依赖: [Handbags Sales SLS Unit Value]
// 数据格式: #,##0（如 12,345）
// 空值规则（两套写法二选一，见 RETURN；数值层 Value 保持返回 BLANK，不补 0）:
//   方案一（当前启用）: 空值显示 "0"
//   方案二（停用）  : 空值显示 "-"
// 极小负值: 负数四舍五入后为 0 时 FORMAT 不输出负号，在文本前补负号（显示 -0）
// ========================================
    VAR __RawValue = [Handbags Sales SLS Unit Value]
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

### 4.10 Handbags Sales EOH Unit Value（当期期末库存数量）

```dax
Handbags Sales EOH Unit Value =
// ========================================
// 度量值: Handbags Sales EOH Unit Value
// 中文名: 当期期末库存数量
// Display Folder: Handbags Sales by Dimension\Base Metrics
// 用途: 当前行维度值期末库存数量（This 期末快照日单日时点），行维度经字段参数
//       动态切换（单选 / 多选统一），跨表行上字段谓词桥接
// 依赖: Slicer_Time_Frame_Max_This[TimeFrame_Max]（end period 最后一天，直接单日过滤）
// 口径: 时间范围看 this period 最后一天（end period 最后一天 = Max_This 表
//       TimeFrame_Max，直接单日过滤）；
//       该 dimension 下 sum(inv_qty)
// 数据底表: s02_inventory_stock_sales_detail_d
// 行维度传递: 两表无模型关系——SUMX + FILTER 行上字段谓词匹配：
//       ISINSCOPE(trade 五列) 判定行上字段，行上字段 IN 当前行值精确匹配，
//       非行字段短路放行（不传值域，纯库存无销售记录的 SPU / 子类 / 季节 /
//       尺码组合不漏算）；统一叠加 inv[ax_class] = "Handbags"
//       （Size 模式必需——尺码值跨品类通用；其余模式为口径保险）
// 渠道: inv 表无 shop_name / platform 字段，本指标不受渠道选择影响
// 说明: 期末时点只取快照日单日，对区间求和会重复计数库存；
//       总计行（ISINSCOPE 全 FALSE）五谓词全放行 → Handbags 全量库存
// ========================================

// ── this period筛选 期末日期：end period 最后一天 = Max_This 表 TimeFrame_Max（直接单日过滤）──
VAR __EndPeriodDate_This = SELECTEDVALUE(Slicer_Time_Frame_Max_This[TimeFrame_Max])

// ── 行上字段判定（不依赖参数表；多选时多字段同时为 TRUE）──
VAR __InSpuModel = ISINSCOPE('s02_trade_sku_data_d'[spu_model])
VAR __InAxSubClass = ISINSCOPE('s02_trade_sku_data_d'[ax_sub_class])
VAR __InSeason = ISINSCOPE('s02_trade_sku_data_d'[product_type])
VAR __InCategory = ISINSCOPE('s02_trade_sku_data_d'[ax_class])
VAR __InSkuSize = ISINSCOPE('s02_trade_sku_data_d'[sku_size])

// ── 当前行维度值（行上字段 = 当前行值单值；非行字段 = 可见值域，谓词短路不启用）──
VAR __RowSpuModel = VALUES('s02_trade_sku_data_d'[spu_model])
VAR __RowAxSubClass = VALUES('s02_trade_sku_data_d'[ax_sub_class])
VAR __RowSeason = VALUES('s02_trade_sku_data_d'[product_type])
VAR __RowCategory = VALUES('s02_trade_sku_data_d'[ax_class])
VAR __RowSkuSize = VALUES('s02_trade_sku_data_d'[sku_size])

// ── 当前行维度值期末库存数量（快照日单日 + Handbags 限定 + 行上字段谓词）──
RETURN
    SUMX(
        FILTER(
            CALCULATETABLE(
                's02_inventory_stock_sales_detail_d',
                's02_inventory_stock_sales_detail_d'[ax_class] = "Handbags",
                's02_inventory_stock_sales_detail_d'[dt] = __EndPeriodDate_This
            ),
            ((NOT __InSpuModel) || ('s02_inventory_stock_sales_detail_d'[spu_model] IN __RowSpuModel)) &&
            ((NOT __InAxSubClass) || ('s02_inventory_stock_sales_detail_d'[ax_sub_class] IN __RowAxSubClass)) &&
            ((NOT __InSeason) || ('s02_inventory_stock_sales_detail_d'[product_type] IN __RowSeason)) &&
            ((NOT __InCategory) || ('s02_inventory_stock_sales_detail_d'[ax_class] IN __RowCategory)) &&
            ((NOT __InSkuSize) || ('s02_inventory_stock_sales_detail_d'[sku_size] IN __RowSkuSize))
        ),
        's02_inventory_stock_sales_detail_d'[inv_qty]
    )
```

### 4.11 Handbags Sales EOH Unit Display（当期期末库存数量显示）

```dax
Handbags Sales EOH Unit Display =
// ========================================
// 度量值: Handbags Sales EOH Unit Display
// 中文名: 当期期末库存数量显示
// Display Folder: Handbags Sales by Dimension\Formatting
// 用途: integer 格式化（千分位整数）
// 依赖: [Handbags Sales EOH Unit Value]
// 数据格式: #,##0（如 45,678）
// 空值规则（两套写法二选一，见 RETURN；数值层 Value 保持返回 BLANK，不补 0）:
//   方案一（当前启用）: 空值显示 "0"
//   方案二（停用）  : 空值显示 "-"
// 极小负值: 负数四舍五入后为 0 时 FORMAT 不输出负号，在文本前补负号（显示 -0）
// ========================================
    VAR __RawValue = [Handbags Sales EOH Unit Value]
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

### 4.12 Handbags Sales LP EOH Unit Value（LP 期末库存数量，中间度量值）

```dax
Handbags Sales LP EOH Unit Value =
// ========================================
// 度量值: Handbags Sales LP EOH Unit Value
// 中文名: LP 期末库存数量（vs LP 对比基线）
// Display Folder: Handbags Sales by Dimension\Base Metrics
// 用途: LP 期末库存数量，供 EOH Unit vs LP 派生引用，不直接进视觉对象
// 依赖: Slicer_Time_Frame_Max_Last[TimeFrame_Max]（end period LP 最后一天，直接单日过滤）
// 口径: 与 EOH Unit 同构（行上字段谓词桥接 + Handbags 限定），期末时点替换为
//       end period LP 最后一天（Max_Last 表 TimeFrame_Max，直接单日过滤）
// 映射: LP 基线商品维度 = product_type 上年同季——CALCULATETABLE 内
//       REMOVEFILTERS('Slicer_Product_Type') 解除全局切片器经关系向 inv 的传导；
//       Season 谓词由 product_type 改为 product_type_prev IN 选中值
//       （Season 行取当前行季度、其余模式 / 小计 / 总计取切片器选中值）
// ========================================

// ── Last period筛选 期末日期（LP）：end period LP 最后一天 = Max_Last 表 TimeFrame_Max（直接单日过滤）──
VAR __EndPeriodDate_LP = SELECTEDVALUE(Slicer_Time_Frame_Max_Last[TimeFrame_Max])

// ── product_type 上年同季：必须在移除筛选【之前】捕获选中值 ──
VAR __SelectedPTSlicer = VALUES('Slicer_Product_Type'[product_type])
VAR __InSeason = ISINSCOPE('s02_trade_sku_data_d'[product_type])
VAR __RowSeason = VALUES('s02_trade_sku_data_d'[product_type])

// ── 行上字段判定（不依赖参数表；多选时多字段同时为 TRUE）──
VAR __InSpuModel = ISINSCOPE('s02_trade_sku_data_d'[spu_model])
VAR __InAxSubClass = ISINSCOPE('s02_trade_sku_data_d'[ax_sub_class])
VAR __InCategory = ISINSCOPE('s02_trade_sku_data_d'[ax_class])
VAR __InSkuSize = ISINSCOPE('s02_trade_sku_data_d'[sku_size])

// ── 当前行维度值（行上字段 = 当前行值单值；非行字段 = 可见值域，谓词短路不启用）──
VAR __RowSpuModel = VALUES('s02_trade_sku_data_d'[spu_model])
VAR __RowAxSubClass = VALUES('s02_trade_sku_data_d'[ax_sub_class])
VAR __RowCategory = VALUES('s02_trade_sku_data_d'[ax_class])
VAR __RowSkuSize = VALUES('s02_trade_sku_data_d'[sku_size])

// ── 当前行维度值 LP 期末库存数量（快照日单日 + Handbags 限定 + 行上字段谓词 + prev）──
RETURN
    SUMX(
        FILTER(
            CALCULATETABLE(
                's02_inventory_stock_sales_detail_d',
                's02_inventory_stock_sales_detail_d'[ax_class] = "Handbags",
                's02_inventory_stock_sales_detail_d'[dt] = __EndPeriodDate_LP,
                REMOVEFILTERS('Slicer_Product_Type')
            ),
            ((NOT __InSpuModel) || ('s02_inventory_stock_sales_detail_d'[spu_model] IN __RowSpuModel)) &&
            ((NOT __InAxSubClass) || ('s02_inventory_stock_sales_detail_d'[ax_sub_class] IN __RowAxSubClass)) &&
            (
                IF(
                    __InSeason,
                    's02_inventory_stock_sales_detail_d'[product_type_prev] IN __RowSeason,
                    's02_inventory_stock_sales_detail_d'[product_type_prev] IN __SelectedPTSlicer
                )
            ) &&
            ((NOT __InCategory) || ('s02_inventory_stock_sales_detail_d'[ax_class] IN __RowCategory)) &&
            ((NOT __InSkuSize) || ('s02_inventory_stock_sales_detail_d'[sku_size] IN __RowSkuSize))
        ),
        's02_inventory_stock_sales_detail_d'[inv_qty]
    )
```

### 4.13 Handbags Sales EOH Unit vs LP Value（期末库存数量 vs LP 变化率）

```dax
Handbags Sales EOH Unit vs LP Value =
// ========================================
// 度量值: Handbags Sales EOH Unit vs LP Value
// 中文名: 期末库存数量 vs LP（变化率）
// Display Folder: Handbags Sales by Dimension\Base Metrics
// 用途: this period / last period - 1（双期各自快照日单日时点值的变化率）
// 依赖: [Handbags Sales EOH Unit Value], [Handbags Sales LP EOH Unit Value]
// 口径: this period / last period - 1
// 边界: LP 库存为空或 0 → BLANK（Display 显示 0%）；
//       本期库存为空或 0 且 LP 有值 → -1（Display 显示 -100%）；其余 → 本期 / LP − 1
//       （与 SLS Amt% vs LP 的金额同比空值规则一致）
// ========================================
    VAR __ThisUnit = [Handbags Sales EOH Unit Value]
    VAR __LastUnit = [Handbags Sales LP EOH Unit Value]

    RETURN
        IF(
            ISBLANK(__LastUnit) || __LastUnit = 0,
            BLANK(),
            IF(
                ISBLANK(__ThisUnit) || __ThisUnit = 0,
                -1,
                DIVIDE(__ThisUnit, __LastUnit) - 1
            )
        )
```

### 4.14 Handbags Sales EOH Unit vs LP Display（期末库存数量 vs LP 显示）

```dax
Handbags Sales EOH Unit vs LP Display =
// ========================================
// 度量值: Handbags Sales EOH Unit vs LP Display
// 中文名: 期末库存数量 vs LP 显示
// Display Folder: Handbags Sales by Dimension\Formatting
// 用途: percent_0dp 格式化（百分比整数，不含正号）
// 依赖: [Handbags Sales EOH Unit vs LP Value]
// 数据格式: #,##0%（如 15% / -3%）
// 空值规则（两套写法二选一，见 RETURN；数值层 Value 保持返回 BLANK，不补 0）:
//   方案一（当前启用）: 空值直接显示 "0%"（不带小数位），计算值再格式化
//   方案二（停用）  : 空值显示 "-"
// 极小负值: 负数四舍五入后为 0 时 FORMAT 不输出负号，在文本前补负号（显示 -0%）
// ========================================
    VAR __RawValue = [Handbags Sales EOH Unit vs LP Value]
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

### 4.15 Handbags Sales ST% Value（当期售罄率）

```dax
Handbags Sales ST% Value =
// ========================================
// 度量值: Handbags Sales ST% Value
// 中文名: 当期售罄率%（金额口径）
// Display Folder: Handbags Sales by Dimension\Base Metrics
// 用途: 当前行维度值的售罄率——This Period 销售金额 /（This Period 销售金额 +
//       期末库存金额），跨 sales + inv 双表，行维度经字段参数动态切换（单选 / 多选统一）
// 依赖: Slicer_Time_Frame_Min_This[TimeFrame_Min] / Slicer_Time_Frame_Max_This[TimeFrame_Max]
//       Slicer_Time_Frame_Max_This[TimeFrame_Max]（end period 最后一天，直接单日过滤）
// 口径: 销售金额：看所选时间范围销售金额之和（this period 区间）；
//       期末库存金额：看所选时间范围 end period 最后一天（TimeFrame_Max 单日过滤）；
//       sales.sum(net_sales_amt) / (sales.sum(net_sales_amt) + inv.sum(msrp_inv_amt))
// 数据底表: s02_trade_sku_data_d（sales）；s02_inventory_stock_sales_detail_d（inv）
// 跨表说明: 销售侧行筛选自动传导；库存侧 SUMX + FILTER 行上字段谓词匹配
//       （ISINSCOPE 判定行上字段，行上字段精确匹配当前行值，非行字段放行）+
//       inv[ax_class] = "Handbags"；两侧行维度粒度一致（当前行值）
// 渠道: 销售侧全渠道——整表 REMOVEFILTERS('Slicer_Platform_Selection') /
//       ('Slicer_Store_Name')，切断全局渠道切片器经 1:N 关系的传导；同时不施加
//       Button_Store_Name 过滤。库存侧 inv 无渠道字段，天然全渠道，口径对齐
// 币种: 分子分母均为原始 CNY 聚合，比值不受币种选择影响
// ========================================

// ── This Period 时间区间（销售侧）──
VAR __PeriodMin = SELECTEDVALUE(Slicer_Time_Frame_Min_This[TimeFrame_Min])
VAR __PeriodMax = SELECTEDVALUE(Slicer_Time_Frame_Max_This[TimeFrame_Max])

// ── this period筛选 期末日期：end period 最后一天 = Max_This 表 TimeFrame_Max（直接单日过滤）──
VAR __EndPeriodDate_This = SELECTEDVALUE(Slicer_Time_Frame_Max_This[TimeFrame_Max])

// ── 行上字段判定与当前行维度值（不依赖参数表；多选时多字段同时为 TRUE）──
VAR __InSpuModel = ISINSCOPE('s02_trade_sku_data_d'[spu_model])
VAR __InAxSubClass = ISINSCOPE('s02_trade_sku_data_d'[ax_sub_class])
VAR __InSeason = ISINSCOPE('s02_trade_sku_data_d'[product_type])
VAR __InCategory = ISINSCOPE('s02_trade_sku_data_d'[ax_class])
VAR __InSkuSize = ISINSCOPE('s02_trade_sku_data_d'[sku_size])
VAR __RowSpuModel = VALUES('s02_trade_sku_data_d'[spu_model])
VAR __RowAxSubClass = VALUES('s02_trade_sku_data_d'[ax_sub_class])
VAR __RowSeason = VALUES('s02_trade_sku_data_d'[product_type])
VAR __RowCategory = VALUES('s02_trade_sku_data_d'[ax_class])
VAR __RowSkuSize = VALUES('s02_trade_sku_data_d'[sku_size])

// ── 分子：当前行维度值 This Period 净销售金额（行筛选；全渠道）──
VAR __SLSAmt =
    CALCULATE(
        SUM('s02_trade_sku_data_d'[net_sales_amt]),
        REMOVEFILTERS('Slicer_Platform_Selection'),
        REMOVEFILTERS('Slicer_Store_Name'),
        's02_trade_sku_data_d'[dt] >= __PeriodMin,
        's02_trade_sku_data_d'[dt] <= __PeriodMax
    )

// ── 库存加项：当前行维度值期末库存金额（快照日单日，行上字段谓词桥接）──
// 用途：根据图表 X 轴当前激活的维度（字段参数动态切换），从库存明细表中
//       匹配对应行并汇总 msrp_inv_amt；未激活的维度自动放行，已激活的精确匹配。
//       天然支持单选、多选、矩阵层级、父级汇总行。
VAR __InvAmt =
    SUMX(
        // ── 外层：逐行迭代并累加 msrp_inv_amt ──
        FILTER(
            // ── 第 1 层：CALCULATETABLE 预筛选，缩小事实表基数 ──
            // 先锁定品类和快照日，减少后续 FILTER 逐行判断的数据量
            CALCULATETABLE(
                's02_inventory_stock_sales_detail_d',
                's02_inventory_stock_sales_detail_d'[ax_class] = "Handbags",  // 限定品类
                's02_inventory_stock_sales_detail_d'[dt] = __EndPeriodDate_This     // 限定期末最后一天
            ),
            // ── 第 2 层：FILTER 逐行谓词桥接 ──
            // 每个维度遵循同一模式：(NOT 激活 || 列 IN 行值列表)
            //   NOT 激活 = TRUE  → 该维度未参与 X 轴，自动放行（不参与筛选）
            //   列 IN 行值列表  → 该维度已激活，事实表行必须命中当前行的值
            // 所有维度用 && 串联 → 必须全部通过才保留该行
            // ── 维度 1：spu_model（Model）──
            (
                (NOT __InSpuModel)   // 未激活 → TRUE 放行
                ||                   // 已激活 → 进入右侧匹配
                ('s02_inventory_stock_sales_detail_d'[spu_model] IN __RowSpuModel)  // 多值列表匹配（VALUES 返回表）
            )
            &&
            // ── 维度 2：ax_sub_class（Subclass）──
            (
                (NOT __InAxSubClass)
                || ('s02_inventory_stock_sales_detail_d'[ax_sub_class] IN __RowAxSubClass)
            )
            &&
            // ── 维度 3：product_type（Season）──
            (
                (NOT __InSeason)
                || ('s02_inventory_stock_sales_detail_d'[product_type] IN __RowSeason)
            )
            &&
            // ── 维度 4：ax_class（Category）──
            (
                (NOT __InCategory)
                || ('s02_inventory_stock_sales_detail_d'[ax_class] IN __RowCategory)
            )
            &&
            // ── 维度 5：sku_size（Size）──
            (
                (NOT __InSkuSize)
                || ('s02_inventory_stock_sales_detail_d'[sku_size] IN __RowSkuSize)
            )
        ),
        // ── 第 3 层：SUMX 第二个参数，指定迭代中取出的列 ──
        's02_inventory_stock_sales_detail_d'[msrp_inv_amt]
    )
RETURN
    DIVIDE(__SLSAmt, __SLSAmt + __InvAmt)   // 分母加法：任一侧 BLANK 按 0 处理（DAX 算术运算 BLANK 当 0）
```

### 4.16 Handbags Sales ST% Display（当期售罄率显示）

```dax
Handbags Sales ST% Display =
// ========================================
// 度量值: Handbags Sales ST% Display
// 中文名: 当期售罄率显示
// Display Folder: Handbags Sales by Dimension\Formatting
// 用途: percent_0dp 格式化（百分比整数，不含正号）
// 依赖: [Handbags Sales ST% Value]
// 数据格式: #,##0%（如 63%）
// 空值规则（两套写法二选一，见 RETURN；数值层 Value 保持返回 BLANK，不补 0）:
//   方案一（当前启用）: 空值直接显示 "0%"（不带小数位），计算值再格式化
//   方案二（停用）  : 空值显示 "-"
// 极小负值: 负数四舍五入后为 0 时 FORMAT 不输出负号，在文本前补负号（显示 -0%）
// ========================================
    VAR __RawValue = [Handbags Sales ST% Value]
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

### 4.17 Handbags Sales IsEmpty（行非空判定）

```dax
Handbags Sales IsEmpty =
// ========================================
// 度量值: Handbags Sales IsEmpty
// 中文名: 行非空判定
// Display Folder: Handbags Sales by Dimension\IsEmpty
// 用途: 行可见性判定——该行全部核心指标为空时返回 0，任一有值返回 1；
//       用于视觉级筛选器（IsEmpty = 1 仅显示有数据的行）
// 依赖: 全部七个指标 Value 度量值
// 说明: 字段参数行值域为所选维度字段的全量值，当前渠道 / 时间范围下无任何
//       销售与库存数据的行经此筛选器隐藏
// ========================================
    IF(
        ISBLANK([Handbags Sales SLS Amt Value]) &&
        ISBLANK([Handbags Sales SLS Amt% Value]) &&
        ISBLANK([Handbags Sales SLS Amt% vs LP Value]) &&
        ISBLANK([Handbags Sales SLS Unit Value]) &&
        ISBLANK([Handbags Sales EOH Unit Value]) &&
        ISBLANK([Handbags Sales EOH Unit vs LP Value]) &&
        ISBLANK([Handbags Sales ST% Value]),
        0,
        1
    )
```
### 4.18 字段参数
```dax
Field_Parameter_Store_Name = {
    ("spu_model", NAMEOF('s02_trade_sku_data_d'[spu_model]), 0, "Model"),
    ("ax_sub_class", NAMEOF('s02_trade_sku_data_d'[ax_sub_class]), 1, "Subclass"),
    ("product_type", NAMEOF('s02_trade_sku_data_d'[product_type]), 2, "Product Type"),
    ("ax_class", NAMEOF('s02_trade_sku_data_d'[ax_class]), 3, "Category"),
    ("sku_size", NAMEOF('s02_trade_sku_data_d'[sku_size]), 4, "Size")
}
```

### 4.19 Handbags Sales LP SLS Amt Value（LP 净销售金额，中间度量值）

```dax
Handbags Sales LP SLS Amt Value =
// ========================================
// 度量值: Handbags Sales LP SLS Amt Value
// 中文名: LP 净销售金额（LP 基线金额）
// Display Folder: Handbags Sales by Dimension\Base Metrics
// 用途: 仅供 [Handbags Sales Row IsVisible]（§4.20）引用，不直接进视觉对象、不做 Display
// 依赖: Slicer_Time_Frame_Min_Last[TimeFrame_Min] / Slicer_Time_Frame_Max_Last[TimeFrame_Max]
//       Button_Store_Name[ActualValue]
// 口径: Last Period 区间净销售金额，口径同 [Handbags Sales LP SLS Amt% Value] 的分子
//       （渠道上下文 + 商品维度上年同季两层移除），仅不做占比；保留 CNY 原始值
// ========================================

// ── Last Period 时间区间（vs LP 基线）──
VAR __PeriodMin_LP = SELECTEDVALUE(Slicer_Time_Frame_Min_Last[TimeFrame_Min])
VAR __PeriodMax_LP = SELECTEDVALUE(Slicer_Time_Frame_Max_Last[TimeFrame_Max])

// ── 渠道上下文（TTL = IN 全部店铺实际值）──
VAR __Store = SELECTEDVALUE('Button_Store_Name'[ActualValue], "TTL")
VAR __IsAllStore = (__Store = "TTL")
VAR __StoreFilter =
    FILTER(
        ALL('s02_trade_sku_data_d'[shop_name]),
        IF(__IsAllStore,
            's02_trade_sku_data_d'[shop_name] IN {"TM", "JD", "RLE_CN", "DY_Family", "DY_W", "DY_M"},
            's02_trade_sku_data_d'[shop_name] = __Store)
    )

// ── product_type 上年同季：必须在移除筛选【之前】捕获选中值 ──
VAR __SelectedPTSlicer = VALUES('Slicer_Product_Type'[product_type])
VAR __InSeason = ISINSCOPE('s02_trade_sku_data_d'[product_type])
VAR __RowSeason = VALUES('s02_trade_sku_data_d'[product_type])
VAR __PrevFilterTradeRow =
    FILTER(
        ALL('s02_trade_sku_data_d'[product_type_prev]),
        IF(
            __InSeason,
            's02_trade_sku_data_d'[product_type_prev] IN __RowSeason,
            's02_trade_sku_data_d'[product_type_prev] IN __SelectedPTSlicer
        )
    )

// ── 当前行维度值 Last Period 净销售金额（行级 prev）──
RETURN
    CALCULATE(
        SUM('s02_trade_sku_data_d'[net_sales_amt]),
        __StoreFilter,
        REMOVEFILTERS('Slicer_Product_Type'),
        REMOVEFILTERS('s02_trade_sku_data_d'[product_type]),
        __PrevFilterTradeRow,
        's02_trade_sku_data_d'[dt] >= __PeriodMin_LP,
        's02_trade_sku_data_d'[dt] <= __PeriodMax_LP
    )
```

### 4.20 Handbags Sales Row IsVisible（行可见性判定）

```dax
Handbags Sales Row IsVisible =
// ========================================
// 度量值: Handbags Sales Row IsVisible
// 中文名: 行可见性判定（行过滤度量值）
// Display Folder: Handbags Sales by Dimension\Visual Filters
// 用途: 视觉对象级别筛选器使用（Row IsVisible = 1 仅保留
//       本期 / LP 任一期有销售金额，或期末库存数量大于 0 的行）；
//       整行为空、整行为 0、有 0 有空的行均被隐藏
// 判断条件: [SLS Amt TY] <> 0 OR [EOH Unit TY] > 0
//           OR [SLS Amt LP] <> 0 OR [EOH Unit LP] > 0
//       对应度量值：SLS Amt Value（§4.1）/ EOH Unit Value（§4.10）
//                   LP SLS Amt Value（§4.19）/ LP EOH Unit Value（§4.12）
// 说明: 空值参与 <> 0 / > 0 比较时均不成立，按无数据处理，无需额外空值判断；
//       ISNUMBER 判断用于兼容视觉对象挂载「空值变横杠」计算组的情况——
//       计算项会把空值改写为文本 "-"，文本与数字比较恒为不相等且恒大于数字，
//       不加判断时空值行会被错误保留；本表格不挂计算组，判断同样成立
// ========================================

// ── 本期销售金额 / 期末库存数量 ──
VAR __SlsAmtTY = [Handbags Sales SLS Amt Value]
VAR __EohUnitTY = [Handbags Sales EOH Unit Value]

// ── LP 销售金额 / LP 期末库存数量 ──
VAR __SlsAmtLP = [Handbags Sales LP SLS Amt Value]
VAR __EohUnitLP = [Handbags Sales LP EOH Unit Value]

// ── 非数字的值按无数据处理 ──
VAR __HasSlsAmtTY = IF(ISNUMBER(__SlsAmtTY), __SlsAmtTY <> 0, FALSE)
VAR __HasEohUnitTY = IF(ISNUMBER(__EohUnitTY), __EohUnitTY > 0, FALSE)
VAR __HasSlsAmtLP = IF(ISNUMBER(__SlsAmtLP), __SlsAmtLP <> 0, FALSE)
VAR __HasEohUnitLP = IF(ISNUMBER(__EohUnitLP), __EohUnitLP > 0, FALSE)

RETURN
    IF(
        __HasSlsAmtTY
            || __HasEohUnitTY
            || __HasSlsAmtLP
            || __HasEohUnitLP,
        1,   // 任一条件成立：保留该行
        0    // 本期 / LP 均无销售金额且期末库存数量 ≤ 0：隐藏该行
    )
```

- **与 `Handbags Sales IsEmpty`（§4.17）的区别**：IsEmpty 只判断七个展示指标是否为空，值为 0 的行仍会保留；本度量值按四个基础值判断，四个值全为空或 0 的行被隐藏
- **比较符号**：销售金额用 `<> 0`（负值净销售的行也保留），期末库存数量用 `> 0`，按业务给定条件实现
- **配置方式**：视觉对象级别筛选器加入 `[Handbags Sales Row IsVisible] = 1`，替换原 `IsEmpty = 1`（两张卡片为「并且」关系，不要同时挂）；四个条件之间是「或者」关系，需合并在该度量值内判断
---

## 5. 度量值清单

| #  | 度量值                                        | 指标类型                         | 用于视觉对象        |
| -- | --------------------------------------------- | -------------------------------- | ------------------- |
| 1  | Handbags Sales SLS Amt Value / Display        | currency                         | 矩阵                |
| 2  | Handbags Sales SLS Amt% Value / Display       | percent_0dp                      | 矩阵                |
| 3  | Handbags Sales LP SLS Amt% Value              | percent_0dp（中间值，v1.4 起无引用）| 保留，不进视觉对象 |
| 4  | Handbags Sales SLS Amt% vs LP Value / Display | percent_0dp（金额同比，沿用旧度量值名称） | 矩阵                |
| 5  | Handbags Sales SLS Unit Value / Display       | integer                          | 矩阵                |
| 6  | Handbags Sales EOH Unit Value / Display       | integer                          | 矩阵                |
| 7  | Handbags Sales LP EOH Unit Value              | integer（中间值）                | 仅被 vs LP 引用     |
| 8  | Handbags Sales EOH Unit vs LP Value / Display | percent_0dp（不含正号）          | 矩阵                |
| 9  | Handbags Sales ST% Value / Display            | percent_0dp                      | 矩阵                |
| 10 | Handbags Sales IsEmpty                        | 行可见性标志（0/1）              | 保留，不与本表行过滤度量同时使用 |
| 11 | Handbags Sales LP SLS Amt Value（§4.19）       | currency（中间值，CNY 原值）    | 被 vs LP 与 Row IsVisible 引用 |
| 12 | Handbags Sales Row IsVisible（§4.20）          | 1 / 0（行过滤）                  | 视觉对象级别筛选（= 1） |

- 全部度量值存放于 `_Measures` 隐藏表；Display Folder：`Handbags Sales by Dimension\Base Metrics`（Value 层）、`Handbags Sales by Dimension\Formatting`（Display 层）、`Handbags Sales by Dimension\IsEmpty`（可见性）、`Handbags Sales by Dimension\Visual Filters`（行过滤度量）
- LP 中间度量值共 3 个（LP SLS Amt% / LP SLS Amt / LP EOH Unit），不直接进视觉对象；其中 LP SLS Amt% 自 v1.4 起不再被引用，保留不删

---

## 6. 视觉对象配置

### 6.1 矩阵

| 配置项             | 内容                                                                                                                                                                                       |
| ------------------ | ------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------ |
| 视觉对象类型       | 矩阵                                                                                                                                                                                       |
| 行                 | Field_Parameter_Store_Name[Field_Parameter_Store_Name]（字段参数列——引擎自动展开为当前所选维度字段的实际值；单选 = 单字段行，多选 = 多字段并列行） |
| 值列（按口径顺序） | SLS Amt Display → SLS Amt% Display → SLS Amt% vs LP Display → SLS Unit Display → EOH Unit Display → EOH Unit vs LP Display → ST% Display                                             |
| 列标题             | 按口径指标名；第三列度量值为 `SLS Amt% vs LP Display`（名称沿用旧名），页面列标题如需显示 "Amt vs LP" 需在页面上手动重命名，度量值名称不变 |
| 视觉级筛选器       | Handbags Sales Row IsVisible = 1（§4.20）：隐藏本期 / LP 销售金额为 0 或空、且期末库存数量不大于 0 的行；不挂「空值变横杠」计算组（空值 0 由各 Display 度量值输出） |
| 排序               | 以 `Handbags Sales SLS Amt Value` 作为排序键（列宽拖到 0 隐藏），展示列用 `SLS Amt Display`；排序键保持数值类型，排序按数值进行 |
| 总计               | 单选为单字段行，多选为多字段并列行；若开启总计行，ISINSCOPE 全 FALSE——SLS Amt / SLS Unit 为全量合计，SLS Amt% = 100%（分子分母同范围），EOH Unit 为 Handbags 全量库存（五谓词全放行），ST% 为全量分子分母重算                                                                                   |

### 6.2 切片器

| 切片器                      | 类型           | 配置                                                                                                                                                                                                                                          |
| --------------------------- | -------------- | --------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| Field_Parameter_Store_Name  | 字段参数切片器 | 单选 / 多选均支持（样式：切片器 / 按钮）；字段 = Field_Parameter_Store_Name[Field_Parameter_Store_Name]（或 Label 列显示 Model / Subclass / Season / Category / Size），引擎自动展开为所选字段的实际值；指标经 ISINSCOPE / VALUES 作用于 trade 表列天然路由，不依赖参数表读取，无单选限制 |
| Button_Store_Name           | 按钮切片器     | **单选**；字段 = Button_Store_Name[ActualValue]（或 Label 显示 + ActualValue 取值），默认 TTL                                                                                                                                           |
| Slicer_Time_Frame           | 主时间筛选器   | 驱动 Min_This / Max_This / Min_Last / Max_Last 断开维度表，经 SELECTEDVALUE 读入度量值                                                                                                                                                        |
| Slicer_AX_Class（前置筛选） | 视觉对象筛选器 | Slicer_AX_Class[ax_class] = "Handbags"，配置于本矩阵（或页面级），经模型关系限定 trade 侧                                                                                                                                                     |
| Slicer_Product_Type         | 多选切片器     | 字段 = Slicer_Product_Type[product_type]，经 1:N 关系传导到 trade / inv 的 product_type；This 侧正常生效，vs LP 基线在度量值内两层移除后改按 product_type_prev 取上年同季（见 §3.5）                                                              |
| Slicer_Currency_Selection   | 断开维度       | SLS Amt 的汇率与符号来源；占比 / 数量 / 比率类不受影响                                                                                                                                                                                        |

---

## 7. 验证方法

测试文件：`test_Handbags_Sales_ms.sql`（MySQL 8.0+，CTE / 窗口函数 / NULL 安全等于 <=>，字面量直嵌），一个文件四段独立执行，分别对齐矩阵的四种行维度状态：

| 段   | 行维度状态                    | 对齐 PBI 配置                                            |
| ---- | ----------------------------- | -------------------------------------------------------- |
| 1/4  | 总计行（无分组）              | 矩阵开启总计行（ISINSCOPE 全 FALSE，SLS Amt% = 100%）    |
| 2/4  | spu_model 分组                | 字段参数切片器单选 Model                                 |
| 3/4  | spu_model + ax_sub_class 分组 | 字段参数切片器多选 Model + Subclass                      |
| 4/4  | 五维组合明细（SKU 级）        | 字段参数切片器全选五个字段                               |

核心还原逻辑：

| 指标                      | 测试 SQL 还原                                                                                                                                                                                            |
| ------------------------- | -------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| SLS Amt / SLS Unit        | trade 侧按当前维度字段 GROUP BY 聚合（net_sales_amt = ROUND(product_qty × sales_price, 6) 行级还原，product_qty 直接聚合）；WHERE 含 dt 区间 + shop_name（渠道值或 TTL 六值 IN）+ ax_class = 'Handbags' + product_type IN 切片器选中值 |
| SLS Amt%                  | 分子同上；分母 = 当前期 CTE 的窗口 SUM() OVER ()（Handbags + 渠道 + 切片器选中值下的全量合计，对应 ALLSELECTED 四个非 product_type 动态维度列整体移除行分组，与分组粒度 / 字段参数选择无关）                                                        |
| SLS Amt% vs LP            | This / LP 分属不同 CTE：LP 基线 WHERE 用 product_type_prev IN 同一组选中值（仅作条件、不进分组）；五维明细段按 product_type_prev AS product_type 分组，以「行 = prev」关联（行 FA26 取去年 FA25）；输出金额同比变化率 t.sls_amt_this / l.sls_amt_lp − 1（LP 为 0 或空输出 NULL，this 为 0 或空且 LP 有值输出 -1；PBI Display 为 #,##0%）；`trade_total_lp`（LP 占比分母）自 v1.4 起不参与 vs LP 计算，仅保留作对数参考 |
| EOH Unit / EOH Unit vs LP | inv 侧按同名字段 GROUP BY；This 侧 WHERE 含 dt = 快照日 + ax_class = 'Handbags' + product_type IN 选中值；LP 侧 WHERE 用 product_type_prev IN 同一组选中值（五维明细段按 prev AS product_type 分组后关联）；**两侧均不附加渠道条件**（inv 表无渠道字段）                               |
| ST%                       | 销售侧与库存侧均全渠道（销售侧独立 st_agg，不带渠道条件；库存侧 inv 无渠道字段），按当前维度字段各自聚合后相除；两侧商品维度按 product_type IN 切片器选中值，分母加法任一侧 NULL 按 0 处理（对齐 DAX 算术 BLANK 当 0） |

- 行值域 = trade WHERE ax_class = 'Handbags' 的分组列 DISTINCT（全期，不受时间 / 渠道限制——dt 与渠道均在度量值 CALCULATE 内显式施加，不参与行值域生成）；inv 侧纯库存组合（trade 无记录）不在行值域，页面无对应行，SQL 经值域 LEFT JOIN 天然排除；若模型加载层含其他过滤需同步附加。SQL 行值域未按切片器收窄，选中外的季度 / 组合在页面被切片器与 IsEmpty 隐藏，对数时忽略
- 商品维度映射：This 侧 CTE 加 `product_type IN ('FA26', 'FA25', 'BSR', 'PF26')`（对齐切片器选中值）；LP 侧 CTE 改用 `product_type_prev IN` 同一组值，两组条件分别位于不同 CTE、不可合并。五维明细段的 LP CTE 以 `product_type_prev AS product_type` 分组，其余维度同名分组，按五维关联到行；LP 占比分母另用无分组的 `trade_total_lp`（prev 选中值全量）
- 维度列含 NULL 归为一组（对应 PBI 行显示 (Blank)）；值域与聚合 JOIN 使用 NULL 安全等于 <=> 保证 NULL 组合正确关联
- 参数区（测试文件头注释）：渠道 TTL（六值 IN，单渠道替换方法注明；ST% 的 st_agg 例外不替换）、This Period / Last Period 区间、双期快照日、product_type 切片器选中值（This 侧 IN / LP 侧 prev IN，两组分别全文替换），修改时对四段全文替换
- NULL 语义对齐：分子 NULL → 占比 / ST% 输出 NULL（对应 DAX BLANK，Display 显示 0%）；vs LP 在 LP 侧为 0 或 NULL 时输出 NULL（Display 显示 0%），this 侧为 0 或 NULL 且 LP 有值时输出 -1（Display 显示 -100%）；SQL 的 NULL 对应页面的 0 文本
- IsEmpty 行可见性：SQL 输出值域全部行，七个指标全为 NULL 的行在页面被视觉级筛选器隐藏，对数时忽略

---

## 8. 注意事项

1. **字段参数切片器单选 / 多选均支持**：指标路由不依赖参数表——行上字段由 ISINSCOPE(trade 五列) 判定，行值由 VALUES(trade[字段]) 读取；多选时多个字段同时处于行上，分子（行筛选交集）、占比分母（ALLSELECTED 五列整体移除）、inv 桥接（行上字段同时谓词匹配）天然支持任意组合
2. **行区域使用字段参数列**：Field_Parameter_Store_Name[Field_Parameter_Store_Name]（引擎自动展开为所选字段的实际值并产生行筛选）；本方案指标不读参数表任何列（ISINSCOPE / VALUES 均作用于 trade 表列），参数表仅承担行维度切换
3. **SLS Amt% 分母整体移除行分组**：ALLSELECTED(trade 五个动态维度列) 一次到位（单选 / 多选统一）——移除行区域分组筛选、恢复外部查询筛选状态，Handbags 前置筛选与外部切片器保留；Category 模式下分母 = Handbags total，行值唯一 → 占比 100%，为口径正确语义。不使用 REMOVEFILTERS(五列)——其移除列上全部筛选器（含外部显式筛选），Handbags 前置筛选被直接配置于 trade[ax_class] 列（而非经 Slicer_AX_Class 关系传导）的场景下会误删，ALLSELECTED 无此风险
4. **inv 侧 Handbags 限定不可省略**：Size 模式下尺码值跨品类通用，`inv[ax_class] = "Handbags"` 缺失会把其他品类同尺码库存计入；其余模式为口径保险（维度值跨品类重叠时以 ax_class 为准）。inv 桥接谓词只匹配行上字段、非行字段放行（不传 trade 值域）——纯库存无销售记录的 SPU / 子类 / 季节 / 尺码组合不漏算；若改为五列全 TREATAS 传递 VALUES 值域，会把该部分库存排除、EOH 低估
5. **渠道上下文**：Button_Store_Name 单选经 `FILTER(ALL(trade[shop_name]), 条件)` 施加（非 TTL = 列值等于实际值；TTL = 显式 IN 六个实际值，排除空白与非枚举店铺值）；IF 分支均为 FILTER 迭代表，表语义完整传递——TREATAS 经 IF 分支会被降级为标量，禁用。渠道值清单以 Button_Store_Name 表为准，新增店铺时同步扩展 TTL 集合。此外全局切片器 Slicer_Platform_Selection / Slicer_Store_Name 与 `s02_trade_sku_data_d` 一对多关联，筛选经模型关系自动传导——trade 侧其余指标随其收窄。**ST% 例外**：销售侧分子整表 `REMOVEFILTERS('Slicer_Platform_Selection')`、`REMOVEFILTERS('Slicer_Store_Name')` 切断全局渠道传导，且不施加 Button_Store_Name 过滤 = 全渠道，与库存侧（inv 无渠道字段）对齐；ST% 结果不再随任何渠道选择变化。REMOVEFILTERS 必须作用于渠道维度表整表（含 sort_order 按列排序字段，列级写法剥离不净），不可写 `REMOVEFILTERS(事实表)`（会清掉行维度 / 品类经关系传播的筛选）
6. **Handbags 前置筛选的双侧实现**：trade 侧依赖页面视觉对象筛选器（Slicer_AX_Class = "Handbags"）经模型关系传导（Slicer_AX_Class 与 s02_trade_sku_data_d 一对多关系）；inv 侧由度量值内 `inv[ax_class] = "Handbags"` 显式保证，不依赖页面配置。若页面筛选缺失，trade 侧指标范围会扩大至全品类（占比分母的 ALLSELECTED 恢复外部筛选状态，无法弥补页面筛选缺失），双侧范围不一致风险需知悉
7. **期末时点口径**：期末日期 = end period 最后一天（This = `SELECTEDVALUE(Slicer_Time_Frame_Max_This[TimeFrame_Max])`、LP = `SELECTEDVALUE(Slicer_Time_Frame_Max_Last[TimeFrame_Max])`，直接单日过滤——两张日期表均为断开维度，读值不随行上下文 / 切片器漂移）；快照表按日存储只取单日，对整段区间求和会重复计数库存；该日快照缺数时指标为空，不回退取范围内最近一天（与口径「end period 最后一天」一致）
8. **net_sales_amt 列来源**：模型内为 Power Query 行级计算列（ROUND(product_qty × sales_price, 6)），数据库无此列——测试 SQL 验证时按行级乘积还原，不可直接引用数据库 net_sales_amt（若底表存在同名字段以取数 SQL 为准核对）
9. **vs LP 空值规则**：SLS Amt% vs LP（金额同比，沿用旧度量值名称）在 LP 金额为空或 0 时返回 BLANK（Display 显示 0%），本期金额为空或 0 且 LP 有值时返回 -1（Display 显示 -100%）；EOH Unit vs LP 与之规则一致（LP 库存为空或 0 返回 BLANK，本期库存为空或 0 且 LP 有值返回 -1）。原占比差值（bp）口径自 v1.4 起取消，`Handbags Sales LP SLS Amt% Value` 不再被引用。
10. **IsEmpty 筛选器**：视觉级筛选器配置「等于 1」；该度量覆盖七个 Value 指标，后续新增指标需同步扩展判定清单。行过滤改用 `Handbags Sales Row IsVisible`（§4.20）后，不要再同时挂 IsEmpty。
11. **行维度扩展**：Field_Parameter_Store_Name 新增字段（如 color_name）时，需同步扩展三处——SLS Amt% 分母的 ALLSELECTED 列清单、inv 桥接的 ISINSCOPE 判定 + VALUES 行值变量、FILTER 谓词条件（各库存侧度量值同构展开），行可见性 IsEmpty 不受影响
12. **口径与语法**：口径文档中定义的所有指标必须遵守其数据类型与数据格式，与解决方案存在争议时一切以口径文档为准；DAX 文本常量使用双引号，单引号仅用于表名，列名使用方括号，例如：`[ax_class] = "Handbags"`
13. **inv 桥接性能**：SUMX + FILTER 迭代快照日单日 Handbags 行集合（SKU 粒度实际行，非维度值域笛卡尔积），矩阵每个行上下文各执行一次；行数随品类库存规模增长，出现卡顿时优先排查快照日条件是否生效（失效会迭代全表行）与 Handbags 硬条件是否命中
14. **vs LP 基线两层移除**：行来自字段参数、字段值直接取自事实表列，Season 行会形成落在 `trade[product_type]` 列上的行筛选，与 Slicer_Product_Type 经关系的传导相互独立——只移除切片器不足以移除行筛选，LP 聚合会因 `product_type = 当前季` 与 `product_type_prev = 当前季` 同时生效而为空。两处 LP 基线（`Handbags Sales LP SLS Amt% Value` / `Handbags Sales LP EOH Unit Value`）统一：外捕获 `VALUES('Slicer_Product_Type'[product_type])`、`ISINSCOPE(trade[product_type])`、`VALUES(trade[product_type])`；Season 行按行值取 prev、其余模式 / 小计 / 总计按切片器选中值；`REMOVEFILTERS('Slicer_Product_Type')` + `REMOVEFILTERS(trade[product_type])` 两层移除后追加 `product_type_prev IN 选中值`。占比分母必须用切片器外部选中值（不能用行值，否则 Season 行占比恒 100%），并用 `ALLSELECTED(四个非 product_type 动态维度列)` + `REMOVEFILTERS(trade[product_type])`，避免 ALLSELECTED(product_type) 与切片器移除的语义冲突。只移除 product_type 单列，**禁止**整表 REMOVEFILTERS 事实表。This / ST% 侧不受影响；切片器未选边界同待确认事项 §3
15. **行过滤与排序**：视觉对象级别筛选 `[Handbags Sales Row IsVisible] = 1`（§4.20），判断条件为 `[SLS Amt TY] <> 0 OR [EOH Unit TY] > 0 OR [SLS Amt LP] <> 0 OR [EOH Unit LP] > 0`（LP 销售金额引用新增的中间度量值 `Handbags Sales LP SLS Amt Value`，§4.19）：
    - **隐藏范围**：整行为空、整行为 0、有 0 有空的行都被隐藏；保留行内的空值由各 Display 度量值按格式显示对应的 0（金额 币种符号 & 0、数量 0、百分比 0%），0 显示 0。
    - **空值与极小负值只在 Display 层处理**：页面各列挂载的都是 Display 度量值，Value 度量值保持返回 BLANK；空值直接输出对应的 0 文本（百分比整数为 "0%"，不带小数位），非空值再格式化；负数四舍五入后为 0 时在文本前补负号。空值显示 "-" 的写法以注释保留在各 Display 度量值的 RETURN 中。
    - **排序**：展示列使用 Display 度量值（文本），以 `Handbags Sales SLS Amt Value` 作为排序键（列宽拖到 0 隐藏）。排序键保持数值类型，排序按数值进行，不需要使用计算组。
    - **计算组兼容**：比较前用 `ISNUMBER` 判断，视觉对象挂载「空值变横杠」计算组时结果同样正确。
