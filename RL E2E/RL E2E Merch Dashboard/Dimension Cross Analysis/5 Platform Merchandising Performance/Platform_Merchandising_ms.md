# Platform Merchandising Performance 矩阵解决方案

> **版本**: v1.8
> **功能说明**: Platform Merchandising Performance 矩阵：列 = ChannelGroup > Label > ColName 三层（68 列），行 = framework > category 层级；9 种 ColType（SLS Amt% / Amt vs LP / EOH Units / EOH Amt / EOH Amt% / ST% / TAR ACH% / MTD TAR Progress / YTD TAR Progress）由 ColType 路由；渠道上下文 TTL 走 ALLSELECTED，品牌经 Slicer_Label_Default_Value 断开维度在度量值内显式过滤；LP 基线的商品维度按 product_type 上年同季映射；ST% 为全渠道口径；vs LP 列（ColType = Amt vs LP，SLS Amt 金额同比，百分比整数 percent_0dp）；空值由 Cell Display 按数据格式显示对应的 0（金额为 币种符号 & 0、数量为 0、百分比为 0%），极小负值补负号；矩阵视觉对象级别筛选 [Platform Merchandising Row IsVisible] = 1 隐藏 TTL 本期 / 上期均无销售且期末无库存的行
> **模块**: RL E2E Merch Dashboard - Dimension Cross Analysis Tab - Platform Merchandising Performance（子模块八）
> **关联口径**: 口径文档/口径Markdown格式/Dimension Cross Analysis.md - 子模块八：Platform Merchandising Performance（§34-§39）+ 口径文档/口径Markdown格式/actual除target逻辑详情.md（TAR 类指标五粒度规则）
> **数据底表（销售类）**: a02_e2e_product_performance_sales_summary_d
> **数据底表（库存类）**: a02_e2e_product_performance_inv_summary_d
> **数据底表（目标类）**: a05_e2e_product_fcst_data_d
> **关联维度**: Dim_ColMetric_Platform_Merchandising_Performance（列，三层 ChannelGroup > Label > ColName，68 列）、Slicer_Time_Frame（时间粒度）、Slicer_Time_Frame_Min_This / Max_This / Min_Last / Max_Last（日期，断开维度）、Slicer_Framework / Slicer_Category（行维度）、Slicer_Platform_Selection / Slicer_Store_Name（渠道外部切片器，一对多自动传导）、Slicer_Product_Type（product_type 商品维度，一对多关联；LP 基线经 product_type_prev 上年同季映射）、Slicer_Label_Default_Value（品牌，本模块专属，**与三张事实表断开维度**，度量值内 VALUES + IN 显式过滤 [brand]）、Slicer_Currency_Selection（币种）

---

## 1. 需求理解

### 1.1 模块定位

Platform Merchandising Performance 是按 Framework + Category 展开的渠道 × 指标销售明细矩阵：

- **列**：三层结构 ChannelGroup（Platform / Store）> Label（页面显示标签）> ColName（指标列），共 68 列
  - Platform 组 29 列：TTL（9 列）+ Tmall / JD / RLE / DY（各 5 列）
  - Store 组 39 列：TTL（9 列）+ Tmall / JD / RLE / DY_Family / DY_W / DY_MN（各 5 列）
  - TTL 列组合（9 列）: SLS Amt% / Amt vs LP / EOH Units / EOH Amt / EOH Amt% / ST% / TAR ACH% / MTD TAR Progress / YTD TAR Progress
  - 非 TTL 列组合（5 列）: SLS Amt% / Amt vs LP / TAR ACH% / MTD TAR Progress / YTD TAR Progress
  - EOH Units / EOH Amt / EOH Amt% / ST% 仅 TTL 列展示——均为全渠道口径（库存表无渠道字段；ST% 分子整表 REMOVEFILTERS 两张渠道维度表）；
    TAR 三指标（TAR ACH% / MTD TAR Progress / YTD TAR Progress）按渠道口径在全部 Label 列展示
- **行**：层级结构 `Slicer_Framework[framework]`（父层）> `Slicer_Category[category]`（子层），均取自 Slicer_ 维度表，与三张事实表一对多关联，行筛选经模型关系自动传导
- **行自动隐藏**：矩阵在检测到该行所有度量值均为 BLANK() 时自动隐藏该行（包括层级行）；Display 度量值对空值按数据格式显示对应的 0（不再返回 BLANK），行的显示由矩阵视觉对象级别筛选 [Platform Merchandising Row IsVisible] = 1 控制

### 1.2 路由维度

| 路由维度 | 来源                                                                           | 类型       | 说明                                                                                                           |
| -------- | ------------------------------------------------------------------------------ | ---------- | -------------------------------------------------------------------------------------------------------------- |
| 渠道     | Dim_ColMetric_Platform_Merchandising_Performance 的 ChannelGroup + Label_Value | 断开列维度 | Platform 组过滤事实表 [platform]，Store 组过滤 [shop_name]；Label_Value = "TTL" 时走 ALLSELECTED 全渠道合计    |
| 指标     | Dim_ColMetric_Platform_Merchandising_Performance 的 ColType                    | 断开列维度 | 9 种：SLS Amt% / Amt vs LP / EOH Units / EOH Amt / EOH Amt% / ST% / TAR ACH% / MTD TAR Progress / YTD TAR Progress |
| 行维度   | Slicer_Framework[framework] + Slicer_Category[category]                        | 维度表字段 | 层级行维度（framework 父层 + category 子层）；与三张事实表一对多关联，筛选自动传导，DAX 无需显式处理           |

**Label → 事实表实际值映射**（已核对 Slicer_Platform_Selection / Slicer_Store_Name）：

| ChannelGroup | Label                                       | Label_Value                                | 说明                                                                   |
| ------------ | ------------------------------------------- | ------------------------------------------ | ---------------------------------------------------------------------- |
| Platform     | TTL                                         | TTL（特殊标记）                            | ALLSELECTED 移除视觉对象内部 platform / shop_name 筛选，保留外部切片器 |
| Platform     | Tmall / JD / RLE / DY                       | TM / JD / RLE / DY                         | 过滤 [platform]                                                        |
| Store        | TTL                                         | TTL（特殊标记）                            | 同上，全店铺合计                                                       |
| Store        | Tmall / JD / RLE / DY_Family / DY_W / DY_MN | TM / JD / RLE_CN / DY_Family / DY_W / DY_M | 过滤 [shop_name]                                                       |

**TTL 特殊处理**：度量值中对 [platform] / [shop_name] 应用 ALLSELECTED——移除视觉对象内部的渠道筛选，保留外部切片器（Slicer_Platform_Selection / Slicer_Store_Name 等）的筛选，即 TTL = 外部筛选上下文下的全渠道合计。
**ST% 例外**：ST% 仅存在于 TTL 列，分子整表 REMOVEFILTERS Slicer_Platform_Selection / Slicer_Store_Name = 全渠道，不随外部渠道切片器变化（与无渠道维度的分母库存对齐，见 §3.6）；其余 TTL 列仍保留外部切片器。

**渠道上下文对三张事实表对称生效**：sales 侧（[platform] / [shop_name]）与 fcst 侧（a05[platform] / a05[shop_name]）各构造一组同构的渠道上下文过滤器；a05 事实表无 TTL 预聚合值，TTL 列 target 由 ALLSELECTED 汇总取得，不存在重复计数。inv 表无 platform / shop_name 字段，渠道上下文不作用于库存侧。

### 1.3 时间口径

| 口径                      | 时间范围                                                                                                                                     | 适用                                                         |
| ------------------------- | -------------------------------------------------------------------------------------------------------------------------------------------- | ------------------------------------------------------------ |
| This Period（区间类）     | data_date ∈ [Slicer_Time_Frame_Min_This[TimeFrame_Min], Slicer_Time_Frame_Max_This[TimeFrame_Max]]                                          | SLS Amt% 分子分母、TAR 三指标 actual、TAR ACH% 分母          |
| Last Period（vs LP 基线） | data_date ∈ [Slicer_Time_Frame_Min_Last[TimeFrame_Min], Slicer_Time_Frame_Max_Last[TimeFrame_Max]]（商品维度为 product_type_prev 上年同季） | vs LP 金额同比的同期金额（Last Period SLS Amt）                               |
| End Period（期末时点类）  | end period 最后一天 = Slicer_Time_Frame_Max_This[TimeFrame_Max]（直接单日过滤）                                                              | EOH Units / EOH Amt / EOH Amt% / ST% 分母库存                |
| target MTD 区间           | [Slicer_Time_Frame_Max_This[Fiscal_Month_First_Day], Slicer_Time_Frame_Max_This[Fiscal_Month_Last_Day]]（TimeFrame_Max 所在财月）            | MTD TAR Progress 分母（Day / Week 不跨月）                   |
| target YTD 区间           | [Slicer_Time_Frame_Max_This[Fiscal_Year_First_Day], Slicer_Time_Frame_Max_This[Fiscal_Year_Last_Day]]（TimeFrame_Max 所在财年）              | YTD TAR Progress 分母（Day / Week / Month / Quarter 不跨年） |

说明：

- vs LP 是 this period 和 last period 对比，受 last period 时间筛选器影响
- 期末时点为 end period 最后一天（Max_This 表 TimeFrame_Max，直接单日过滤），与口径描述一致；快照表按日存储只取单日，整段区间求和会重复计数库存；该日快照缺数时指标为空，不回退取范围内最近一天
- **时间粒度**读 `SELECTEDVALUE(Slicer_Time_Frame[TimeFrame_ID])`（Day / Week / Month / Quarter / Year）
- **跨财月判定**：不区分粒度，直接比较 `Slicer_Time_Frame_Min_This[TimeFrame_Min_Month_Value]` 与 `Slicer_Time_Frame_Max_This[TimeFrame_Max_Month_Value]`（财月 value，文本类型，如 "2027-08"），不相等 → 跨财月
- **跨财年判定**：不区分粒度，直接比较 `Slicer_Time_Frame_Min_This[TimeFrame_Min_Year_Value]` 与 `Slicer_Time_Frame_Max_This[TimeFrame_Max_Year_Value]`（财年 value，文本类型，如 "2027"），不相等 → 跨财年

### 1.4 TAR 类指标口径（actual ÷ target）

- **actual**：`a02_e2e_product_performance_sales_summary_d[net_sales_amt]`，**恒为 This Period 区间**（渠道上下文 + 行维度），三指标分子一致
- **target**：`a05_e2e_product_fcst_data_d[fcst_sales_amt]`，时间区间随指标与粒度分支（渠道上下文与行维度与 actual 同构）
- actual / target 同为底表 RMB 原值相除，TAR 比率不受币种选择影响

**粒度 × 指标计算矩阵**：

| 时间粒度 | TAR ACH%（达成率）                        | MTD TAR Progress                                    | YTD TAR Progress                                         |
| -------- | ----------------------------------------- | --------------------------------------------------- | -------------------------------------------------------- |
| Day      | This actual / This target（date to date） | 不跨财月：This actual / 财月 target；跨财月：不计算 | 不跨财年：This actual / 财年 target；跨财年：不计算      |
| Week     | This / This                               | 同 Day                                              | 同 Day                                                   |
| Month    | This / This                               | This / This（分子分母始终和 This Period 区间一致）  | 不跨财年：This / 财年 target；跨财年：不计算             |
| Quarter  | This / This                               | 不计算                                              | 不跨财年：This / 财年 target；跨财年：不计算             |
| Year     | This / This                               | 不计算                                              | 计算，This / This（分子分母始终和 This Period 区间一致） |

- **TAR ACH%（达成率）**：全粒度 date to date——分子分母始终和 This Period 区间一致
- **MTD TAR Progress**：actual 恒为 This Period 区间；Day / Week 不跨月时分母取 TimeFrame_Max 所在财月汇总 target（财月区间可超出 This Period，即"本月进度"语义）；Month 粒度下财月选择与 This Period 等价，口径直接定义为 This / This（跨月多选时同样如此）；Quarter / Year 不计算
- **YTD TAR Progress**：actual 恒为 This Period 区间；Day / Week / Month / Quarter 不跨年时分母取 TimeFrame_Max 所在财年汇总 target（财年区间可超出 This Period，即"年度进度"语义）；Year 粒度下财年选择与 This Period 等价（跨年多选时财年区间不唯一），口径直接定义为 This / This 且始终计算
- **不计算** = 度量值返回 BLANK → Cell Display 按空值规则显示 0%（与真实 0% 的区别见注意事项 13）

