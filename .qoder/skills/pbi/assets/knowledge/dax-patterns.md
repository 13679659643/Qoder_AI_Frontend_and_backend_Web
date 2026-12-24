# DAX 常用模式库

> 经过验证的高质量 DAX 模式，可直接复用。每个模式包含：场景、代码、解释、性能说明。

## 1. Running Total（累计求和）

### 场景
按日期维度展示从期初到当前日期的累计值。

### 代码
```dax
Running Total = 
    VAR __LastDate = MAX('Date'[Date])
    RETURN
        CALCULATE(
            [Total Sales],
            'Date'[Date] <= __LastDate,
            ALL('Date')
        )
```

### 解释
- 使用 ALL('Date') 移除日期表上的所有筛选器
- 再用 <= __LastDate 重新应用从最早日期到当前日期的筛选
- VAR 缓存当前上下文的最大日期，避免重复计算

### 性能说明
🟢 性能良好，适合大多数场景。

---

## 2. 同比 / 环比（YoY / MoM）

### 场景
计算同比增长率和环比增长率。

### 代码
```dax
// 同比增长率
YoY Growth % = 
    VAR __CurrentValue = [Total Sales]
    VAR __PriorYearValue = 
        CALCULATE(
            [Total Sales],
            SAMEPERIODLASTYEAR('Date'[Date])
        )
    RETURN
        IF(
            NOT ISBLANK(__PriorYearValue) && __PriorYearValue <> 0,
            DIVIDE(__CurrentValue - __PriorYearValue, __PriorYearValue),
            BLANK()
        )

// 环比增长率
MoM Growth % = 
    VAR __CurrentValue = [Total Sales]
    VAR __PriorMonthValue = 
        CALCULATE(
            [Total Sales],
            DATEADD('Date'[Date], -1, MONTH)
        )
    RETURN
        IF(
            NOT ISBLANK(__PriorMonthValue) && __PriorMonthValue <> 0,
            DIVIDE(__CurrentValue - __PriorMonthValue, __PriorMonthValue),
            BLANK()
        )
```

### 解释
- SAMEPERIODLASTYEAR 返回上一年同期日期集
- DATEADD 将日期平移指定数量的时间单位
- 必须处理前期值为空或零的情况，避免除零错误

### 性能说明
🟢 时间智能函数经过引擎优化，性能良好。前提是日期表已正确标记。

---

## 3. 动态 Top N

### 场景
根据用户选择的 N 值，动态展示排名前 N 的项目，并将其余项目归为"其他"。

### 代码
```dax
// 假设有一个 What-If 参数 'Top N Value'[Top N Value]
Is Top N = 
    VAR __SelectedN = SELECTEDVALUE('Top N Value'[Top N Value], 10)
    VAR __CurrentProduct = SELECTEDVALUE('Product'[ProductName])
    VAR __RankTable = 
        ADDCOLUMNS(
            VALUES('Product'[ProductName]),
            "@Sales", [Total Sales]
        )
    VAR __Rank = 
        RANKX(__RankTable, [@Sales],, DESC, Dense)
    RETURN
        IF(__Rank <= __SelectedN, 1, 0)
```

### 性能说明
🟡 中等开销。RANKX 在大型维度表上需注意性能，建议维度基数 < 10,000。

---

## 4. ABC 分析（帕累托分析）

### 场景
将产品/客户按贡献度分为 A/B/C 三类（如 A 类贡献 80% 营收）。

### 代码
```dax
ABC Category = 
    VAR __CurrentSales = [Total Sales]
    VAR __AllSales = 
        CALCULATE([Total Sales], ALL('Product'))
    VAR __CumulativePct = 
        DIVIDE(
            CALCULATE(
                [Total Sales],
                FILTER(
                    ALL('Product'),
                    [Total Sales] >= __CurrentSales
                )
            ),
            __AllSales
        )
    RETURN
        SWITCH(
            TRUE(),
            __CumulativePct <= 0.8, "A",
            __CumulativePct <= 0.95, "B",
            "C"
        )
```

### 性能说明
🟡 中等开销。嵌套 CALCULATE + FILTER 在大型数据集上可能较慢，考虑预计算为计算列。

---

## 5. 移动平均（Moving Average）

### 场景
计算 N 天/月的移动平均值，平滑趋势线。

### 代码
```dax
Moving Average 3M = 
    VAR __Period = 3
    VAR __LastDate = MAX('Date'[Date])
    VAR __DateRange = 
        DATESINPERIOD(
            'Date'[Date],
            __LastDate,
            -__Period,
            MONTH
        )
    RETURN
        CALCULATE(
            AVERAGEX(
                VALUES('Date'[YearMonth]),
                [Total Sales]
            ),
            __DateRange
        )
```

