---
alwaysApply: true
---

# DAX 编码规范

## 1. 命名约定

### 度量值（Measures）
- 使用清晰的业务语义命名，英文优先
- 前缀/后缀规范：

| 前缀/后缀 | 用途 | 示例 |
|-----------|------|------|
| **无前缀** | 基础聚合度量值 | `Total Sales`, `Order Count`, `Average Price` |
| **KPI_** | 关键绩效指标 | `KPI_SalesGrowth`, `KPI_ProfitMargin` |
| **CAL_** | 复杂计算指标 | `CAL_SalesPerCustomer`, `CAL_AOV` |
| **RATIO_** | 比率指标 | `RATIO_ConversionRate`, `RATIO_Margin` |
| **YTD_** | 本年至今 | `YTD_Sales`, `YTD_Revenue` |
| **MTD_** | 本月至今 | `MTD_Sales`, `MTD_Profit` |
| **PY_** | 去年同期 | `PY_Sales`, `PY_Orders` |
| **% 结尾** | 百分比/比率 | `Profit Margin %`, `YoY Growth %` |
| **Rank 结尾** | 排名 | `Sales Rank`, `Customer Rank` |
| **_ 前缀** | 辅助/内部度量值（隐藏） | `_Base Revenue`, `_Helper Count` |
| **_ Cell Display | 构建中国式报表的时候，行列需要自定义的情况，值返回格式化后的度量，度量命名需要带有矩阵名称 | `KPI Breakdown Cell Display` |
| **_ Value / _ Display 后缀 | 表格类指标：Value 度量值返回数字，供排序、筛选和其他度量值引用；需要固定格式或带符号展示时另写 Display 度量值返回文本 | `Label & Division Table SLS Amt% Value`、`Label & Division Table SLS Amt% Display` |

- 禁止使用拼音或中英混拼
- 避免与列名冲突（度量值名称不应与模型中任何列名相同）

### 计算列（Calculated Columns）
- 以 `CC_` 前缀标识（可选，团队约定）
- 命名体现其业务含义

### 表命名规范（Table Naming）

基于 Kimball 维度建模方法论，所有表使用前缀标识其类型：

| 前缀 | 含义 | 示例 | 说明 |
|------|------|------|------|
| **Dim_**_** | 构建行列辅助表 | `Dim_RowKPI_KpiBreakdown`, `Dim_ColMetric_KpiBreakdown` | 构建中国式报表的时候，行列需要自定义的情况，表命名需要带有矩阵名称，不然无法和其他矩阵区分 |
| **Dim_** | 维度表 | `Dim_Date`, `Dim_Customer`, `Dim_Store` | 描述性数据，用于筛选和分组 |
| **Fact_** | 事实表 | `Fact_Sales`, `Fact_Orders` | 度量数据，包含可聚合的数值 |
| **Bridge_** | 桥接表 | `Bridge_SalesTerritory` | 解决多对多关系 |
| **Param_** | 参数表 | `Param_TimeFrame`, `Param_TopN` | 用户选择参数，用于动态计算 |
| **CT_** | 计算表 | `CT_DateRange`, `CT_Scaffold` | DAX DATATABLE/CROSSJOIN 生成的辅助表 |
| **_** | 隐藏辅助表 | `_Measures`, `_Parameters` | 不直接面向用户的内部表 |

表命名原则：
- 使用单数名词（`Dim_Customer` 而非 `Dim_Customers`）
- 禁止使用空格和特殊字符
- 避免使用 DAX 保留字作为表名（如 `Date`、`Value`、`Name` 需加前缀 → `Dim_Date`）

### 列命名规范（Column Naming）

#### 主键与外键
```dax
// 维度表主键 — 使用 Key 或 ID 后缀
Dim_Customer[CustomerKey]        // 代理键（推荐）
Dim_Customer[CustomerID]         // 业务键

// 事实表外键 — 与关联维度表主键同名
Fact_Sales[CustomerKey]          // 关联到 Dim_Customer[CustomerKey]
Fact_Sales[DateKey]              // 关联到 Dim_Date[DateKey]
```

#### 属性列
```dax
// 使用 PascalCase，见名知意
Dim_Product[ProductName]         // 名称
Dim_Product[ProductCategory]     // 类别
Dim_Date[MonthName]              // 月份名称
Dim_Date[IsWeekend]              // 布尔标识用 Is/Has 前缀
Dim_Order[IsActive]              // 是否激活
```

#### 计算列
- 可选添加 `Calc_` 前缀区分（团队约定）
- 命名体现其业务含义

### 变量（VAR）
- 使用 `__` 前缀（双下划线）或清晰的描述性命名
- 示例：`__TotalSales`, `__FilteredTable`, `__CurrentDate`
| 列上下文变量 | `__SelR1`, `__SelR2` | 一级/二级列头 |
| 行上下文变量 | `__Brand`, `__Framework`, `__Category` | 行筛选用变量 |
| 特殊标识变量 | `__IsTotal` | Total 行判断 |

## 2. 格式规范