**Day 粒度交叉点对照示例**：

| 所选区间                                | TAR ACH%                                   | MTD TAR Progress                                                    | YTD TAR Progress                                                  |
| --------------------------------------- | ------------------------------------------ | ------------------------------------------------------------------- | ----------------------------------------------------------------- |
| 2026-03-29 ~ 2026-04-03（不跨月不跨年） | actual[03-29~04-03] / target[03-29~04-03] | actual[03-29~04-03] / target[2026-03-29~2026-04-25]（FY2701 财月） | actual[03-29~04-03] / target[2026-03-29~2027-04-03]（FY27 财年） |
| 2026-03-29 ~ 2026-05-03（跨月不跨年）   | actual[03-29~05-03] / target[03-29~05-03] | 不计算（BLANK）                                                     | actual[03-29~05-03] / target[FY27 财年]                           |
| 跨财年区间                              | actual / target 同区间                     | 视是否跨财月                                                        | 不计算（BLANK）                                                   |

### 1.5 指标口径（§34-§39 → 9 种 ColType）

| ColType          | 口径出处        | 计算逻辑                                                                                                                                                        | 格式        |
| ---------------- | --------------- | --------------------------------------------------------------------------------------------------------------------------------------------------------------- | ----------- |
| SLS Amt%         | §34-§37       | 单元格 SLS Amt / 该列渠道全部行合计（占比；随行维度切换承载 framework / category 占比）                                                                         | percent_0dp |
| Amt vs LP            | §34-§37 附属  | SLS Amt This / SLS Amt Last − 1（金额同比，原始比率；同期为 0 或空 → BLANK，本期为 0 或空且同期有值 → −1）                                                                                | percent_0dp  |
| EOH Units        | §38 拆分       | 期末库存数量 = end period 最后一天（TimeFrame_Max 单日过滤）`sum(inv_qty)`，仅 TTL 列                                                                         | integer     |
| EOH Amt          | §38 拆分       | 期末库存金额 = end period 最后一天（TimeFrame_Max 单日过滤）`sum(msrp_inv_amt)`（业务定义 EOH Units × msrp，与原 EOH 口径相同；ST% 分母沿用此值），仅 TTL 列 | currency    |
| EOH Amt%         | §38 拆分       | 期末库存金额占比 = 当前行 framework / category EOH Amt ÷ 全部行合计（计算同 SLS Amt% 模式），仅 TTL 列                                                         | percent_0dp |
| ST%              | §39            | This Period 销售金额 /（This Period 销售金额 + 期末库存金额），仅 TTL 列                                                                                        | percent_0dp |
| TAR ACH%         | 子模块八 TAR 类 | 见 §1.4 粒度矩阵                                                                                                                                               | percent_0dp |
| MTD TAR Progress | 子模块八 TAR 类 | 见 §1.4 粒度矩阵                                                                                                                                               | percent_0dp |
| YTD TAR Progress | 子模块八 TAR 类 | 见 §1.4 粒度矩阵                                                                                                                                               | percent_0dp |

**§34-§36（Foundation / Acceleration / Complementary 销售金额占比）与 §37（Category SLS Amt%）的承载方式**：四者均为「该行 framework / category 销售金额 ÷ 该列渠道全部行合计」的占比，公式结构相同——行维度为 framework 时 SLS Amt% 列分别给出三个 framework 的占比（§34-§36），行维度展开到 category 时给出各 category 的占比（§37）。一套 SLS Amt% 逻辑覆盖全部四个口径，列指标表不单独建 Foundation / Acceleration / Complementary 列。

---

## 2. 现状分析

- 数据底表 `a02_e2e_product_performance_sales_summary_d`（日粒度）：net_sales_amt 及商品维度字段（brand、super_season、product_type、category、md_type、division、framework、ax_class 等）+ platform / shop_name 渠道字段；platform 已在数据源层过滤 IN ('JD','TM','RLE','DY')，无 TTL 值
- 数据底表 `a02_e2e_product_performance_inv_summary_d`（日快照）：msrp_inv_amt（期末库存金额）、inv_qty（期末库存数量），商品维度字段与 sales 表同名同构；**无 platform / shop_name 字段**，渠道筛选不影响库存侧
- 数据底表 `a05_e2e_product_fcst_data_d`（目标类）：data_date（date 类型）、platform、shop_name、brand、framework、category、fcst_sales_amt；**无 TTL 预聚合值**（TTL 列 target 由 ALLSELECTED 汇总实现）
- **模型关系**：Slicer_Platform_Selection、Slicer_Store_Name、Slicer_Framework、Slicer_Category 四个维度表与三张事实表均为一对多关联，切片器与行维度筛选自动传导；**日期筛选器（Slicer_Time_Frame 系列）与品牌筛选器（Slicer_Label_Default_Value，本模块专属）均与三张事实表断开维度**——时间区间在度量值内以 data_date 比较显式过滤，品牌在度量值内以 VALUES + IN 对三张事实表 [brand] 显式过滤（原 Slicer_Label 保留供其他模块使用，本模块不再引用）
- 矩阵行取自 Slicer_ 维度表字段（framework / category），sales / inv / a05 三侧行筛选均经关系自动传导，**无需 TREATAS 桥接**
- 列维度表 `Dim_ColMetric_Platform_Merchandising_Performance` 已存在（本目录，68 行），含 ChannelGroup / Label / Label_Value / ColName / ColType / Metric_Format / Metric_IsCurrencyAmount / 颜色字段
- Slicer_Time_Frame_Max_This 含 Fiscal_Month_First_Day / Fiscal_Month_Last_Day / Fiscal_Year_First_Day / Fiscal_Year_Last_Day（按 TimeFrame_Max 落入的财月 / 财年自关联财年日历生成）及 TimeFrame_Max_Month_Value / TimeFrame_Max_Year_Value；Slicer_Time_Frame_Min_This 含 TimeFrame_Min_Month_Value / TimeFrame_Min_Year_Value——TAR 分母区间起点与跨期判定字段直接读取
- 字段名已逐一核对数据字典与维度复用 SQL

---

## 3. 方案设计

### 3.1 度量值分层

```
Act Base Value / LY Base Value
    ←  渠道上下文路由（ChannelGroup + Label_Value，TTL 走 ALLSELECTED；sales 侧与 fcst 侧同构；ST% 分子例外 → 全渠道）
       + 品牌断开维度显式过滤（VALUES(Slicer_Label_Default_Value[label]) + 'fact'[brand] IN，sales / inv / a05 三侧）
       + ColType 指标路由 + 时间粒度分支（TAR 类）+ 行维度自然传导，保留 RMB 原始值
       + LY 侧商品维度 = product_type_prev 上年同季（REMOVEFILTERS(Slicer_Product_Type)
         + product_type_prev IN 切片器选中值，LP 分子分母共用同一 prev 过滤器）
    ↓
Base Value（总路由）
    ←  vs LP = SLS Amt This / SLS Amt Last − 1（金额同比；This 金额在 vs LP 分支内直接计算，Last 金额取 LY Base Value）
       其余 8 种 ColType 直接取 Act Base Value
    ↓
Cell Value
    ←  金额类（Metric_IsCurrencyAmount = TRUE，仅 EOH Amt）汇率换算（÷ Currency_ExchangeRate）
    ↓
Cell Display
    ←  按 Metric_Format 格式化（percent_0dp / currency / integer_bp + 扩展格式）；空值按数据格式显示对应的 0（原 "-" 写法以注释保留）
    ←  极小负值补负号；行的显示由矩阵视觉对象级别筛选 Row IsVisible = 1 控制
    ↓
Row IsVisible（行可见性判定）
    ←  TTL 口径下判断：SLS Amt TY / LY <> 0，EOH Unit TY > 0，任一成立返回 1，否则 0
    ←  用于矩阵视觉对象级别筛选（= 1），隐藏本期 / 上期均无销售且期末无库存的行
    ↓
Cell Font Color / Cell Background Color
    ←  按 Metric_ColorRule 调度颜色 / ColName 层与上层背景区分
```

### 3.2 渠道上下文构造（度量值内统一模式）

| 列位置            | platform 上下文                                           | shop_name 上下文                                |
| ----------------- | --------------------------------------------------------- | ----------------------------------------------- |
| TTL（两组）       | ALLSELECTED([platform])：移除视觉内部筛选，保留外部切片器 | ALLSELECTED([shop_name])：同左                  |
| Platform 组非 TTL | [platform] = Label_Value（与外部切片器取交集）            | ALLSELECTED([shop_name])（外部切片器自然生效）  |
| Store 组非 TTL    | ALLSELECTED([platform])（外部切片器自然生效）             | [shop_name] = Label_Value（与外部切片器取交集） |

实现为表变量：sales 侧 `__PlatformCtx` / `__ShopNameCtx`（基于 sales 表两列），fcst 侧 `__FcstPlatformCtx` / `__FcstShopNameCtx`（基于 a05 表两列，构造逻辑完全同构）——均为 UNION + FILTER 构造（保证表类型稳定），作为 CALCULATE 过滤器分别传入 sales 侧与 fcst 侧聚合（**ST% 分子除外**，见 §3.6；品牌过滤 `[brand] IN __Labels` 与 ST% 分子共存，不受影响）。

### 3.3 指标口径（ColType 路由）

| ColType          | 数据底表    | 时间口径             | 公式                                                                                            | 格式        |
| ---------------- | ----------- | -------------------- | ----------------------------------------------------------------------------------------------- | ----------- |
| SLS Amt%         | sales       | This Period 区间     | 单元格 SLS Amt / 该列渠道全部行合计（分母 ALLSELECTED framework + category 两行维度表【整表】） | percent_0dp |
| Amt vs LP            | sales       | This / Last 区间     | SLS Amt This / SLS Amt Last − 1（金额同比原始比率）                                                   | percent_0dp  |
| EOH Units        | inv         | 期末快照单日         | sum(inv_qty)                                                                                    | integer     |
| EOH Amt          | inv         | 期末快照单日         | sum(msrp_inv_amt)（业务定义 EOH Units × msrp）                                                 | currency    |
| EOH Amt%         | inv         | 期末快照单日         | 当前行 EOH Amt ÷ ALLSELECTED 行维度下全部行合计（分母 ALLSELECTED 整表，计算同 SLS Amt% 模式） | percent_0dp |
| ST%              | sales + inv | This 区间 / 期末快照 | This SLS Amt（全渠道）/（This SLS Amt + 期末库存金额）                                          | percent_0dp |
| TAR ACH%         | sales + a05 | This / This 区间     | This actual / This target                                                                       | percent_0dp |
| MTD TAR Progress | sales + a05 | 见 §1.4 粒度矩阵    | This actual / 分母区间 target（随粒度分支）                                                     | percent_0dp |
| YTD TAR Progress | sales + a05 | 见 §1.4 粒度矩阵    | This actual / 分母区间 target（随粒度分支）                                                     | percent_0dp |

### 3.4 占比与 bp 差值口径

| 指标             | 分子                                                             | 分母                                                                                                                  |
| ---------------- | ---------------------------------------------------------------- | --------------------------------------------------------------------------------------------------------------------- |
| SLS Amt%         | 当前单元格 SLS Amt（列渠道上下文 + 当前行 framework / category） | 同渠道上下文 + ALLSELECTED(Slicer_Framework) + ALLSELECTED(Slicer_Category)（两行维度表【整表】，该列渠道全部行合计） |
| vs LP（金额同比） | SLS Amt This（同渠道上下文，This Period 区间）                    | SLS Amt Last（同渠道上下文，Last Period 区间，上年同季 product_type_prev）                                                |