### 性能说明
🟢 性能良好。DATESINPERIOD 是优化过的时间智能函数。

---

## 6. 半加性度量值（Semi-Additive Measures）

### 场景
库存、余额等快照数据，不能跨时间直接求和，需取最后一天的值。

### 代码
```dax
Closing Balance = 
    CALCULATE(
        [Balance Amount],
        LASTDATE('Date'[Date])
    )

// 或者处理非连续日期的场景
Closing Balance Safe = 
    VAR __LastDateWithData = 
        CALCULATE(
            MAX('Date'[Date]),
            REMOVEFILTERS('Date'),
            VALUES('Date'[YearMonth])  // 保留月份筛选
        )
    RETURN
        CALCULATE(
            [Balance Amount],
            'Date'[Date] = __LastDateWithData
        )
```

### 性能说明
🟢 性能良好。LASTDATE 是高效的标量函数。

---

## 7. 空值与极小负值的显示（格式字符串优先，显示度量值为拓展）

### 场景

表格和矩阵里空值显示为 `-` 或按 0 显示，并且负数四舍五入后等于 0 时仍然显示负号。

单段格式（如 `#,##0%`）先按小数位数四舍五入，四舍五入后等于 0 的负数不再输出负号。例如 -0.0001 用 `#,##0%` 显示为 `0%`（实测结论，官方文档没有说明这一行为）。

### 优先方案

空值和极小负值的显示优先用格式字符串解决：单段格式增加小数位数、三段格式 `#,##0%;-#,##0%;0%`、动态格式字符串 `0.0%;-0.0%;"-"`。方案对照见 display-format-tips.md 第 1 到 3 节。这些方案数值始终保持数字，可以直接排序。

### 拓展：显示度量值补负号

需要带符号展示（如 `$100`）本来就写了显示度量值，或者格式字符串不方便修改时，在显示度量值里补负号。

### 代码

```dax
// ========================================
// 度量值: XXX Display
// 用途: 空值显示 "-"，非空值按指定格式显示，四舍五入后为 0 的负数补上负号
// 依赖: [XXX Value]
// ========================================
XXX Display = 
// ── 换成对应的数值度量值 ──
    VAR __Value = [XXX Value]
// ── 换成对应的显示格式 ──
    VAR __Format = "#,##0%"
    VAR __Text = FORMAT(__Value, __Format)
    RETURN
        IF(
            ISBLANK(__Value),
            "-",
            IF(
                // 负数四舍五入后为 0 时 FORMAT 不输出负号，这里补上
                __Value < 0 && NOT CONTAINSSTRING(__Text, "-"),
                "-" & __Text,
                __Text
            )
        )
```

### 解释

- 数值层保持数值：Value 度量值始终返回数字，排序、行过滤、颜色度量值都引用它；Display 度量值只负责单元格显示什么。
- DAX 的度量值不能把另一个度量值当作参数，所以每个指标的显示度量值各写一个，只改 `__Value` 和 `__Format` 两个变量。
- 补负号的判断用 `CONTAINSSTRING` 检查格式化结果里有没有 `-`，没有写死成 `0%`，换成其他数字格式同样适用。
- 正的极小值（如 0.000013578）和真正的 0 用同一种格式显示相同，无法区分；要区分只能增加小数位数。

### 排序注意

- Display 度量值经过 `FORMAT` 后全部是文本，不能直接按这一列排序（会变成文本排序，如 111 排在 66 前面）。需要排序时，把 Value 度量值也放进表格并按它排序，列宽拖到 0 隐藏。
- 实测（Label & Division Table，降序）数值列里空值的行排在 0 的后面、负数的前面，并不排在最后。需要调整位置时，在排序度量值里给空值指定一个排序用的数值，例如 `IF ( ISBLANK ( __Value ), -100, __Value )`，`-100` 取一个比所有实际值都小的数。
- 视觉对象上挂了"空值变横杠"计算组时，其他度量值内部引用的度量值也会被改写成文本 `-`，行过滤度量值比较之前要先用 `ISNUMBER` 判断，并且行过滤度量值自身只返回 1 或 0。

### 验证

补负号的写法尚未在模型中验证，使用前先用几组测试值核对显示结果。例如 -0.000013578、-0.08、0、0.000013578 用 `#,##0%` 应依次显示 `-0%`、`-8%`、`0%`、`0%`。

```dax
EVALUATE
GENERATE(
    DATATABLE("v", DOUBLE, {{-0.000013578}, {-0.08}, {0}, {0.000013578}}),
    VAR __Text = FORMAT([v], "#,##0%")
    RETURN ROW("显示", IF([v] < 0 && NOT CONTAINSSTRING(__Text, "-"), "-" & __Text, __Text))
)
```

### 性能说明

性能良好。只做一次格式化和一次文本判断，没有额外的迭代或上下文转换。