### 缩进与换行
```dax
// 推荐格式
Revenue YTD = 
    VAR __CurrentDate = MAX('Date'[Date])
    VAR __YTDFilter = 
        FILTER(
            ALL('Date'),
            'Date'[Date] <= __CurrentDate
                && 'Date'[Year] = YEAR(__CurrentDate)
        )
    RETURN
        CALCULATE(
            [Total Revenue],
            __YTDFilter
        )
```

- 每个 VAR 独占一行
- RETURN 与 VAR 同级缩进
- 嵌套函数每层缩进 4 个空格
- 长参数列表每个参数独占一行
- 逻辑运算符（&&, ||）放在行首

### 注释
- 复杂度量值（超过 5 行）必须添加头部注释
特别重要：头部注释放在度量值名称之下
- 注释格式：
```dax

Cell Display = 
// ========================================
// 度量值: Cell Display
// 用途: 根据 KPI 格式类型，返回格式化后的文本
// 依赖: [Cell Value], Dim_KPI[KPI_Format]
// ========================================
    VAR __Value = [Cell Value]
    VAR __Format = SELECTEDVALUE(Dim_KPI[KPI_Format])
    RETURN
        SWITCH(
            __Format,
            "currency",   FORMAT(__Value, "$#,##0") & "k",                           // 货币：$250k
            "percent",    FORMAT(__Value, "#,##0") & "%",                             // 百分比：40%
            "delta_pct",  IF(__Value >= 0, "+", "") & FORMAT(__Value, "#,##0") & "%", // 增减：+14%
            "number",     FORMAT(__Value, "#,##0") & "k",                             // 数值：114k
            FORMAT(__Value, "#,##0")                                                  // 默认
        )
```
DAX本身也需要有必要的注释信息，如：
```dax
"Store_ID", STRING,           // 主键标识，用于唯一标识每个店铺选项
MaxValue < 0, FORMAT(BasePoints, "0") & "bp",  // 负数自带负号
```

### 文本常量Constraint (硬性约束)
- 文本常量必须使用双引号 " "：在编写 DAX 或 Power Query 代码时，所有表示具体文本值（String Literal）的地方，必须且只能使用英文双引号（例如 "Active"、"Acceleration"），严禁使用单引号。
- 单引号 ' '仅限表名：单引号仅用于包裹包含空格、特殊字符或保留字的表名（例如 'Sales Table'），绝对不能用于包裹文本值。
- 列名使用方括号 [ ]：所有列引用必须使用方括号（例如 [framework]、'Table'[Column]）。
- Example (示例纠正):
- ❌ 错误写法 (SQL风格):​ FILTER('Table', 'Table'[framework] = **'Acceleration'**)
- ✅ 正确写法 (DAX规范):​ FILTER('Table', 'Table'[framework] = **"Acceleration"**)

## 3. DAX 编写原则

### 性能优先
- 优先使用 VAR 避免重复计算
- 避免嵌套 CALCULATE（超过 2 层需重构）
- 优先使用 REMOVEFILTERS 替代 FILTER(ALL(...))
- 迭代函数（SUMX, AVERAGEX 等）注意迭代表的大小
- 避免在度量值中使用 IF + 大型表迭代

### 上下文清晰
- 明确区分行上下文和筛选器上下文
- CALCULATE 的每个筛选参数必须有明确意图
- 避免不必要的上下文转换
- 使用 SELECTEDVALUE 替代 VALUES（当期望单值时）

### 可维护性
- 复杂计算分解为多个度量值（基础 → 中间 → 最终）
- 使用 Display Folder 组织度量值
- 每个度量值单一职责

## 4. 禁止事项

- ❌ 禁止使用隐式度量值（直接拖字段到视觉对象值区域）
- ❌ 禁止在度量值中硬编码日期或业务参数
- ❌ 禁止使用 EARLIER（用 VAR 替代）
- ❌ 禁止未经验证的 CALCULATE 嵌套
- ❌ 禁止在计算列中引用度量值

## 5. 命名检查清单

### 表命名
- [ ] 使用前缀标识表类型（Dim_、Fact_、Bridge_、Param_、CT_）
- [ ] 表名清晰描述内容，使用单数名词
- [ ] 避免使用空格、特殊字符和 DAX 保留字

### 列命名
- [ ] 主键使用 Key 或 ID 后缀
- [ ] 外键与关联维度表主键同名
- [ ] 布尔列使用 Is/Has 前缀（`IsActive`, `HasDiscount`）
- [ ] 使用 PascalCase，列名见名知意

### 度量值命名
- [ ] 度量值名称准确反映计算内容
- [ ] 复杂度量值使用类型前缀（KPI_、CAL_、RATIO_）
- [ ] 时间智能度量值标识时间范围（YTD_、MTD_、PY_）
- [ ] 避免与列名冲突

### 整体一致性
- [ ] 全项目使用相同的命名风格（PascalCase 或 snake_case，不混用）
- [ ] 命名规范已文档化并团队共享

## 6. 常见命名错误