- ALLSELECTED 两个行维度表【整表】：移除视觉对象内部的行维度筛选、保留外部切片器；framework 上行时 category 无内部筛选（整表 ALLSELECTED 为无操作），展开到 category 时同理——一套分母逻辑同时覆盖 §34-§36（framework 行）与 §37（category 行）
- **SLS Amt% 与 EOH Amt% 分母的 ALLSELECTED 写法已统一为整表**：两者均按 `ALLSELECTED(Slicer_Framework)` / `ALLSELECTED(Slicer_Category)` 整表移除——Slicer_ 维度表含 sort_order 排序列并经按列排序绑定，列级写法（含原「列级 + 显式排序列」组合）在排序列 1:1 反推（auto-existence）下排序列筛选独自存活，分母退化为当前行、占比恒 100%；整表移除一并清除值列与排序列筛选，分母恢复外部筛选下的全量
- vs LP 为 SLS Amt 金额同比：本期金额 / 同期金额 − 1（原始比率，如 0.125），Cell Display 按 percent_0dp 格式化为百分比整数（13% / -3%），不含正号；本期金额在 Base Value 的 vs LP 分支内直接计算（与 Act Base Value 的 SLS Amt 同口径），同期金额取自 LY Base Value，两期同为 RMB 原始值相除，不受币种影响；列维度表中该列的 ColType 与 ColName 均为 Amt vs LP（ColType 即矩阵二级列标题，度量值按 ColType = "Amt vs LP" 路由），Metric_Format 为 percent_0dp

### 3.5 ALLSELECTED 写法规范

本模块 ALLSELECTED 分两类：

- **维度表**（Slicer_Framework / Slicer_Category）：一律【整表】写法。维度表含 sort_order 排序列并经按列排序绑定，行维度值列在视觉对象查询中被隐式并入 GroupBy 并合并为表粒度组合筛选（auto-existence），列级 ALLSELECTED 无法剥离排序列筛选，排序列与值列 1:1 反推等价于原值筛选 → 分母退化为当前行、占比恒 100%。
- **事实表列**（sales[platform] / sales[shop_name] / a05[platform] / a05[shop_name]）：保持列级 `ALLSELECTED(fact[col])`。事实表这些列没有按列排序、无排序列隐藏筛选；且不能写 `ALLSELECTED(fact)` 整表——整表会连行维度（framework / category）与品牌筛选一并移除，破坏渠道路由与占比分母范围。

### 3.6 ST% 全渠道口径

| 指标 | 分子                                              | 分母                                                 |
| ---- | ------------------------------------------------- | ---------------------------------------------------- |
| ST%  | This Period 净销售金额（sales，**全渠道**） | This Period 销售金额 + 期末库存金额（inv，期末单日） |

- **实现**：新增 `__STSLSAmt_This`（不传 `__PlatformCtx` / `__ShopNameCtx`，改为 `REMOVEFILTERS('Slicer_Platform_Selection')` + `REMOVEFILTERS('Slicer_Store_Name')` 整表），`__STPct = DIVIDE(__STSLSAmt_This, __STSLSAmt_This + __EOHAmt)`；品牌过滤 `[brand] IN __Labels` 保留。
- **为什么只移除维度表就够**：渠道切片器的筛选落在维度表上，sales 的渠道过滤是它经 1:N 关系传播的结果；移除维度表整表后没有渠道筛选可传播，等价于全渠道。
- **为什么不加 `REMOVEFILTERS(sales)`**：会把行维度（framework / category）与品牌经关系传播的筛选一并清掉，分子变成全量而分母仍为当前行 → 比率错误。
- **成立前提**：渠道筛选只来自这两张维度表、维度表到 sales 的关系为单向。若有筛选器直接使用事实表 `platform` / `shop_name` 字段，需补事实表**列级** REMOVEFILTERS（仍不可整表）。
- **预期表现**：切换 Platform / Store 切片器，SLS Amt% / Amt vs LP / TAR 类随之变化，ST% 不变；Platform TTL 与 Store TTL 两列 ST% 同值。

---

## 4. 度量值实现

### 4.1 Platform Merchandising Act Base Value（This Period 基础值）

```dax
Platform Merchandising Act Base Value =
// ========================================
// 度量值: Platform Merchandising Act Base Value
// Display Folder: Platform Merchandising Performance\Base Metrics
// 用途: This Period 基础值，按渠道上下文（ChannelGroup + Label_Value）+ ColType 路由，
//       覆盖 8 种基础指标列（SLS Amt% / EOH Units / EOH Amt / EOH Amt% / ST% /
//       TAR ACH% / MTD TAR Progress / YTD TAR Progress），保留 RMB 原始值（比率类为原始小数）
//       vs LP 为跨期派生指标（金额同比），在 Base Value 总路由中处理：本期金额由
//       Base Value 自行计算（与本度量值的 SLS Amt 同口径），本度量值不涉及 vs LP
// 依赖: 'Dim_ColMetric_Platform_Merchandising_Performance'[ChannelGroup, Label_Value, ColType]
//       Slicer_Label_Default_Value[label]（品牌，断开维度，VALUES + IN 显式过滤三张事实表 [brand]）
//       Slicer_Time_Frame[TimeFrame_ID]（时间粒度，TAR 分母区间分支）
//       Slicer_Time_Frame_Min_This[TimeFrame_Min] / Slicer_Time_Frame_Max_This[TimeFrame_Max]
//       Slicer_Time_Frame_Max_This[Fiscal_Month_First_Day / Fiscal_Month_Last_Day /
//         Fiscal_Year_First_Day / Fiscal_Year_Last_Day]（TAR 分母区间）
//       Slicer_Time_Frame_Min_This[TimeFrame_Min_Month_Value / TimeFrame_Min_Year_Value] 与
//       Slicer_Time_Frame_Max_This[TimeFrame_Max_Month_Value / TimeFrame_Max_Year_Value]
//         （跨财月 / 跨财年判定，文本比较）
// 数据底表: a02_e2e_product_performance_sales_summary_d（actual）
//           a02_e2e_product_performance_inv_summary_d（EOH Units / EOH Amt / EOH Amt% / ST% 分母库存）
//           a05_e2e_product_fcst_data_d（target；无 TTL 预聚合值，TTL 由 ALLSELECTED 汇总）
// 汇率换算: 不在此度量值处理，EOH Amt 保持原始 RMB，由 Cell Value 层统一换算；
//           TAR 类比率为 actual / target 同币种相除，不受币种选择影响
// ========================================

// ── 渠道路由 ──
VAR __ChannelGroup = SELECTEDVALUE('Dim_ColMetric_Platform_Merchandising_Performance'[ChannelGroup], "Platform")
VAR __LabelValue = SELECTEDVALUE('Dim_ColMetric_Platform_Merchandising_Performance'[Label_Value], "TTL")
VAR __IsTTL = (__LabelValue = "TTL")

// ── 指标路由 ──
VAR __ColType = SELECTEDVALUE('Dim_ColMetric_Platform_Merchandising_Performance'[ColType])

// ── 品牌筛选（Slicer_Label_Default_Value 断开维度，VALUES + IN 显式传导三张事实表）──
//   选中（单选 / 多选）→ VALUES 返回选中集合，'fact'[brand] IN 精确过滤；
//   全不选 → VALUES 返回整表全部 Label → IN 等价无筛选（全部品牌）；
//   默认值 "M Polo" 由报表保存时切片器初始选中状态实现，DAX 层不兜底
VAR __Labels = VALUES(Slicer_Label_Default_Value[label])

// ── This Period 时间区间（区间类指标 / TAR 分子 actual / TAR ACH% 分母）──
VAR __PeriodMin = SELECTEDVALUE(Slicer_Time_Frame_Min_This[TimeFrame_Min])
VAR __PeriodMax = SELECTEDVALUE(Slicer_Time_Frame_Max_This[TimeFrame_Max])

// ── this period筛选 期末日期：end period 最后一天 = Max_This 表 TimeFrame_Max（直接单日过滤）──
VAR __EndPeriodDate_This = SELECTEDVALUE(Slicer_Time_Frame_Max_This[TimeFrame_Max])

// ── TAR 分母区间（均以 TimeFrame_Max 所在财月 / 财年框定）──
VAR __MonthFirstDay = SELECTEDVALUE(Slicer_Time_Frame_Max_This[Fiscal_Month_First_Day])
VAR __MonthLastDay = SELECTEDVALUE(Slicer_Time_Frame_Max_This[Fiscal_Month_Last_Day])
VAR __YearFirstDay = SELECTEDVALUE(Slicer_Time_Frame_Max_This[Fiscal_Year_First_Day])
VAR __YearLastDay = SELECTEDVALUE(Slicer_Time_Frame_Max_This[Fiscal_Year_Last_Day])

// ── 时间粒度与跨期判定 ──
// 粒度读 Slicer_Time_Frame[TimeFrame_ID]；跨财月 / 跨财年判定不区分粒度，
// 直接比较 Min_This 与 Max_This 的财月 / 财年 value（文本类型，如 "2027-08" / "2027"）
VAR __TimeFrameID = SELECTEDVALUE(Slicer_Time_Frame[TimeFrame_ID])
VAR __IsCrossMonth =
    SELECTEDVALUE(Slicer_Time_Frame_Min_This[TimeFrame_Min_Month_Value])
        <> SELECTEDVALUE(Slicer_Time_Frame_Max_This[TimeFrame_Max_Month_Value])
VAR __IsCrossYear =
    SELECTEDVALUE(Slicer_Time_Frame_Min_This[TimeFrame_Min_Year_Value])
        <> SELECTEDVALUE(Slicer_Time_Frame_Max_This[TimeFrame_Max_Year_Value])

// ── 渠道上下文过滤器（sales 侧 platform；UNION+FILTER 保证表类型稳定）──
//   TTL 列      → ALLSELECTED([platform])：移除视觉对象内部 platform 筛选，保留外部切片器
//   Platform 列 → [platform] = Label_Value（基于 ALLSELECTED 集，与外部切片器取交集）
//   Store 列    → 不限定 platform（ALLSELECTED 集，外部切片器自然生效）
VAR __PlatformCtx =
    UNION(
        FILTER(
            ALLSELECTED('a02_e2e_product_performance_sales_summary_d'[platform]),
            __IsTTL
        ),
        FILTER(
            ALLSELECTED('a02_e2e_product_performance_sales_summary_d'[platform]),
            (NOT __IsTTL) && __ChannelGroup = "Store"
        ),
        FILTER(
            ALLSELECTED('a02_e2e_product_performance_sales_summary_d'[platform]),
            (NOT __IsTTL) && __ChannelGroup = "Platform"
                && 'a02_e2e_product_performance_sales_summary_d'[platform] = __LabelValue
        )
    )

// ── 渠道上下文过滤器（sales 侧 shop_name）──
//   TTL 列   → ALLSELECTED([shop_name])：移除视觉对象内部 shop_name 筛选，保留外部切片器
//   Store 列 → [shop_name] = Label_Value（基于 ALLSELECTED 集，与外部切片器取交集）
//   Platform 列 → 不限定 shop_name（ALLSELECTED 集，外部切片器自然生效）
VAR __ShopNameCtx =
    UNION(
        FILTER(
            ALLSELECTED('a02_e2e_product_performance_sales_summary_d'[shop_name]),
            __IsTTL
        ),
        FILTER(
            ALLSELECTED('a02_e2e_product_performance_sales_summary_d'[shop_name]),
            (NOT __IsTTL) && __ChannelGroup = "Platform"
        ),
        FILTER(
            ALLSELECTED('a02_e2e_product_performance_sales_summary_d'[shop_name]),
            (NOT __IsTTL) && __ChannelGroup = "Store"
                && 'a02_e2e_product_performance_sales_summary_d'[shop_name] = __LabelValue
        )
    )

// ── 渠道上下文过滤器（fcst 侧，与 sales 侧同构；a05 无 TTL 值，TTL 由 ALLSELECTED 汇总）──
VAR __FcstPlatformCtx =
    UNION(
        FILTER(
            ALLSELECTED('a05_e2e_product_fcst_data_d'[platform]),
            __IsTTL
        ),
        FILTER(
            ALLSELECTED('a05_e2e_product_fcst_data_d'[platform]),
            (NOT __IsTTL) && __ChannelGroup = "Store"
        ),
        FILTER(
            ALLSELECTED('a05_e2e_product_fcst_data_d'[platform]),
            (NOT __IsTTL) && __ChannelGroup = "Platform"
                && 'a05_e2e_product_fcst_data_d'[platform] = __LabelValue
        )
    )

// ── 渠道上下文过滤器（fcst 侧 shop_name）──
VAR __FcstShopNameCtx =
    UNION(
        FILTER(
            ALLSELECTED('a05_e2e_product_fcst_data_d'[shop_name]),
            __IsTTL
        ),
        FILTER(
            ALLSELECTED('a05_e2e_product_fcst_data_d'[shop_name]),
            (NOT __IsTTL) && __ChannelGroup = "Platform"
        ),
        FILTER(
            ALLSELECTED('a05_e2e_product_fcst_data_d'[shop_name]),
            (NOT __IsTTL) && __ChannelGroup = "Store"
                && 'a05_e2e_product_fcst_data_d'[shop_name] = __LabelValue
        )
    )

// ═══ SLS Amt（This Period；SLS Amt% 分子 + TAR 三指标共同的 actual）═══
VAR __SLSAmt_This =
    CALCULATE(
        SUM('a02_e2e_product_performance_sales_summary_d'[net_sales_amt]),
        __PlatformCtx,
        __ShopNameCtx,
        'a02_e2e_product_performance_sales_summary_d'[brand] IN __Labels,
        'a02_e2e_product_performance_sales_summary_d'[data_date] >= __PeriodMin,
        'a02_e2e_product_performance_sales_summary_d'[data_date] <= __PeriodMax
    )

// ═══ SLS Amt%（§34-§37 占比；分母 = 该列渠道全部行合计）═══
// 分母 ALLSELECTED 两个行维度表【整表】（Slicer_Framework / Slicer_Category）：
// 整表移除一并清掉值列与 sort_order 排序列经按列排序传递的隐藏筛选（列级写法在排序列
// 1:1 反推下分母退化为当前行、占比恒 100%）；framework 上行时 category 整表 ALLSELECTED
// 为无操作，展开到 category 时同理——一套逻辑覆盖 §34-§36 与 §37
VAR __SLSAmt_Total_Channel =
    CALCULATE(
        SUM('a02_e2e_product_performance_sales_summary_d'[net_sales_amt]),
        __PlatformCtx,
        __ShopNameCtx,
        'a02_e2e_product_performance_sales_summary_d'[brand] IN __Labels,
        ALLSELECTED(Slicer_Framework),
        ALLSELECTED(Slicer_Category),
        'a02_e2e_product_performance_sales_summary_d'[data_date] >= __PeriodMin,
        'a02_e2e_product_performance_sales_summary_d'[data_date] <= __PeriodMax
    )
VAR __SLSAmtPct = DIVIDE(__SLSAmt_This, __SLSAmt_Total_Channel)

// ═══ EOH Units / EOH Amt（期末库存数量 / 金额，仅 TTL 列；inv 表期末快照日单日时点，§38 拆分）═══
// 行维度经 Slicer_Framework / Slicer_Category 与 inv 一对多关系自动传导；
// inv 无渠道字段，渠道上下文不作用于库存侧
VAR __EOHUnits =
    CALCULATE(
        SUM('a02_e2e_product_performance_inv_summary_d'[inv_qty]),
        'a02_e2e_product_performance_inv_summary_d'[brand] IN __Labels,
        'a02_e2e_product_performance_inv_summary_d'[data_date] = __EndPeriodDate_This
    )
VAR __EOHAmt =
    CALCULATE(
        SUM('a02_e2e_product_performance_inv_summary_d'[msrp_inv_amt]),
        'a02_e2e_product_performance_inv_summary_d'[brand] IN __Labels,
        'a02_e2e_product_performance_inv_summary_d'[data_date] = __EndPeriodDate_This
    )

// ═══ EOH Amt%（期末库存金额占比，仅 TTL 列；计算同 SLS Amt% 模式，§38 拆分）═══
// 分母 ALLSELECTED **整表**（Slicer_Framework / Slicer_Category）——整表移除一并清除
// sort_order 排序列经按列排序传递的隐藏筛选；列级写法在排序列 1:1 反推（auto-existence）
// 下分母会退化为当前行，占比恒 100%
VAR __EOHAmt_Total =
    CALCULATE(
        SUM('a02_e2e_product_performance_inv_summary_d'[msrp_inv_amt]),
        'a02_e2e_product_performance_inv_summary_d'[brand] IN __Labels,
        ALLSELECTED(Slicer_Framework),
        ALLSELECTED(Slicer_Category),
        'a02_e2e_product_performance_inv_summary_d'[data_date] = __EndPeriodDate_This
    )
VAR __EOHAmtPct = DIVIDE(__EOHAmt, __EOHAmt_Total)

// ═══ ST%（售罄率%金额，仅 TTL 列，§39；全渠道口径）═══
// 分子: This Period SLS Amt（全渠道）——不传 __PlatformCtx / __ShopNameCtx（TTL 分支 =
//   ALLSELECTED([platform])，仍保留外部渠道切片器），改为 REMOVEFILTERS 渠道两张维度表
//   【整表】：inv 表无 platform / shop_name，分母天然全渠道，分子同步全渠道才与分母对齐。
//   切片器筛选落在维度表上经 1:N 关系传播到 sales，移除维度表整表即无渠道筛选可传播。
//   整表而非列级（维度表有按列排序字段，排序列隐藏筛选会独自存活）。
//   不要写 REMOVEFILTERS(sales)：会把行维度 / 品牌筛选经关系传播过来的筛选一并清掉。
//   品牌过滤 [brand] IN __Labels 保留；Platform TTL 与 Store TTL 两列同值
// 分母: This Period SLS Amt + 期末快照日单日库存金额；任一侧 BLANK 按 0 参与加法
//（DAX 算术运算 BLANK 当 0），两侧均空时 DIVIDE 返回 BLANK
VAR __STSLSAmt_This =
    CALCULATE(
        SUM('a02_e2e_product_performance_sales_summary_d'[net_sales_amt]),
        REMOVEFILTERS('Slicer_Platform_Selection'),
        REMOVEFILTERS('Slicer_Store_Name'),
        'a02_e2e_product_performance_sales_summary_d'[brand] IN __Labels,
        'a02_e2e_product_performance_sales_summary_d'[data_date] >= __PeriodMin,
        'a02_e2e_product_performance_sales_summary_d'[data_date] <= __PeriodMax
    )
VAR __STPct = DIVIDE(__STSLSAmt_This, __STSLSAmt_This + __EOHAmt)

// ═══ TAR target（a05 三区间汇总，渠道上下文与 sales 侧同构，行维度关系自动传导）═══
// a05 与日期筛选器断开维度，三区间均为度量值内显式 data_date 过滤
VAR __FcstAmt_This =
    CALCULATE(
        SUM('a05_e2e_product_fcst_data_d'[fcst_sales_amt]),
        __FcstPlatformCtx,
        __FcstShopNameCtx,
        'a05_e2e_product_fcst_data_d'[brand] IN __Labels,
        'a05_e2e_product_fcst_data_d'[data_date] >= __PeriodMin,
        'a05_e2e_product_fcst_data_d'[data_date] <= __PeriodMax
    )
VAR __FcstAmt_MTD =
    CALCULATE(
        SUM('a05_e2e_product_fcst_data_d'[fcst_sales_amt]),
        __FcstPlatformCtx,
        __FcstShopNameCtx,
        'a05_e2e_product_fcst_data_d'[brand] IN __Labels,
        'a05_e2e_product_fcst_data_d'[data_date] >= __MonthFirstDay,
        'a05_e2e_product_fcst_data_d'[data_date] <= __MonthLastDay
    )
VAR __FcstAmt_YTD =
    CALCULATE(
        SUM('a05_e2e_product_fcst_data_d'[fcst_sales_amt]),
        __FcstPlatformCtx,
        __FcstShopNameCtx,
        'a05_e2e_product_fcst_data_d'[brand] IN __Labels,
        'a05_e2e_product_fcst_data_d'[data_date] >= __YearFirstDay,
        'a05_e2e_product_fcst_data_d'[data_date] <= __YearLastDay
    )

// ═══ TAR ACH%（达成率；全粒度 date to date，分子分母均 This Period 区间）═══
VAR __TARAchPct = DIVIDE(__SLSAmt_This, __FcstAmt_This)

// ═══ MTD TAR Progress（月度进度；actual 恒为 This Period，分母区间随粒度分支）═══
VAR __MTDProgress =
    SWITCH(
        TRUE(),
        // Day / Week：不跨财月 → This actual / 所在财月汇总 target；跨财月 → 不计算
        __TimeFrameID IN {"Day", "Week"},
            IF(__IsCrossMonth, BLANK(), DIVIDE(__SLSAmt_This, __FcstAmt_MTD)),
        // Month：分子分母始终和 This Period 区间一致
        __TimeFrameID = "Month",
            DIVIDE(__SLSAmt_This, __FcstAmt_This),
        // Quarter / Year 及其他：不计算
        BLANK()
    )

// ═══ YTD TAR Progress（年度进度；actual 恒为 This Period，分母区间随粒度分支）═══
VAR __YTDProgress =
    SWITCH(
        TRUE(),
        // Day / Week / Month / Quarter：不跨财年 → This actual / 所在财年汇总 target；跨财年 → 不计算
        __TimeFrameID IN {"Day", "Week", "Month", "Quarter"},
            IF(__IsCrossYear, BLANK(), DIVIDE(__SLSAmt_This, __FcstAmt_YTD)),
        // Year：始终计算，分子分母始终和 This Period 区间一致
        __TimeFrameID = "Year",
            DIVIDE(__SLSAmt_This, __FcstAmt_This),
        // 其他：不计算
        BLANK()
    )

RETURN
    SWITCH(
        __ColType,
        "SLS Amt%",         __SLSAmtPct,      // SLS Amt% Act（§34-§37，随行维度切换承载占比）
        "EOH Units",        __EOHUnits,       // EOH Units Act（仅 TTL 列，sum(inv_qty)）
        "EOH Amt",          __EOHAmt,        // EOH Amt Act（仅 TTL 列，sum(msrp_inv_amt)）
        "EOH Amt%",         __EOHAmtPct,     // EOH Amt% Act（仅 TTL 列，占比分母 ALLSELECTED 整表）
        "ST%",              __STPct,          // ST% Act（仅 TTL 列；全渠道）
        "TAR ACH%",         __TARAchPct,      // TAR ACH% Act（全部 Label 列，渠道上下文随列位置）；不计算时返回 BLANK，由 Cell Display 显示 0%
        "MTD TAR Progress", __MTDProgress,   // MTD TAR Progress Act（不计算时返回 BLANK，由 Cell Display 显示 0%）
        "YTD TAR Progress", __YTDProgress,   // YTD TAR Progress Act（不计算时返回 BLANK，由 Cell Display 显示 0%）
        BLANK()
    )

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

### 4.2 Platform Merchandising LY Base Value（Last Period 基线）

```dax
Platform Merchandising LY Base Value =
// ========================================
// 度量值: Platform Merchandising LY Base Value
// Display Folder: Platform Merchandising Performance\Base Metrics
// 用途: vs LP 派生指标（金额同比）的 Last Period 基线 = LP SLS Amt（同列渠道上下文 +
//       当前行 + 上年同季 product_type_prev，Last Period 区间），渠道上下文与 Act Base Value 完全一致
//       （同列同渠道对比）
// 说明: 仅在 Base Value 总路由的 vs LP 分支中被调用（ColType = "Amt vs LP" 时有效）；
//       Last Period 直接读 Slicer_Time_Frame_Min_Last / Max_Last 筛选器；
//       品牌筛选与 Act Base Value 一致（Slicer_Label_Default_Value 断开维度，
//       VALUES + 'sales'[brand] IN __Labels 显式过滤）；
//       LP 基线商品维度 = product_type 上年同季（Slicer_Product_Type 选中值 →
//       事实表 product_type_prev），行维度为 framework / category，
//       product_type 不上行，分子分母共用同一 prev 过滤器
// 汇率换算: 不在此度量值处理，保持原始 RMB；占比为比率不受币种影响
// ========================================