```dax
// ❌ 错误：使用 DAX 保留字
Date = ...         // Date 是 DAX 函数
Value = ...        // Value 是 DAX 函数
// ✅ 正确：添加前缀
Dim_Date = ...
SalesValue = ...

// ❌ 错误：模糊命名
Data = ...
Calc1 = ...
// ✅ 正确：描述性命名
Customer_Demographics = ...
Revenue_Growth = ...

// ❌ 错误：大小写风格不一致
totalSales = ...
Total_Sales = ...
TOTAL_SALES = ...
// ✅ 正确：统一 PascalCase
TotalSales = ...
```

## 7. 空值与边界处理

本节分两部分，适用范围不同：

| 小节 | 什么时候适用 |
|------|--------------|
| 7.1 / 7.2：比率类、差值类对比的空值规则 | 每次编写或修改 DAX 度量值时都核对 |
| 7.3 / 7.4：显示度量值的空值文本、极小负值补负号 | 只在页面要求空值显示 0（或需要写、改显示度量值）时适用，不是每次必须 |

空值显示 0 不是默认要求。用户没有提出时，不要主动把现有的空值显示（`-`、空白等）改成 0；不确定页面要哪种显示时先问。

同类指标的边界规则必须保持一致：发现现有度量的写法与本节不一致时，要指出来并统一，或向用户确认，不要默默保留旧规则。

### 7.1 比率类对比指标（vs LP / vs LY / YoY 等，本期 ÷ 基期 − 1）

所有比率类对比指标都用同一段写法，不按指标（金额、数量、库存等）单独约定：

```dax
IF(
    ISBLANK(__Last) || __Last = 0,
    BLANK(),
    IF(
        ISBLANK(__This) || __This = 0,
        -1,
        DIVIDE(__This, __Last) - 1
    )
)
```

| 基期 | 本期 | 返回值 | Display 显示 |
|------|------|--------|--------------|
| 0 或空 | 任意 | BLANK | 0% |
| 有值 | 0 或空 | -1 | -100% |
| 有值 | 有值 | 本期 ÷ 基期 − 1 | 按格式 |

- 不要把"本期为空则返回 BLANK"写成前置条件，本期为空、基期有值时必须返回 -1。
- 基期用 `ISBLANK(…) || … = 0` 判断，不做除零保护以外的其他拦截。

### 7.2 差值类对比指标（本期占比 − 基期占比）

任一侧为空返回 BLANK，两侧都有值返回差值。

### 7.3 显示度量值的空值文本（页面要求空值显示 0 时）

- 数值层（Value / Base Value 度量）保持返回 BLANK，不补 0；补 0 只在显示度量值里做。
- 空值时直接输出该数据格式对应的固定文本，非空值才格式化。空值文本不跟着指标格式走：`currency` → 币种符号 & "0"，百分比格式（`percent_0dp` / `percent_1dp` 等）→ "0%"，`integer` → "0"，`integer_bp` → "0bp"，未识别的格式 → "0"。
- 不要写 `FORMAT(COALESCE(__Value, 0), __Format)`：空值会跟着指标格式走，格式是一位小数时空值显示 "0.0%"，和计算得到的 0 无法区分。空值固定显示 "0%" 后，计算得到的 0 显示 "0.0%"，两者可以区分。
- 空值显示 "-" 的写法以 `//` 注释保留在 RETURN 中，两套写法只启用一套：

```dax
VAR __RawValue = [Cell Value]
VAR __IsEmpty = ISBLANK(__RawValue)
VAR __Text = ...                                   // 按 Metric_Format 格式化

RETURN
    // 方案一（启用）：空值按格式显示固定的 0 文本
    IF(
        __IsEmpty,
        SWITCH(__Format, "currency", __CurrencySymbol & "0", "percent_0dp", "0%", "integer", "0", "0"),
        __SignedText
    )
    // 方案二（停用）：空值显示 "-"
    // IF(__IsEmpty, "-", __SignedText)
```

- 行是否显示由行过滤度量值（Row IsVisible）控制，不依赖矩阵的全空行自动隐藏。

### 7.4 极小负值补负号

负数四舍五入后为 0 时 FORMAT 不输出负号，统一在文本前补负号：

```dax
VAR __SignedText =
    IF(
        ISNUMBER(__RawValue) && __RawValue < 0 && NOT CONTAINSSTRING(__Text, "-"),
        "-" & __Text,
        __Text
    )
```

### 7.5 交付前核对

每次都核对：

- [ ] 每个 vs LP / vs LY / YoY 比率指标都按 7.1 写，没有"本期为空返回 BLANK"的前置条件
- [ ] 差值类指标按 7.2 写
- [ ] 边界规则有变化时，列维度表的 Metric_Format、测试 SQL 的 NULL 语义、方案文档和变更日志已同步

页面要求空值显示 0 时再核对：

- [ ] 数值层不补 0，显示度量值空值时输出固定的 0 文本，没有用 `COALESCE` 后再套指标格式
- [ ] 显示度量值包含极小负值补负号
- [ ] "-" 写法以注释保留，只启用一套