// ── 渠道路由 ──
VAR __ChannelGroup = SELECTEDVALUE('Dim_ColMetric_Platform_Merchandising_Performance'[ChannelGroup], "Platform")
VAR __LabelValue = SELECTEDVALUE('Dim_ColMetric_Platform_Merchandising_Performance'[Label_Value], "TTL")
VAR __IsTTL = (__LabelValue = "TTL")

// ── 指标路由（仅 vs LP 列有效）──
VAR __ColType = SELECTEDVALUE('Dim_ColMetric_Platform_Merchandising_Performance'[ColType])

// ── 品牌筛选（Slicer_Label_Default_Value 断开维度，语义同 Act Base Value）──
VAR __Labels = VALUES(Slicer_Label_Default_Value[label])

// ── product_type 上年同季（必须在移除筛选【之前】捕获 VALUES）──
VAR __SelectedProductType = VALUES('Slicer_Product_Type'[product_type])
VAR __PrevFilter_Sales =
    FILTER(
        ALL('a02_e2e_product_performance_sales_summary_d'[product_type_prev]),
        'a02_e2e_product_performance_sales_summary_d'[product_type_prev] IN __SelectedProductType
    )

// ── Last Period 时间区间 ──
VAR __PeriodMin_LY = SELECTEDVALUE(Slicer_Time_Frame_Min_Last[TimeFrame_Min])
VAR __PeriodMax_LY = SELECTEDVALUE(Slicer_Time_Frame_Max_Last[TimeFrame_Max])

// ── 渠道上下文过滤器（platform 侧，构造逻辑同 Act Base Value）──
VAR __PlatformCtx =
    UNION(
        FILTER(
            ALLSELECTED('a02_e2e_product_performance_sales_summary_d'[platform]),
            __IsTTL
        ),
        FILTER(
            ALLSELECTED('a02_e2e_product_performance_sales_summary_d'[platform]),
            (NOT __IsTTL) && __ChannelGroup = "Store"
        ),
        FILTER(
            ALLSELECTED('a02_e2e_product_performance_sales_summary_d'[platform]),
            (NOT __IsTTL) && __ChannelGroup = "Platform"
                && 'a02_e2e_product_performance_sales_summary_d'[platform] = __LabelValue
        )
    )

// ── 渠道上下文过滤器（shop_name 侧）──
VAR __ShopNameCtx =
    UNION(
        FILTER(
            ALLSELECTED('a02_e2e_product_performance_sales_summary_d'[shop_name]),
            __IsTTL
        ),
        FILTER(
            ALLSELECTED('a02_e2e_product_performance_sales_summary_d'[shop_name]),
            (NOT __IsTTL) && __ChannelGroup = "Platform"
        ),
        FILTER(
            ALLSELECTED('a02_e2e_product_performance_sales_summary_d'[shop_name]),
            (NOT __IsTTL) && __ChannelGroup = "Store"
                && 'a02_e2e_product_performance_sales_summary_d'[shop_name] = __LabelValue
        )
    )

// ═══ LP SLS Amt（vs LP 金额同比的基线金额；渠道上下文 + 上年同季 product_type_prev + Last Period 区间）═══
// 原占比口径下的 LP 占比分母（ALLSELECTED 行维度）已不再需要：金额同比为两期金额直接相除
VAR __SLSAmt_Last =
    CALCULATE(
        SUM('a02_e2e_product_performance_sales_summary_d'[net_sales_amt]),
        __PlatformCtx,
        __ShopNameCtx,
        'a02_e2e_product_performance_sales_summary_d'[brand] IN __Labels,
        REMOVEFILTERS('Slicer_Product_Type'),
        __PrevFilter_Sales,
        'a02_e2e_product_performance_sales_summary_d'[data_date] >= __PeriodMin_LY,
        'a02_e2e_product_performance_sales_summary_d'[data_date] <= __PeriodMax_LY
    )

RETURN
    IF(
        __ColType = "Amt vs LP",
        __SLSAmt_Last
    )
```

### 4.3 Platform Merchandising Base Value（总路由）

```dax
Platform Merchandising Base Value = 
// ========================================
// 度量值: Platform Merchandising Base Value
// Display Folder: Platform Merchandising Performance\Base Metrics
// 用途: 总路由，按 ColType 分发
//       - vs LP → SLS Amt 金额同比 = This Period SLS Amt / Last Period SLS Amt − 1
//                 （原始比率，Display 层按 percent_0dp 格式化为百分比整数）
//       - 其余 8 种 ColType → 直接取 Act Base Value
//
// vs LP 本期金额的取数方式:
//   本期金额在 vs LP 分支内直接计算（渠道上下文 + 品牌过滤 + This Period 区间，
//   与 Act Base Value 的 SLS Amt 同口径）。不采用重路由 Act Base Value 的方式：
//   用列维度表中不存在的 ColType（如 "SLS Amt"）重路由时，列维度表筛选结果为空集，
//   Act Base Value 里 SELECTEDVALUE 取不到任何值，结果为空
//
// 空值规则: 同期金额为 0 或空 → vs LP 返回 BLANK；本期金额为 0 或空且同期有值 → -1（Display 显示 -100.0%）
//          BLANK 由 Cell Display 按数据格式显示 0%
// 汇率: 两期金额同为 RMB 原始值相除，同比不受币种选择影响
// ========================================
    VAR __ColType = SELECTEDVALUE('Dim_ColMetric_Platform_Merchandising_Performance'[ColType])
    VAR __IsVsLP = (__ColType = "Amt vs LP")

    // ── vs LP 本期金额：当前列渠道上下文下的 This Period SLS Amt ──
    // 直接在本度量值内计算，渠道上下文、品牌过滤、时间区间与 Act Base Value 完全一致。
    // 不能用 ColType = "SLS Amt" 重路由 Act Base Value：列维度表没有这个 ColType 的行，
    // 重路由后列维度表为空集，Act Base Value 里 SELECTEDVALUE 取不到值，结果为空
    VAR __ChannelGroup = SELECTEDVALUE('Dim_ColMetric_Platform_Merchandising_Performance'[ChannelGroup])
    VAR __LabelValue = SELECTEDVALUE('Dim_ColMetric_Platform_Merchandising_Performance'[Label_Value])
    VAR __IsTTL = (__LabelValue = "TTL")
    VAR __Labels = VALUES(Slicer_Label_Default_Value[label])
    VAR __PeriodMin = SELECTEDVALUE(Slicer_Time_Frame_Min_This[TimeFrame_Min])
    VAR __PeriodMax = SELECTEDVALUE(Slicer_Time_Frame_Max_This[TimeFrame_Max])

    VAR __PlatformCtx =
        UNION(
            FILTER(
                ALLSELECTED('a02_e2e_product_performance_sales_summary_d'[platform]),
                __IsTTL
            ),
            FILTER(
                ALLSELECTED('a02_e2e_product_performance_sales_summary_d'[platform]),
                (NOT __IsTTL) && __ChannelGroup = "Store"
            ),
            FILTER(
                ALLSELECTED('a02_e2e_product_performance_sales_summary_d'[platform]),
                (NOT __IsTTL) && __ChannelGroup = "Platform"
                    && 'a02_e2e_product_performance_sales_summary_d'[platform] = __LabelValue
            )
        )
    VAR __ShopNameCtx =
        UNION(
            FILTER(
                ALLSELECTED('a02_e2e_product_performance_sales_summary_d'[shop_name]),
                __IsTTL
            ),
            FILTER(
                ALLSELECTED('a02_e2e_product_performance_sales_summary_d'[shop_name]),
                (NOT __IsTTL) && __ChannelGroup = "Platform"
            ),
            FILTER(
                ALLSELECTED('a02_e2e_product_performance_sales_summary_d'[shop_name]),
                (NOT __IsTTL) && __ChannelGroup = "Store"
                    && 'a02_e2e_product_performance_sales_summary_d'[shop_name] = __LabelValue
            )
        )
    VAR __SLSAmt_This =
        CALCULATE(
            SUM('a02_e2e_product_performance_sales_summary_d'[net_sales_amt]),
            __PlatformCtx,
            __ShopNameCtx,
            'a02_e2e_product_performance_sales_summary_d'[brand] IN __Labels,
            'a02_e2e_product_performance_sales_summary_d'[data_date] >= __PeriodMin,
            'a02_e2e_product_performance_sales_summary_d'[data_date] <= __PeriodMax
        )

    // ── vs LP 同期金额：当前列渠道上下文下的 Last Period SLS Amt ──
    VAR __SLSAmt_Last =
        IF(
            __IsVsLP,
            [Platform Merchandising LY Base Value]
        )

    // ── vs LP = 本期金额 / 同期金额 − 1（金额同比，原始比率）──
    VAR __vsLPResult =
        IF(
            __IsVsLP,
            IF(
                ISBLANK(__SLSAmt_Last) || __SLSAmt_Last = 0,
                BLANK(),
                IF(
                    ISBLANK(__SLSAmt_This) || __SLSAmt_This = 0,
                    -1,
                    DIVIDE(__SLSAmt_This, __SLSAmt_Last) - 1
                )
            )
        )

    RETURN
        IF(
            __IsVsLP,
            __vsLPResult,                                                                                     // vs LP（12 列，每组各 Label 下 1 列，金额同比）
            [Platform Merchandising Act Base Value]      // 其余 8 种 ColType 直接取 Act
        )
```

### 4.4 Platform Merchandising Cell Value（对外值，含汇率换算）

```dax
Platform Merchandising Cell Value =
// ========================================
// 度量值: Platform Merchandising Cell Value
// Display Folder: Platform Merchandising Performance\Cell Values
// 用途: 对外暴露的单元格值
//       - 金额类（Metric_IsCurrencyAmount = TRUE：EOH Amt）→ 按汇率换算
//       - 其余（比率类 / bp 差值类）→ 直接返回 Base Value，不换算
// 依赖: [Platform Merchandising Base Value],
//       'Dim_ColMetric_Platform_Merchandising_Performance'[Metric_IsCurrencyAmount],
//       Slicer_Currency_Selection[Currency_ExchangeRate]
//
// 汇率换算规则:
//   - 数据底表存储 RMB 原始值，USD 时通过 ÷ Currency_ExchangeRate 换算
//   - RMB 时 Currency_ExchangeRate = 1，换算前后值相同
//   - Base Value 层始终保留 RMB 原始值，确保派生计算口径一致；换算集中在展示层
//   - TAR 类比率为 actual / target 同币种相除，SLS Amt% / EOH Amt% / ST% / vs LP 为比率或差值，
//     均不受币种选择影响（Metric_IsCurrencyAmount = FALSE 不换算）
// ========================================
    VAR __BaseValue = [Platform Merchandising Base Value]
    VAR __IsCurrencyAmount = SELECTEDVALUE('Dim_ColMetric_Platform_Merchandising_Performance'[Metric_IsCurrencyAmount], FALSE)
    VAR __ExchangeRate = SELECTEDVALUE(Slicer_Currency_Selection[Currency_ExchangeRate], 1)

    RETURN
        IF(
            ISBLANK(__BaseValue),
            BLANK(),
            IF(
                __IsCurrencyAmount,
                DIVIDE(__BaseValue, __ExchangeRate),   // 金额类: 汇率换算
                __BaseValue                            // 其他: 不换算
            )
        )
```

### 4.5 Platform Merchandising Cell Display（格式化显示）

```dax
Platform Merchandising Cell Display = 
// ========================================
// 度量值: Platform Merchandising Cell Display
// Display Folder: Platform Merchandising Performance\Formatting
// 用途: 按 Metric_Format 单字段格式化显示
// 依赖: [Platform Merchandising Cell Value],
//       'Dim_ColMetric_Platform_Merchandising_Performance'[Metric_Format],
//       Slicer_Currency_Selection[Currency_Symbol]
//
// 格式类型（口径文档子模块八 §34-§39 数据类型 + 附属指标类型）:
//   percent_0dp → FORMAT(__Value, "#,##0%") 百分比整数，不含正号
//                 （SLS Amt% / EOH Amt% / ST% / TAR ACH% / MTD TAR Progress / YTD TAR Progress）
//   currency    → __CurrencySymbol & FORMAT(__Value, "#,##0")（EOH Amt，符号由币种切片器决定，§38）
//   integer     → FORMAT(__Value, "#,##0")（EOH Units，期末库存数量，§38）
//   integer_bp  → FORMAT(__Value, "#,##0") & "bp"（扩展格式保留；原 vs LP 占比差值列已改为金额同比，列维度表不再使用该格式）
//   percent_1dp → FORMAT(__Value, "#,##0.0%") 百分比一位小数（扩展格式，当前无列使用）
//
// 空值规则（两套写法二选一，见 RETURN）:
//   方案一（当前启用）: 空值按数据格式显示对应的 0——currency → 币种符号 & 0（如 $0），
//            integer → 0，百分比类 → 0%（空值不带小数位）；
//            行的显示由矩阵视觉对象级别筛选 [Platform Merchandising Row IsVisible] = 1 控制
//   方案二（停用）  : 空值显示 "-"
//   TAR 类"不计算"（跨财月 / 跨财年 / Quarter / Year 的 MTD 等）Act Base Value 返回 BLANK，按空值规则显示 0%
// 极小负值: 负数四舍五入后为 0 时 FORMAT 不输出负号，统一在文本前补负号
// ========================================
    VAR __RawValue = [Platform Merchandising Cell Value]
    VAR __Value = COALESCE(__RawValue, 0)   // 空值按 0 参与格式化（TAR 类返回的 "-" 等文本原值透传）
    VAR __IsEmpty = ISBLANK(__RawValue)
    VAR __Format = SELECTEDVALUE('Dim_ColMetric_Platform_Merchandising_Performance'[Metric_Format])
    VAR __CurrencySymbol = SELECTEDVALUE(Slicer_Currency_Selection[Currency_Symbol], "¥")

    // 数值文本：按 Metric_Format 格式化
    VAR __Text =
        SWITCH(
                __Format,
                // ─── 金额类（货币符号 + 千分位整数）───
                "currency",
                    __CurrencySymbol & FORMAT(__Value, "#,##0"),                                    // ¥640,299
                // ─── 百分比整数，不含正号（占比 / 售罄率 / TAR 类）───
                "percent_0dp",
                    FORMAT(__Value, "#,##0%"),                                                       // 26%
                // ─── bp 差值（占比差值 ×10000 转 bp，不含正号）───
                "integer_bp",
                    FORMAT(__Value , "#,##0") & "bp",                                         // -152bp / 0bp
                // ─── 扩展格式（便于后续快速调整）───
                "percent_1dp",
                    FORMAT(__Value, "#,##0.0%"),                                                    // 26.5%
                "delta_pct_0dp",
                    IF(__Value > 0, "+", "") & FORMAT(__Value, "#,##0%"),                           // +26% / -3%
                "delta_pct_1dp",
                    IF(__Value > 0, "+", "") & FORMAT(__Value, "#,##0.0%"),                         // +14.5%
                "integer",
                    FORMAT(__Value, "#,##0"),                                                       // 3,160
                "decimal_1dp",
                    FORMAT(__Value, "#,##0.0"),                                                     // 203.5
                "currency_M_K_Int_0db",
                    IF(
                        __Value < 1000,
                        __CurrencySymbol & FORMAT(__Value, "#,##0"),                                // ¥999
                        IF(
                            __Value < 1000000,
                            __CurrencySymbol & FORMAT(__Value / 1000, "#,##0.0") & "K",             // ¥1.5K
                            __CurrencySymbol & FORMAT(__Value / 1000000, "#,##0.0") & "M"           // ¥1.5M
                        )
                    ),
                "integer_M_K_Int_0db",
                    IF(
                        __Value < 1000,
                        FORMAT(__Value, "#,##0"),                                                   // 999
                        IF(
                            __Value < 1000000,
                            FORMAT(__Value / 1000, "#,##0.0") & "K",                                // 1.5K
                            FORMAT(__Value / 1000000, "#,##0.0") & "M"                              // 1.5M
                        )
                    ),
                // ─── 默认 ─────────────────────────────────
                FORMAT(__Value, "#,##0.00")
            )

    // 极小负值补负号：负数四舍五入后为 0 时文本不含 "-"，在文本前补负号（显示 -0% / $-0 / -0）
    VAR __SignedText =
        IF(
            ISNUMBER(__RawValue) && __RawValue < 0 && NOT CONTAINSSTRING(__Text, "-"),
            "-" & __Text,
            __Text
        )

RETURN
    // ── 方案一（启用）：空值按数据格式显示对应的 0（按 Metric_Format 逐项列举，未识别的格式按 0 显示）──
    IF(
        __IsEmpty,
        SWITCH(
            __Format,
            "currency",                __CurrencySymbol & "0",    // $0
            "currency_M_K_Int_0db",    __CurrencySymbol & "0",    // $0（空值不带 K / M 单位）
            "percent_0dp",             "0%",
            "percent_1dp",             "0%",                      // 空值不带小数位，与计算得到的 0.0% 可区分
            "delta_pct_0dp",           "0%",                      // 空值不带正号
            "delta_pct_1dp",           "0%",                      // 空值不带正号和小数位
            "integer",                 "0",
            "integer_M_K_Int_0db",    "0",
            "integer_bp",             "0bp",
            "decimal_1dp",             "0",
            "0"                                                   // 默认 / 后续新增格式：0
        ),
        __SignedText
    )
    // ── 方案二（停用）：空值显示 "-" ──
    // 保留行内的空值显示 "-"；全空行由 [Platform Merchandising Row IsVisible] 视觉筛选隐藏，'-' 不会触发行自动隐藏
    // IF(
    //     __IsEmpty,
    //     "-",
    //     __SignedText
    // )
```

### 4.6 Platform Merchandising Cell Font Color（字体颜色）

```dax
Platform Merchandising Cell Font Color =
// ========================================
// 度量值: Platform Merchandising Cell Font Color
// Display Folder: Platform Merchandising Performance\Formatting
// 用途: 按 Metric_ColorRule 字段分发字体颜色
// 依赖: [Platform Merchandising Cell Value],
//       'Dim_ColMetric_Platform_Merchandising_Performance'[Metric_ColorRule,
//        Metric_ColorPositive/Negative/Zero/Default]
//
// 颜色规则:
//   1. 全部基础指标列（SLS Amt% / EOH Units / EOH Amt / EOH Amt% / ST% / TAR ACH% /
//      MTD TAR Progress / YTD TAR Progress）固定 #252423 → "fixed_black"
//   2. vs LP（差值为正 / 负 / 零三色）→ "pos_neg_zero"
// ========================================
    VAR __Value = [Platform Merchandising Cell Value]
    VAR __ColorRule = SELECTEDVALUE('Dim_ColMetric_Platform_Merchandising_Performance'[Metric_ColorRule], "fixed_default")
    VAR __ColorPositive = SELECTEDVALUE('Dim_ColMetric_Platform_Merchandising_Performance'[Metric_ColorPositive], "#1A9018")
    VAR __ColorNegative = SELECTEDVALUE('Dim_ColMetric_Platform_Merchandising_Performance'[Metric_ColorNegative], "#D64550")
    VAR __ColorZero = SELECTEDVALUE('Dim_ColMetric_Platform_Merchandising_Performance'[Metric_ColorZero], "#E1C233")
    VAR __ColorDefault = SELECTEDVALUE('Dim_ColMetric_Platform_Merchandising_Performance'[Metric_ColorDefault], "#5F6165")

    RETURN
        SWITCH(
            __ColorRule,
            "fixed_black",   "#252423",
            "pos_neg_zero",
                SWITCH(
                    TRUE(),
                    ISBLANK(__Value), __ColorDefault,
                    __Value > 0,      __ColorPositive,
                    __Value < 0,      __ColorNegative,
                    __Value = 0,      __ColorZero,
                    __ColorDefault
                ),
            "fixed_default", __ColorDefault,
            __ColorDefault
        )
```

### 4.7 Platform Merchandising Cell Background Color（背景色）

```dax
Platform Merchandising Cell Background Color =
// ========================================
// 度量值: Platform Merchandising Cell Background Color
// Display Folder: Platform Merchandising Performance\Formatting
// 用途: 区分 ColName 层（指标列）与上层（Label / ChannelGroup）的背景色
// 依赖: ISINSCOPE('Dim_ColMetric_Platform_Merchandising_Performance'[ColName])
// ========================================
    VAR __IsMetricCol = ISINSCOPE('Dim_ColMetric_Platform_Merchandising_Performance'[ColName])
    RETURN
        IF(
            __IsMetricCol,
            "#FFFFFF",   // ColName 层（指标列）: 白色
            "#E6D9C7"    // Label / ChannelGroup 层: 中米色
        )
```

### 4.8 Platform Merchandising Row IsVisible（行可见性判定）

```dax
Platform Merchandising Row IsVisible =
// ========================================
// 度量值: Platform Merchandising Row IsVisible
// 中文名: 行可见性判定（行过滤度量值）
// Display Folder: Platform Merchandising Performance\Visual Filters
// 用途: 矩阵视觉对象级别筛选器使用（Row IsVisible = 1 仅保留
//       TTL 本期 / 上期有销售金额，或期末库存数量大于 0 的行）；
//       整行为空、整行为 0、有 0 有空的行均被隐藏
// 判断条件: [SLS Amt TY] <> 0 OR [EOH Unit TY] > 0 OR [SLS Amt LY] <> 0
//       （本模块无 SLS Amt / EOH Units 的独立展示列，三个值按下方方式取得）
// 说明: 矩阵按「行 × 列」逐个单元格求值；销售金额在度量值内直接计算且不依赖
//       列维度表，期末库存经 REMOVEFILTERS + 三条件固定到 Platform / TTL 列取值，
//       因此同一行各单元格的判断结果一致，整行保留或整行隐藏；
//       ISNUMBER 判断用于兼容矩阵挂载「空值变横杠」计算组的情况——
//       计算项会把空值改写为文本 "-"，文本与数字比较恒为不相等且恒大于数字，
//       不加判断时空值行会被错误保留
// ========================================

// ── 品牌筛选（Slicer_Label_Default_Value 断开维度，VALUES + IN 显式传导，语义同 Act Base Value）──
VAR __Labels = VALUES(Slicer_Label_Default_Value[label])

// ── This Period 时间区间 ──
VAR __PeriodMin = SELECTEDVALUE(Slicer_Time_Frame_Min_This[TimeFrame_Min])
VAR __PeriodMax = SELECTEDVALUE(Slicer_Time_Frame_Max_This[TimeFrame_Max])

// ── Last Period 时间区间 ──
VAR __PeriodMin_LY = SELECTEDVALUE(Slicer_Time_Frame_Min_Last[TimeFrame_Min])
VAR __PeriodMax_LY = SELECTEDVALUE(Slicer_Time_Frame_Max_Last[TimeFrame_Max])

// ── product_type 上年同季（必须在移除筛选【之前】捕获 VALUES）──
VAR __SelectedProductType = VALUES('Slicer_Product_Type'[product_type])
VAR __PrevFilter_Sales =
    FILTER(
        ALL('a02_e2e_product_performance_sales_summary_d'[product_type_prev]),
        'a02_e2e_product_performance_sales_summary_d'[product_type_prev] IN __SelectedProductType
    )

// ── SLS Amt TY：TTL 全渠道（ALLSELECTED 渠道列，同 Act Base Value 的 TTL 上下文）+ 品牌 + This Period ──
VAR __SlsAmtTY =
    CALCULATE(
        SUM('a02_e2e_product_performance_sales_summary_d'[net_sales_amt]),
        ALLSELECTED('a02_e2e_product_performance_sales_summary_d'[platform]),
        ALLSELECTED('a02_e2e_product_performance_sales_summary_d'[shop_name]),
        'a02_e2e_product_performance_sales_summary_d'[brand] IN __Labels,
        'a02_e2e_product_performance_sales_summary_d'[data_date] >= __PeriodMin,
        'a02_e2e_product_performance_sales_summary_d'[data_date] <= __PeriodMax
    )

// ── SLS Amt LY：Last Period 区间 + 商品维度上年同季（口径同 LY Base Value 的 __SLSAmt_Last）──
VAR __SlsAmtLY =
    CALCULATE(
        SUM('a02_e2e_product_performance_sales_summary_d'[net_sales_amt]),
        ALLSELECTED('a02_e2e_product_performance_sales_summary_d'[platform]),
        ALLSELECTED('a02_e2e_product_performance_sales_summary_d'[shop_name]),
        'a02_e2e_product_performance_sales_summary_d'[brand] IN __Labels,
        REMOVEFILTERS('Slicer_Product_Type'),
        __PrevFilter_Sales,
        'a02_e2e_product_performance_sales_summary_d'[data_date] >= __PeriodMin_LY,
        'a02_e2e_product_performance_sales_summary_d'[data_date] <= __PeriodMax_LY
    )

// ── EOH Unit TY：移除当前列筛选后固定到 Platform / TTL 列，按 ColType 取期末库存数量 ──
VAR __EohUnitTY =
    CALCULATE(
        [Platform Merchandising Act Base Value],
        REMOVEFILTERS('Dim_ColMetric_Platform_Merchandising_Performance'),
        'Dim_ColMetric_Platform_Merchandising_Performance'[ChannelGroup] = "Platform",
        'Dim_ColMetric_Platform_Merchandising_Performance'[Label_Value] = "TTL",
        'Dim_ColMetric_Platform_Merchandising_Performance'[ColType] = "EOH Units"
    )

// ── 非数字的值按无数据处理 ──
VAR __HasSlsAmtTY = IF(ISNUMBER(__SlsAmtTY), __SlsAmtTY <> 0, FALSE)
VAR __HasEohUnitTY = IF(ISNUMBER(__EohUnitTY), __EohUnitTY > 0, FALSE)
VAR __HasSlsAmtLY = IF(ISNUMBER(__SlsAmtLY), __SlsAmtLY <> 0, FALSE)

RETURN
    IF(
        __HasSlsAmtTY || __HasEohUnitTY || __HasSlsAmtLY,
        1,   // 任一条件成立：保留该行
        0    // TTL 本期 / 上期均无销售且期末无库存：隐藏该行
    )
```

- **三个值的口径**：
  - SLS Amt TY：TTL 全渠道（ALLSELECTED 渠道列，保留外部渠道切片器）、选中品牌、This Period 区间的 `sum(net_sales_amt)`，即 SLS Amt% 的分子
  - SLS Amt LY：Last Period 区间（Min_Last / Max_Last 切片器）、商品维度按 product_type 上年同季映射，口径同 `LY Base Value` 的 `__SLSAmt_Last`（vs LP 的基线）
  - EOH Unit TY：期末快照日（TimeFrame_Max）单日 `sum(inv_qty)`，复用 `Act Base Value` 的 "EOH Units" 路由
- **为什么销售金额在度量值内直接计算**：本模块的列指标没有 SLS Amt 绝对值这一 ColType，`Act Base Value` / `LY Base Value` 无法直接返回销售额，所以在度量值内按相同口径计算
- **比较符号**：销售金额用 `<> 0`（负值净销售的行也保留），库存数量用 `> 0`，按业务给定条件实现
- **配置方式**：矩阵视觉对象级别筛选器加入 `[Platform Merchandising Row IsVisible] = 1`；三个条件之间是「或者」关系，需合并在该度量值内判断，不要拆成多张筛选卡片

---

## 5. 度量值清单与 Display Folder

| 序号 | 度量值名称                                   | Display Folder | 用途                                                                                                                            |
| ---- | -------------------------------------------- | -------------- | ------------------------------------------------------------------------------------------------------------------------------- |
| 1    | Platform Merchandising Act Base Value        | Base Metrics   | This Period 基础值（8 种基础 ColType）；渠道上下文 + 品牌 VALUES+IN 显式过滤（断开维度）+ ColType 路由 + TAR 粒度分支；RMB 原值 |
| 2    | Platform Merchandising LY Base Value         | Base Metrics   | Last Period SLS Amt（vs LP 金额同比的同期金额；品牌过滤同 Act）                                                       |
| 3    | Platform Merchandising Base Value            | Base Metrics   | 总路由（vs LP 派生 + 整表 REMOVEFILTERS + 渠道三条件重路由；其余直接取 Act）；68 列全覆盖                                       |
| 4    | Platform Merchandising Cell Value            | Cell Values    | 对外值：金额类（EOH Amt）汇率换算（÷ Currency_ExchangeRate）                                                                   |
| 5    | Platform Merchandising Cell Display          | Formatting     | 格式化显示文本（percent_0dp / currency / integer_bp + 扩展格式）；空值返回 BLANK()                                              |
| 6    | Platform Merchandising Cell Font Color       | Formatting     | 字体颜色（基础指标 = fixed_black；vs LP = pos_neg_zero 三色）                                                                   |
| 7    | Platform Merchandising Cell Background Color | Formatting     | 背景色（ColName 层#FFFFFF vs 上层 #E6D9C7）                                                                                     |
| 8    | Platform Merchandising Row IsVisible         | Visual Filters | 行过滤（TTL 口径：SLS Amt TY / LY <> 0，EOH Unit TY > 0，任一成立返回 1）；矩阵视觉对象级别筛选 = 1                             |

---

## 6. 血缘关系图

```
┌─────────────────────────────────────────────────────────────────────┐
│                        数据源层                                      │
│  a02_e2e_product_performance_sales_summary_d（销售类，日粒度）       │
│  字段: data_date, platform, shop_name, framework, category,         │
│        brand, ..., net_sales_amt                                    │
│  a02_e2e_product_performance_inv_summary_d（库存类，日快照）        │
│  字段: data_date + 商品维度（与 sales 同名同构，无渠道字段）,        │
│        inv_qty, msrp_inv_amt                                       │
│  a05_e2e_product_fcst_data_d（目标类）                              │
│  字段: data_date, platform, shop_name, brand, framework,            │
│        category, fcst_sales_amt（无 TTL 预聚合值）                  │
└─────────────────────────────┬───────────────────────────────────────┘
                              │ 行维度 / 渠道切片器 1:N 自动传递
                              │ （日期 + 品牌 Slicer_Label_Default_Value 断开维度，
                              │  区间与 [brand] 均在度量值内显式过滤）
                              ▼
┌─────────────────────────────────────────────────────────────────────┐
│                        度量值层                                      │
│                                                                     │
│  ┌───────────────────────────┐   ┌───────────────────────────┐      │
│  │ Platform Merchandising    │   │ Platform Merchandising    │      │
│  │ Act Base Value            │   │ LY Base Value             │      │
│  │ (This Period + 期末快照   │   │ (Last Period SLS Amt%)    │      │
│  │  + TAR 三区间 target)     │   └────────────┬──────────────┘      │
│  └────────────┬──────────────┘                │                     │
│               │        ┌──────────────────────────────┐             │
│               │◄───────│ Dim_ColMetric_Platform_       │             │
│               │        │ Merchandising_Performance     │             │
│               │        │ (ChannelGroup / Label /       │             │
│               │        │  Label_Value / ColType)       │             │
│               │        ├──────────────────────────────┤             │
│               │◄───────│ Slicer_Time_Frame[_Min/Max_   │             │
│               │        │ This / _Min/Max_Last]         │             │
│               │        │ (粒度 / 区间 / 财月财年字段)   │             │
│               ▼        └──────────────────────────────┘             │
│  ┌──────────────────────────────────────────────────────┐           │
│  │ Platform Merchandising Base Value                    │           │
│  │ (总路由: vs LP = SLS Amt% This - Last，整表           │           │
│  │  REMOVEFILTERS + 渠道三条件重路由取分子；             │           │
│  │  其余 8 种直接取 Act)                                │           │
│  └───────────────────────┬──────────────────────────────┘           │
│                          ▼                                          │
│  ┌──────────────────────────────────────────────────────┐           │
│  │ Platform Merchandising Cell Value                    │           │
│  │ (金额类 EOH Amt 汇率换算 ÷ Currency_ExchangeRate)   │           │
│  │          ▲ Slicer_Currency_Selection                 │           │
│  └───────────────────────┬──────────────────────────────┘           │
│                          ▼                                          │
│  ┌──────────────────────────────────────────────────────┐           │
│  │ Platform Merchandising Cell Display                  │           │
│  │ (按 Metric_Format 格式化 + Currency_Symbol 拼接；     │           │
│  │  空值返回 BLANK() 支撑行自动隐藏)                     │           │
│  └───────────────────────┬──────────────────────────────┘           │
│                          ▼                                          │
│  ┌──────────────────────────────────────────────────────┐           │
│  │ Cell Font Color / Cell Background Color               │           │
│  └──────────────────────────────────────────────────────┘           │
└─────────────────────────────────────────────────────────────────────┘
                               │
                               ▼
┌─────────────────────────────────────────────────────────────────────┐
│                        可视化层（矩阵）                              │
│  行: Slicer_Framework[framework] > Slicer_Category[category]        │
│      （framework 按 sort_order 按列排序）                           │
│  列: 'Dim_ColMetric_Platform_Merchandising_Performance'[ChannelGroup]│
│      > [Label] > [ColName]（ChannelGroup_Sort / Label_Sort /        │
│      ColName_Sort 排序）                                             │
│  值: [Platform Merchandising Cell Display]                          │
│  条件格式: 字体颜色 → Cell Font Color；背景色 → Cell Background     │
│  行为: 整行所有度量值 BLANK 时自动隐藏（含层级），无需额外筛选器      │
└─────────────────────────────────────────────────────────────────────┘
```

---

## 7. 注意事项

1. **TAR 类口径核心**：三指标分子（actual）恒为 This Period 区间的 sales[net_sales_amt]，分母（target）区间随粒度分支——TAR ACH% 全粒度 date to date（This / This）；MTD Progress 在 Day / Week 不跨财月时取 TimeFrame_Max 所在财月汇总 target（财月区间可超出 This Period，即"本月进度"）、Month 为 This / This、Quarter / Year 不计算；YTD Progress 在 Day / Week / Month / Quarter 不跨财年时取 TimeFrame_Max 所在财年汇总 target、Year 始终计算且为 This / This。"不计算"返回 BLANK，经 Display 的 BLANK() 返回参与整行自动隐藏。
2. **跨财月 / 跨财年判定**：不区分粒度，直接比较 Min_This 与 Max_This 两表的 Month_Value / Year_Value 字段（财月年均为文本类型，如 "2027-08" / "2027"）；时间粒度另行读取 `SELECTEDVALUE(Slicer_Time_Frame[TimeFrame_ID])`。两表各自独立被切片器筛选、互相无关系，SELECTEDVALUE 后拼接比较。
3. **a05 无 TTL 预聚合值**：TTL 列 target 由 ALLSELECTED(a05[platform]) / ALLSELECTED(a05[shop_name]) 汇总取得（与 sales 侧同构），明细列按 Label_Value 直接过滤 a05 渠道字段；不存在汇总行重复计数问题。a05 与日期筛选器断开维度，target 三区间均为度量值内显式 data_date 过滤。
4. **行维度关系传导**：矩阵行取自 Slicer_Framework[framework] / Slicer_Category[category] 维度表字段，与 sales / inv / a05 三张事实表均为一对多关联，行筛选自动传导——inv 侧（EOH / ST% 库存）与 fcst 侧（target）均无需 TREATAS 桥接。若模型中任一维度表与某事实表未建关系，对应侧需补建关系或回退 TREATAS 显式传递。
5. **SLS Amt% 分母口径**：该列渠道上下文 + ALLSELECTED(Slicer_Framework) + ALLSELECTED(Slicer_Category)（两行维度表【整表】，该列渠道全部行合计）。口径文档待确认项「Platform Merchandising Category SLS Amt% 分母范围」按列指标表「SLS Amt% 路由键 + 行维度切换」设计实现；若业务确认为其他分母（如全局合计），仅需调整 `__SLSAmt_Total_Channel` 的 ALLSELECTED 范围（同步调整 LY Base Value 的 `__SLSAmt_Total_LP`）。**为整表写法**（原列级 + 显式排序列组合已废止，原因见注意事项 16 / §3.5）。
6. **vs LP 分子重路由必须整表 REMOVEFILTERS 的原因**：矩阵列头三层（ChannelGroup > Label > ColName）在视觉对象查询（SUMMARIZECOLUMNS）中以 GroupBy 组合筛选形式存在，`REMOVEFILTERS(Dim[ColName])` 单列写法无法从组合筛选中剥离 ColName 部分，残留的 ColName（vs LP 列）筛选与新加的 `ColType = "SLS Amt%"` 互斥 → Dim 表空集 → 分子始终 BLANK；正确模式 = CALCULATE 外捕获 ChannelGroup / Label_Value 标量 + `REMOVEFILTERS(整表)` + 三条件重建（ChannelGroup + Label_Value + ColType 唯一定位单行）。ChannelGroup / Label 层汇总单元格无唯一 ColType → BLANK。
7. **vs LP 列（ColType = Amt vs LP）为 SLS Amt 金额同比（百分比整数）**：本期金额 / 同期金额 − 1，列名沿用 vs LP，不再是占比差值（bp）。本期金额在 Base Value 的 vs LP 分支内直接计算（渠道上下文、品牌过滤、时间区间与 Act Base Value 一致）；同期金额取自 LY Base Value；同期金额为 0 或空返回 BLANK，本期金额为 0 或空且同期有值返回 −1（显示 -100.0%）；两期金额同为 RMB 原始值，不受币种影响。
13. **空值显示与极小负值在 Cell Display 处理**：空值按数据格式显示对应的 0——currency → 币种符号 & 0（如 $0），integer → 0，百分比类 → 0%（空值不带小数位）；原「空值显示 "-"」写法以注释保留，两套写法二选一。负数四舍五入后为 0 时 FORMAT 不输出负号，Cell Display 统一判断原值小于 0 且文本不含 "-" 时在文本前补负号。TAR 类「不计算」时 Act Base Value 返回 BLANK，与其他空值一样显示 0%；Value 层各度量值空值仍返回 BLANK，不补 0。
    - **空值与计算得到的 0 的区别**：矩阵各列均为整数百分比格式，空值显示 0%（不带正负号和小数位），计算得到的 0 也显示 0%，仅靠显示无法区分；四舍五入后为 0 的极小负值显示 -0%，可与空值区分。需要区分空值与真实 0 时看字体颜色：空值用默认色，计算得到的 0 用零值色（仅 pos_neg_zero 规则的 Amt vs LP 列有零值色）。卡片图的五个指标为一位小数格式，空值显示 0%，计算得到的 0 显示 0.0%，可以直接区分。
    - **金额格式的空值**：带币种符号显示（如 $0），数量格式显示 0，百分比格式显示 0%，均不带正负号。
    - **列名**：矩阵列标题使用 ColType（Label + ColType 两级列头），原 vs LP 列的 ColType 与 ColName 均改为 Amt vs LP（SLS Amt 金额同比）；度量值中按 ColType = "Amt vs LP" 路由，替换度量值时须与列维度表同步更新，否则该列无数据。
8. **TTL 的 ALLSELECTED 语义**：TTL 列对 [platform] / [shop_name] 应用 ALLSELECTED——移除视觉对象内部的渠道筛选，保留外部切片器，即外部筛选上下文下的全渠道合计；**ST% 例外**：分子整表 REMOVEFILTERS 两张渠道维度表，不受外部渠道切片器影响（见注意事项 18）；不选或多选 Label 时 SELECTEDVALUE 默认 "TTL"。
9. **非 TTL 列与外部渠道切片器的交集关系**：Platform / Store 列的渠道过滤基于 ALLSELECTED 集与 Label_Value 取交集。如外部 platform 切片器仅选 TM，则 JD 列返回空（外部切片器限定数据范围）。
10. **inv 表无渠道字段**：a02_e2e_product_performance_inv_summary_d 无 platform / shop_name，渠道上下文不作用于库存侧；EOH Units / EOH Amt / EOH Amt% / ST% 仅 TTL 列展示，其值实际为全渠道口径（ST% 分子显式整表 REMOVEFILTERS 渠道维度表，与分母库存对齐，见注意事项 18）。EOH Amt 与 EOH Units 业务上为「数量 × msrp」关系（同一快照日、同一行维度筛选下分别对 msrp_inv_amt / inv_qty 求和），二者口径独立、不互相推导。
11. **期末时点机制**：期末日期 = end period 最后一天，直接读 `SELECTEDVALUE(Slicer_Time_Frame_Max_This[TimeFrame_Max])` 单日过滤（`__EndPeriodDate_This`；Max_This 表为断开维度，读值不随行维度 / 商品切片器漂移）；快照表按日存储只取单日，整段区间求和会重复计数库存；该日快照缺数时指标为空，不回退取范围内最近一天（与口径「end period 最后一天」一致）。EOH Units / EOH Amt / EOH Amt%（分子分母）/ ST% 分母库存共用此机制。
12. **汇率换算分层**：Base Value 层始终保留 RMB 原始值；换算集中在 Cell Value（÷ Currency_ExchangeRate，RMB 时汇率 = 1，仅 EOH Amt 金额类）；Cell Display 只拼接 Currency_Symbol。金额类判定用 Metric_IsCurrencyAmount；TAR / SLS Amt% / EOH Amt% / ST% / vs LP 为比率或差值，不受币种影响。
13. **Display 空值返回 BLANK()，行可见性由行过滤度量值控制**：`Cell Display` 对空值一律返回 BLANK()；矩阵挂载「空值变横杠」计算组后，空值单元格显示为 "-"（文本），此时矩阵不再自动隐藏全空行，行的显示与否由视觉对象级别筛选 `[Platform Merchandising Row IsVisible] = 1`（§4.8）控制，整列为空的列显示为整列 "-"。
14. **字段名已核对数据字典**：net_sales_amt / platform / shop_name / framework / category（sales 表）；inv_qty / msrp_inv_amt（inv 表）；fcst_sales_amt / data_date / platform / shop_name / brand / framework / category（a05 表）；日期字段统一为 data_date（date 类型）。
15. **DAX 语法规范**：文本常量使用双引号，单引号仅用于表名，列名使用方括号；渠道上下文过滤器用 UNION + FILTER 构造（IF 分支返回表会被降级为标量）；与口径文档存在争议时一切以口径文档为准。
16. **占比分母 ALLSELECTED 必须整表**：`ALLSELECTED(Slicer_Framework)` / `ALLSELECTED(Slicer_Category)` 整表移除——Slicer_ 维度表含 sort_order 排序列（framework 按 sort_order 按列排序），列级写法（含原「列级 + 显式排序列」组合）下排序列筛选经按列排序 1:1 反推（auto-existence）残留，分母退化为当前行 → 占比恒 100%；整表移除一并清除值列与排序列隐藏筛选，分母 = 该列渠道上下文下全部行合计。This 侧（`__SLSAmt_Total_Channel`、`__EOHAmt_Total`）与 LY 侧（`__SLSAmt_Total_LP`）三处同构。
17. **品牌筛选器断开维度（Slicer_Label_Default_Value）**：本模块品牌筛选由原 Slicer_Label（一对多关系自动传导）改为 Slicer_Label_Default_Value（本模块专属，结构与 Slicer_Label 一致、值域 = 事实表 [brand] distinct 值，与 sales / inv / a05 三张事实表**全部断开关系**），度量值内 `VALUES(Slicer_Label_Default_Value[label])` + `'fact'[brand] IN __Labels` 显式过滤（Act 8 处 / LY 2 处 CALCULATE 全覆盖；Base Value 总路由的 vs LP 分支经 Act / LY 继承，无需另加）。语义：单选 / 多选 → 选中集合过滤；全不选 → VALUES 返回整表 → IN 等价无筛选（全部品牌）；**默认值 "M Polo" 由报表保存时切片器初始选中状态实现，DAX 层不兜底**（用户清空选择 = 回到全部品牌，而非回落 M Polo——此为有意取舍）。brand 谓词为普通显式过滤器，各占比分母的 ALLSELECTED 仅作用于 framework / category / platform / shop_name 列，不会剥离 brand 过滤——分母仍限定在选中品牌内，占比口径不变。值域必须与 [brand] 严格一致（含大小写 / 空格），不匹配将得到空结果。**页面配置红线**：本页面原 Slicer_Label 切片器必须移除（关系仍在，保留会继续传导并与显式过滤叠加冲突）；新切片器不与其他页面的 Slicer_Label 同步切片器；其他模块继续使用 Slicer_Label（关系保留），零影响。
18. **ST% 全渠道**：ST% 分子新增 `__STSLSAmt_This`，不传 `__PlatformCtx` / `__ShopNameCtx`，改为 `REMOVEFILTERS('Slicer_Platform_Selection')` + `REMOVEFILTERS('Slicer_Store_Name')`（渠道两张维度表【整表】）；分母 `__EOHAmt` 不变；品牌过滤 `[brand] IN __Labels` 保留；度量名称不变。三条结论：① `REMOVEFILTERS` 渠道维度表整表即可切断切片器对事实表的筛选（事实表的渠道过滤是维度表筛选经 1:N 关系传播的结果），**不需要也不应该加 `REMOVEFILTERS(sales)`**——整表移除会误删行维度 / 品牌经关系传播的筛选；② 必须整表而非列级（维度表有按列排序字段）；③ 前提是渠道筛选只来自这两张维度表且关系单向，若有筛选器直接使用事实表 platform / shop_name 字段，需补事实表列级 REMOVEFILTERS。预期：切换渠道切片器，SLS Amt% / Amt vs LP / TAR 类变化，ST% 不变。
19. **LP 基线商品维度 = 上年同季**：`Platform Merchandising LY Base Value` 两处 CALCULATE（`__SLSAmt_Last` / `__SLSAmt_Total_LP`）内均加 `REMOVEFILTERS('Slicer_Product_Type')` + `__PrevFilter_Sales`（两步缺一不可；`VALUES('Slicer_Product_Type'[product_type])` 必须在移除前捕获）；行维度为 framework / category，product_type 不上行，分子分母共用同一组选中值；Act Base Value 与 TAR 类不受影响；product_type 切片器未选（全选）时的边界行为待业务确认。
20. **矩阵行过滤**：矩阵视觉对象级别筛选 `[Platform Merchandising Row IsVisible] = 1`（§4.8），判断条件为 TTL 口径的 `[SLS Amt TY] <> 0 OR [EOH Unit TY] > 0 OR [SLS Amt LY] <> 0`：
    - **隐藏范围**：整行为空、整行为 0、有 0 有空的行都被隐藏；保留行内各单元格的空值由「空值变横杠」计算组显示 "-"，0 显示 0。本模块无 EOH Units 的上期判断。
    - **固定到 TTL 判断**：矩阵按「行 × 列」逐个单元格求值，行过滤度量值必须移除当前列筛选后固定到 Platform / TTL 列（或直接按 TTL 口径计算），否则结果会随列变化；ChannelGroup / Label 层的汇总单元格同样按 TTL 口径判断。
    - **与计算组的配合**：比较前用 `ISNUMBER` 判断，计算组把空值改写为文本 "-" 时结果同样正确。
    - **上线后核对**：总计行是否只统计保留下来的行；行过滤度量值在每个单元格上多计算三个基础值，矩阵 68 列，留意打开速度。
