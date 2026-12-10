createOrReplace

	table A_资源库
		lineageTag: 0637e139-f368-41a6-aa86-d3919eff4db8

		measure 当前登录用户名 = ```
				
				// &""作用: 将结果显式转换为文本类型,否则没有返回值的时候，函数返回空白。
				VAR u = CALCULATE(
				    MAX('A_页面权限'[用户名]),
				    'A_页面权限'[账号]=USERNAME() 
				)
				VAR e = CALCULATE(
				    MAX('A_页面权限'[用户名]),
				    'A_页面权限'[邮箱]=USERNAME() 
				)
				RETURN  IF(ISBLANK(u),e,u)
				```
			displayFolder: 权限设计
			lineageTag: 1c84f391-c1e2-44b6-a1e1-ab836046e959

		measure 账号 = USERNAME()
			displayFolder: 权限设计
			lineageTag: 98906d1d-e557-4274-91d4-a5ba26073788

		measure 计算表 = ```
				
				/*D_Dynamic_Store_Filter_Enhanced：计算表
				不改变模型的DAX动态计算表方案:使用维度和事实表结合（推荐）：计算表和计算列是静态的，所以没实现*/
				/*功能：创建完整的动态店铺筛选表说明：结合维度表和事实表，提供完整信息特点：包含所有维度信息，支持筛选逻辑*/
				// VAR SelectedPlatforms = 
				//     // 获取当前选中的平台（如果有）
				//     CALCULATETABLE(
				//         VALUES(D_Platform_Dim[platform_code]),  // 从平台维度获取选中值
				//         ALLSELECTED(D_Platform_Dim)              // 保持当前筛选上下文
				//     )
				// VAR HasPlatformFilter = 
				//     // 检查是否有平台筛选
				//     ISFILTERED(D_Platform_Dim[platform_code]) || 
				//     ISFILTERED(D_Platform_Dim[platform_name])
				// RETURN 
				1
				// ADDCOLUMNS(
				//     // 基础数据：店铺维度表的所有记录
				//     D_StoreName_Dim,
				    
				//     // 是否可见的逻辑
				//     "Is_Visible",
				//     SWITCH(
				//         TRUE(),
				//         // 情况1：没有平台筛选，显示所有店铺
				//         NOT HasPlatformFilter, TRUE(),
				        
				//         // 情况2：有平台筛选，检查店铺是否属于选中的平台
				//         HASONEVALUE(D_StoreName_Dim[platform_code]),
				//             CONTAINSROW(SelectedPlatforms, D_StoreName_Dim[platform_code]),
				        
				//         // 情况3：多个平台被选中
				//         COUNTROWS(SelectedPlatforms) > 0,
				//             CONTAINSROW(SelectedPlatforms, D_StoreName_Dim[platform_code]),
				        
				//         // 默认情况
				//         TRUE()
				//     ),
				    
				//     // 店铺平台名称（用于显示）
				//     "Platform_Name_Display",
				//     LOOKUPVALUE(
				//         D_Platform_Dim[platform_name],
				//         D_Platform_Dim[platform_code],
				//         D_StoreName_Dim[platform_code]
				//     )
				// )
				```
			formatString: 0
			displayFolder: 开发复用\模型相关
			lineageTag: 9a12d9fe-d033-4a4f-b029-ad55db615c42

		measure 1、判断当前店铺是否属于选中的平台 = ```
				
				/*
				/*
				1、IsShopVisible:
				基础度量：判断当前店铺是否属于选中的平台
				度量名称：IsShopVisible
				功能：判断店铺在当前筛选上下文中是否应该显示
				返回：1（显示）或0（隐藏）
				*/
				// 步骤1：获取用户当前选择的平台ID列表
				// VALUES函数返回当前筛选上下文中可见的平台ID
				VAR SelectedPlatforms = VALUES(Slicer_Platform_Selection[Platform_ID])
				
				// 步骤2：获取当前行的店铺所属平台ID
				// SELECTEDVALUE函数返回当前行上下文中的店铺PlatformID
				// 注意：这个度量值通常在店铺维度表的行上下文中被计算
				VAR CurrentShopPlatform = SELECTEDVALUE(Slicer_Store_Name[Platform_ID])
				
				// 步骤3：计算是否可见的逻辑
				// 如果用户通过平台切片器进行了筛选
				VAR IsVisible = 
				    IF(
				        ISFILTERED(Slicer_Platform_Selection[Platform_ID]),  // 检查平台ID字段是否被筛选
				        // 如果筛选了，检查当前店铺的平台是否在已选平台中
				        CurrentShopPlatform IN SelectedPlatforms,  // 使用IN操作符检查成员关系
				        TRUE  // 如果没有筛选，则显示所有店铺
				    )
				
				// 步骤4：返回结果
				// 将布尔值转换为1/0，便于后续筛选
				RETURN
				    IF(ISVisible, 1, 0)
				    */
				```
			formatString: 0
			displayFolder: 开发复用\筛选相关
			lineageTag: 530428ae-2f9f-4dc1-ad00-aee17470a710

		measure 2、判断店铺是否应该出现在店铺切片器中 =
				
				/*
				/*
				2、ShowInShopSlicer:
				度量名称：ShowInShopSlicer
				功能：判断店铺是否应该出现在店铺切片器中
				与IsShopVisible功能类似，但更具体地用于切片器筛选
				返回：1（应该显示在切片器）或0（不应该显示）
				*/
				// 步骤1：获取用户当前选择的平台ID列表
				// VALUES返回当前筛选上下文中的平台ID
				VAR SelectedPlatforms = VALUES(Slicer_Platform_Selection[Platform_ID])
				
				// 步骤2：获取当前评估的店铺所属的平台ID
				// 当在店铺切片器的上下文中，这个度量值会为每个店铺行进行计算
				VAR CurrentShopPlatform = SELECTEDVALUE(Slicer_Store_Name[Platform_ID])
				
				// 步骤3：返回筛选逻辑
				RETURN
				    IF(
				        // 条件A：检查用户是否选择了平台
				        ISFILTERED(Slicer_Platform_Selection[Platform_ID]),  // 平台ID字段是否被筛选？
				        // 如果选择了平台（条件A为真）：
				        IF(
				            // 条件B：当前店铺的平台是否在用户选择的平台中
				            CurrentShopPlatform IN SelectedPlatforms,
				            1,  // 是：店铺应该出现在切片器中
				            0   // 否：店铺不应该出现在切片器中
				        ),
				        // 如果没有选择平台（条件A为假）：
				        1  // 显示所有店铺
				    )
				
				// 这个度量的逻辑流程：
				// 1. 用户是否选择了平台？ → 是 → 当前店铺的平台是否在已选平台中？ → 是 → 返回1
				// 2. 用户是否选择了平台？ → 是 → 当前店铺的平台是否在已选平台中？ → 否 → 返回0
				// 3. 用户是否选择了平台？ → 否 → 直接返回1
				*/
			formatString: 0
			displayFolder: 开发复用\筛选相关
			lineageTag: c61e4f5f-d6bb-4d0d-b5fe-9f00627ed0d3

		measure 获取当前选中的时间周期，筛选器的值 = ```
				
				/*
				/*Selected_Time_Period： 
				示例：获取当前选中的时间周期，筛选器的值
				*/
				/*
				功能：获取用户当前选择的时间周期代码
				用途：在动态计算度量值中判断使用哪个时间周期逻辑
				*/
				VAR SelectedCode = SELECTEDVALUE(Slicer_Time_Frame[TimeFrame_ID])
				/*
				SELECTEDVALUE 函数：返回指定列在当前筛选上下文中唯一的值
				- 如果当前筛选上下文中 Time_Code 列有且只有一个值，返回该值
				- 如果有多个值或没有值，返回空白
				- 第二个参数可设置默认值，这里省略，因为 Time_Dim 表中已有默认选项
				*/
				RETURN
				IF(
				    ISBLANK(SelectedCode),
				    "WTD",  // 如果没有选择，使用默认值
				    SelectedCode
				)
				*/
				```
			formatString: 0
			displayFolder: 开发复用\筛选相关
			lineageTag: 95a7ec7b-5d11-45ab-b2f7-e41e6d1f5a07

		measure 3、优化_当前店铺平台是否在已选平台中_CONTAINS =
				
				/*
				VAR SelectedPlatforms = VALUES(Slicer_Platform_Selection[Platform_ID])
				/*
				3、IsShopVisible_Optimized:
				度量名称：IsShopVisible_Optimized
				功能：IsShopVisible的优化版本，减少计算量
				返回：1（显示）或0（隐藏）
				步骤1：获取当前筛选上下文中的平台ID
				这是一个平台ID的列表（可能包含0个、1个或多个值）
				*/
				// 步骤2：判断并返回
				RETURN
				    IF(
				        // 条件A：检查平台是否被筛选
				        ISFILTERED(Slicer_Platform_Selection[Platform_ID]),
				        // 如果筛选了平台：
				        IF(
				            // 条件B：使用CONTAINS函数检查当前店铺平台是否在已选平台中
				            // CONTAINS(表, 表[列], 值) → 检查表中是否包含指定的值
				            // SELECTEDVALUE(Slicer_Store_Name[Platform_ID])返回当前店铺的平台ID
				            CONTAINS(
				                SelectedPlatforms,      // 要搜索的表
				                [Platform_ID],            // 表中的列（平台ID列）
				                SELECTEDVALUE(Slicer_Store_Name[Platform_ID])  // 要查找的值
				            ),
				            1,  // 找到了：店铺应该显示
				            0   // 没找到：店铺不应该显示
				        ),
				        // 如果没筛选平台：
				        1  // 显示所有店铺
				    )
				
				// 为什么这是优化版本？
				// 1. 使用CONTAINS代替IN操作符：
				//    - IN操作符会生成一个OR条件的列表，当已选平台很多时效率低
				//    - CONTAINS是专门的查找函数，在处理大数据集时更高效
				// 2. 减少了中间变量：
				//    - 不创建CurrentShopPlatform变量
				//    - 直接在CONTAINS中使用SELECTEDVALUE
				// 3. 逻辑更简洁：
				//    - 去掉了IsVisible中间变量
				//    - 直接返回IF结果
				
				// 性能对比：
				// 原始版本：需要先获取CurrentShopPlatform，然后用IN比较
				// 优化版本：直接使用CONTAINS在表中查找
				// 在大数据集中，优化版本通常执行更快
				*/
			formatString: 0
			displayFolder: 开发复用\筛选相关
			lineageTag: f23416d1-8a3a-47d5-96a0-b2933faf0621

		measure 判断筛选器是否已选择值 = ```
				
				/*
				/*Dynamic_Store_Filter_Enhanced：判断筛选器是否已选择值*/
				/*功能：创建完整的动态店铺筛选表说明：结合维度表和事实表，提供完整信息特点：包含所有维度信息，支持筛选逻辑*/
				VAR SelectedPlatforms = 
				    // 获取当前选中的平台（如果有）
				    CALCULATETABLE(
				        VALUES(Slicer_Platform_Selection[Platform_ID]),  // 从平台维度获取选中值
				        ALLSELECTED(Slicer_Platform_Selection)              // 保持当前筛选上下文
				    )
				VAR HasPlatformFilter = 
				    // 检查是否有平台筛选
				    ISFILTERED(Slicer_Platform_Selection[Platform_ID]) || 
				    ISFILTERED(Slicer_Platform_Selection[Platform_Label]) 
				    RETURN HasPlatformFilter
				    */
				```
			formatString: 0
			displayFolder: 开发复用\筛选相关
			lineageTag: 6e62807a-4bc2-4c7f-bb97-18e6387e861b

		measure 筛选器影响图表 = ```
				
				/*
				/*Dynamic_Store_List:筛选器影响图表
				不改变模型的DAX动态计算表方案:使用DAX创建动态筛选逻辑（度量值方式）*/
				/*
				功能：动态店铺筛选度量值
				说明：根据平台选择动态筛选店铺
				返回：店铺名称列表，可用于切片器
				*/
				VAR SelectedPlatforms = 
				    // 获取选中的平台代码
				    CALCULATETABLE(
				        VALUES(Slicer_Platform_Selection[Platform_ID]),
				        ALLSELECTED(Slicer_Platform_Selection)
				    )
				RETURN
				IF(
				    // 如果没有平台被选中，返回所有店铺
				    ISEMPTY(SelectedPlatforms),
				    VALUES(Slicer_Store_Name[Store_ID]),
				    
				    // 如果有平台被选中，返回对应平台的店铺
				    CALCULATETABLE(
				        VALUES(Slicer_Store_Name[Store_ID]),
				        FILTER(
				            Slicer_Store_Name,
				            Slicer_Store_Name[Platform_ID] IN SelectedPlatforms
				        )
				    )
				)
				*/
				```
			formatString: 0
			displayFolder: 开发复用\筛选相关
			lineageTag: 14af33e1-112c-4e2a-990a-014d6de14992

		measure 获取筛选值，动态计算指标 =
				
				/*Dynamic_Metric_Value:
				1、依赖D_Metrics_Dim表中的metric_id字段作为指标选择器
				2、依赖'D_DCom - Sales & KPIs'表中的平台、店铺、日期字段作为筛选上下文
				3、使用REMOVEFILTERS(D_Metrics_Dim)确保指标维度筛选不影响计算结果
				4、当前仅支持核心销售指标，需按业务需求扩展SWITCH分支
				5、该度量值适合在矩阵、卡片图等可视化元素中使用
				*/
				
				/*
				// 步骤1：获取用户当前选择的筛选器值
				VAR SelectedMetric =
				    SELECTEDVALUE ( D_Metrics_Dim[metric_id] ) -- 用户选择的指标ID
				VAR SelectedPlatform =
				    SELECTEDVALUE ( 'D_DCom - Sales & KPIs'[platform] ) -- 用户选择的电商平台
				VAR SelectedStore =
				    SELECTEDVALUE ( 'D_DCom - Sales & KPIs'[store] ) -- 用户选择的店铺
				VAR SelectedDate =
				    SELECTEDVALUE ( 'D_DCom - Sales & KPIs'[start_date] ) -- 用户选择的起始日期
				// 步骤2：根据用户选择的指标，使用SWITCH函数返回对应的计算结果
				RETURN
				    SWITCH (
				        TRUE (),
				        -- SWITCH(TRUE())模式，按条件顺序匹配
				        // 分支1：计算DCom销售额
				        SelectedMetric = "SLS_DCom",
				            CALCULATE (
				                SUM ( 'D_DCom - Sales & KPIs'[SLS DCom] ),
				                -- 对DCom销售额字段求和
				                REMOVEFILTERS ( D_Metrics_Dim ) -- 移除指标维度筛选，避免循环依赖
				            ),
				        // 分支2：计算DCom销售额同比目标达成率
				        SelectedMetric = "SLS_DCom_vs_LY",
				            CALCULATE (
				                AVERAGE ( 'D_DCom - Sales & KPIs'[SLS DCom Tar Ach%] ),
				                -- 计算目标达成率的平均值
				                REMOVEFILTERS ( D_Metrics_Dim ) -- 移除指标维度筛选
				            ),
				        // 默认分支：当指标ID不匹配任何条件时返回空白
				        BLANK ()
				    )
				    */
			formatString: 0
			displayFolder: 开发复用\图表相关
			lineageTag: 33b6de11-e45b-4894-96fa-b705745db331

		measure 拼接百分比的值 = ```
				
				VAR MaxValue = MAX('A_Measure'[sort_order])
				RETURN
				SWITCH(
				    TRUE(),
				    MaxValue > 0, "+" & FORMAT(MaxValue * 100, "0.00") & "%",
				    MaxValue < 0, FORMAT(MaxValue * 100, "0.00") & "%",  // 负数自带负号
				    MaxValue = 0, "0%",
				    BLANK()
				)
				// TAR ACH%（SLS Ach%） = 
				// VAR MaxValue = MAX('A_Measure'[sort_order])
				// RETURN
				// IF(
				//     MaxValue > 0, 
				//     "+" & FORMAT(MaxValue * 100, "0.00") & "%",
				//     IF(
				//         MaxValue < 0,
				//         FORMAT(MaxValue * 100, "0.00") & "%",  // 负数自带负号，不需要加"-"
				//         "0%"
				//     )
				// )
				```
			displayFolder: 开发复用\图表相关
			lineageTag: 188aa906-d2e7-4975-879f-64d60430757d

		measure 拼接bp的值 = ```
				
				VAR MaxValue = MAX('A_Measure'[sort_order])
				VAR BasePoints = MaxValue * 100
				RETURN
				SWITCH(
				    TRUE(),
				    MaxValue > 0, "+" & FORMAT(BasePoints, "0") & "bp",
				    MaxValue < 0, FORMAT(BasePoints, "0") & "bp",  // 负数自带负号
				    MaxValue = 0, "0bp",
				    BLANK()
				)
				
				// Cost vs SLS ACH% = 
				// VAR MaxValue = MAX('A_Measure'[sort_order])
				// VAR BasePoints = MaxValue * 100
				// RETURN
				// IF(
				//     MaxValue > 0, 
				//     "+" & FORMAT(BasePoints, "0.00") & "bp",
				//     IF(
				//         MaxValue < 0,
				//         FORMAT(BasePoints, "0.00") & "bp",  // 负数自带负号
				//         "0bp"
				//     )
				// )
				```
			displayFolder: 开发复用\图表相关
			lineageTag: a65763f7-2520-4af0-9b8d-4a6b8734da57

		measure 拼接pts的值 =
				
				VAR MaxValue = MAX('A_Measure'[sort_order])
				RETURN
				SWITCH(
				    TRUE(),
				    MaxValue > 0, "+" & FORMAT(MaxValue, "0.00") & "pts",
				    // MaxValue > 0, FORMAT(MaxValue, "0.00") & "pts", // 正数没有符号
				    MaxValue < 0, FORMAT(MaxValue, "0.00") & "pts",  // 负数自带负号
				    MaxValue = 0, "0pts",
				    BLANK()
				)
			displayFolder: 开发复用\图表相关
			lineageTag: ec20462b-bf76-4fcb-b60a-c8fa44add538

		measure 条件格式里设置颜色 = ```
				
				 // 此为视图层，最好直接引用模型的的度量
				VAR MaxValue = MAX('A_Measure'[sort_order])
				RETURN
				if(MaxValue>0,"green",IF(MaxValue<0,"red","yellow"))
				
				/*
				ATV vs LY_2_Color = 
				VAR _Value = MAX('A_Measure'[sort_order])
				RETURN
				SWITCH(
				    TRUE(),
				    _Value = 0, "#E1C233",  -- 等于0：黄色
				    _Value > 0, "#1A9018",  -- 大于0：深绿色
				    _Value < 0, "#D64550",  -- 小于0：红色
				    BLANK()  -- 其他情况
				)
				*/
				```
			displayFolder: 开发复用\图表相关
			lineageTag: c06563fb-bab6-48ff-bf54-4443137b6bd9

		measure 无关系的情况下，直接获取筛选器的值去计算指标 = ```
				
				-- 不建立关联，通过DAX处理筛选
				/*
				功能：动态销售额度量值
				说明：结合平台筛选和动态店铺筛选
				特点：不依赖物理关系，通过DAX传递筛选
				*/
				
				/*
				VAR SelectedPlatforms = VALUES(D_Platform_Dim[platform_id])
				VAR SelectedStores = 
				    CALCULATETABLE(
				        VALUES(D_StoreName_Dim[store_id]),
				        ALLSELECTED(D_StoreName_Dim)
				    )
				RETURN
				CALCULATE(
				    1,  // 您的销售额度量值
				    FILTER(
				        'D_DCom - Sales & KPIs',
				        'D_DCom - Sales & KPIs'[platform] IN SelectedPlatforms &&
				        'D_DCom - Sales & KPIs'[store] IN SelectedStores
				    )
				)
				*/
				```
			formatString: 0
			displayFolder: 开发复用\图表相关
			lineageTag: 1e005089-a627-4aea-a576-23911f60c789

		measure 图标库显示_↑●↓ =
				
				VAR a = MAX('A_Measure'[sort_order])*1000
				RETURN
				
				SWITCH(
				    TRUE(),
				    a > 0, "↑ " & FORMAT(ABS(a), "0.0") & "pts",
				    a < 0, "↓ " & FORMAT(ABS(a), "0.0") & "pts",
				    "● " & FORMAT(a, "0.0") & "pts"
				)
				// ""▲ "这种常用图像都列举出来。包括不仅..."点击查看元宝的回答
				// "▲ 0%;▼ -0%; - " "🡽;🡾; - "
				// https://yb.tencent.com/s/SC3o3SOBv7iL
			displayFolder: 开发复用\字符相关
			lineageTag: a127911d-14d3-4070-b20c-a9d525720d08

		measure 带正负号的百分比并保留两位小数 =
				
				"+#,##0.00%;-#,##0.00%;0.00%"
				/*
				注意事项：
				1、如果数值已经乘以100，使用0.00而不是#,##0.00
				2、如果需要千分位分隔符，可以简化为+0.00%;-0.00%;0.00%
				3、如果零值不显示，可以将第三部分改为""，如：+0.00%;-0.00%;""
				关键区别：
				1、#,##0.00：有千分位分隔符，适合大数值（如：1,234.56）
				2、0.00：无千分位分隔符，适合常规数值（如：1234.56）
				*/
			displayFolder: 开发复用\值格式
			lineageTag: ab46e1a6-63f0-4f4a-b5f9-413d5e5d868b

		measure 值÷1000，只有-号没有+的K格式化方案 =
				
				"#,##0'K';-#,##0'K';0'K'"
				/*
				在 Power BI 的自定义格式字符串中，逗号（,）仅当其位于数字部分格式的末尾时，才起到“缩放”（除以1000）的作用。如果逗号后面紧跟着文本（如 "K"），它将被视为一个普通的千分位分隔符和文本字符，而不会触发除法运算。错误示例："+#,##0.0,'K';-#,##0.0,'K';0.0'K'"
				*/
			displayFolder: 开发复用\值格式
			lineageTag: d1631fdc-a8da-47d4-a7cb-ebb579e103c4

		measure '值×100，带正负bp (基点)' =
				
				"+#,##0.00'bp';-#,##0.00'bp';0.00'bp'"
			displayFolder: 开发复用\值格式
			lineageTag: d130a2b8-c738-4f2b-a058-e73eff34c4a3

		measure '值×100，带正负pts (点)' =
				
				"+#,##0.00'pts';-#,##0.00'pts';0.00'pts'"
			displayFolder: 开发复用\值格式
			lineageTag: 5b9726d0-d2e9-4cae-b157-6a684188ef67

		measure 值的小数位0 = 0
			formatString: 0
			displayFolder: 开发复用\值格式
			lineageTag: 31004732-100a-43f5-ae63-fe8a0d850c99

		measure 值的小数位2 = 2
			formatString: 0
			displayFolder: 开发复用\值格式
			lineageTag: ab409b4a-be13-48a4-b43d-3b9298d1bd56

		measure 只带负号的百分比并保留两位小数 =
				
				"#,##0.00%;#,##0.00%;0.00%"
				/*
				注意事项：
				1、如果数值已经乘以100，使用0.00而不是#,##0.00
				2、如果需要千分位分隔符，可以简化为+0.00%;-0.00%;0.00%
				3、如果零值不显示，可以将第三部分改为""，如：+0.00%;-0.00%;""
				关键区别：
				1、#,##0.00：有千分位分隔符，适合大数值（如：1,234.56）
				2、0.00：无千分位分隔符，适合常规数值（如：1234.56）
				*/
			displayFolder: 开发复用\值格式
			lineageTag: edfdb4c8-8343-448a-95fa-912e853aeb0e

		measure 值的小数位1 = 1
			formatString: 0
			displayFolder: 开发复用\值格式
			lineageTag: 4ad4b03c-3db3-40b9-a157-250ef739ce21

		measure 构建指标维度 = ```
				
				/*
				VAR BaseMetrics = 
				    DATATABLE(
				        "metric_id", STRING,
				        "metric_name", STRING,
				        "metric_name_display", STRING,  // 显示名称
				        "metric_group", STRING,
				        "metric_subgroup", STRING,      // 子组
				        "is_percentage", INTEGER,       // 是否为百分比
				        "is_growth", INTEGER,           // 是否为增长指标
				        "has_plus_minus", INTEGER,      // 是否需要显示±号
				        "format_type", STRING,          // 格式化类型
				        "sort_order", INTEGER,
				        "is_visible", INTEGER,          // 是否默认显示
				        {
				            // ============================================
				            // 1. 核心销售指标
				            // ============================================
				            {"SLS_DCom", "SLS DCom", "SLS DCom", "销售业绩", "核心销售额", 0, 0, 0, "Number", 101, 1},
				            {"SLS_DCom_vs_LY", "SLS DCom vs LY", "同比", "销售业绩", "增长率", 1, 1, 1, "Percentage", 102, 1},
				            {"SLS_DCom_Tar_Ach", "SLS DCom Tar Ach%", "目标达成率", "销售业绩", "目标达成", 1, 0, 0, "Percentage", 103, 1},
				            
				            // ============================================
				            // 2. 需求销售指标
				            // ============================================
				            {"Demand_Sales", "Demand Sales", "需求销售额", "需求销售", "绝对值", 0, 0, 0, "Number", 201, 1},
				            {"Demand_Sales_vs_LY", "Demand Sales vs LY", "同比", "需求销售", "增长率", 1, 1, 1, "Percentage", 202, 1},
				            
				            // ============================================
				            // 3. 取消/退货指标
				            // ============================================
				            {"Cancel_Percent", "Cancel%", "取消率", "取消退货", "取消", 1, 0, 0, "Percentage", 301, 1},
				            {"Cancel_Percent_vs_LY", "Cancel% vs LY", "同比", "取消退货", "取消", 1, 1, 1, "Percentage", 302, 1},
				            {"Return_Percent", "Return%", "退货率", "取消退货", "退货", 1, 0, 0, "Percentage", 303, 1},
				            {"Return_Percent_vs_LY", "Return% vs LY", "同比", "取消退货", "退货", 1, 1, 1, "Percentage", 304, 1},
				            
				            // ============================================
				            // 4. 客单价相关指标
				            // ============================================
				            {"ATV", "ATV", "客单价", "客单价", "绝对值", 0, 0, 0, "Number", 401, 1},
				            {"ATV_vs_LY", "ATV vs LY", "同比", "客单价", "增长率", 1, 1, 1, "Percentage", 402, 1},
				            {"AUR", "AUR", "平均单价", "客单价", "绝对值", 0, 0, 0, "Number", 403, 1},
				            {"AUR_vs_LY", "AUR vs LY", "同比", "客单价", "增长率", 1, 1, 1, "Percentage", 404, 1},
				            {"UPT", "UPT", "单件数", "客单价", "绝对值", 0, 0, 0, "Number", 405, 1},
				            {"UPT_vs_LY", "UPT vs LY", "同比", "客单价", "增长率", 1, 1, 1, "Percentage", 406, 1},
				            
				            // ============================================
				            // 5. 流量指标
				            // ============================================
				            {"Traffic", "Traffic", "流量", "流量", "绝对值", 0, 0, 0, "Number", 501, 1},
				            {"Traffic_vs_LY", "Traffic vs LY", "同比", "流量", "增长率", 1, 1, 1, "Percentage", 502, 1},
				            
				            // ============================================
				            // 6. 转化指标
				            // ============================================
				            {"Conversion_Percent", "Conversion%", "转化率", "转化", "绝对值", 1, 0, 0, "Percentage", 601, 1},
				            {"Conversion_Percent_vs_LY", "Conversion% vs LY", "同比", "转化", "增长率", 1, 1, 1, "Percentage", 602, 1}
				        }
				    )
				
				RETURN
				BaseMetrics
				*/
				```
			formatString: 0
			displayFolder: 开发复用\模型相关
			lineageTag: 96bc2cc0-44f3-40a3-a421-95890d5b22b4

		measure SELECTCOLUMNS_从事实表中提取平台信息 = ```
				
				/*
				// 从事实表中提取平台信息
				DISTINCT(
				    SELECTCOLUMNS(
				        'D_DCom - Sales & KPIs',
				        "platform_id", 'D_DCom - Sales & KPIs'[platform],
				        "platform_name", 
				            SWITCH(
				                'D_DCom - Sales & KPIs'[platform],
				                "TM", "天猫",
				                "JD", "京东",
				                "DY", "抖音",
				                "RLE", "小红书",
				                "Total", "总计",
				                'D_DCom - Sales & KPIs'[platform]
				            ),
				        "platform_code", 'D_DCom - Sales & KPIs'[platform],
				        "platform_order",
				            SWITCH(
				                'D_DCom - Sales & KPIs'[platform],
				                "Total", 1,
				                "TM", 2,
				                "JD", 3,
				                "DY", 4,
				                "RLE", 5,
				                99
				            )
				    )
				)
				*/
				```
			formatString: 0
			displayFolder: 开发复用\常用函数
			lineageTag: 918f67af-1c13-4275-ab0d-d415a58b2fb2

		measure DATATABLE_时间周期维度表 = ```
				
				/*
				/*
				功能：创建一个时间周期维度表，用于报表中的时间周期筛选和分组
				用途：用户可以通过此表选择不同的时间分析周期（如日、周、月累计、年累计等）
				*/
				
				VAR TimeData = 
				    DATATABLE(
				        // 定义表的列结构
				        "Time_Code", STRING,       // 时间周期代码，用于程序内部标识
				        "Time_Name", STRING,       // 时间周期英文名称，用于技术标识
				        "Time_Name_Display", STRING, // 时间周期显示名称，用于报表界面显示
				        "Time_Type", STRING,       // 时间周期类型：基础周期/累计周期
				        "Time_Category", STRING,   // 时间周期类别，用于进一步分类
				        "Sort_Order", INTEGER,     // 排序顺序，控制报表中显示的顺序
				        "Is_Default", INTEGER,     // 是否默认选中：1-是，0-否
				        "Icon", STRING,           // 图标标识，可用于可视化显示
				        {
				            // 基础周期 - 表示固定的时间单位
				            {"DAILY", "Daily", "最近七天", "累计周期", "精确周期", 2, 0, "●"},
				            // 解释：DAILY 表示按天统计，是基础的精确时间周期
				            
				            // 累计周期 - 表示从周期开始到当前日期的累计
				            {"MTD", "Month-to-Date", "本月至今", "累计周期", "累计周期", 3, 0, "📈"},
				            // 解释：MTD 计算从当月第一天到当前日期的累计值
				            
				            {"QTD", "Quarter-to-Date", "本季至今", "累计周期", "累计周期", 4, 0, "📊"},
				            // 解释：QTD 计算从当季第一天到当前日期的累计值
				            
				            {"WTD", "Week-to-Date", "本周至今", "累计周期", "累计周期", 6, 1, "📅"},
				            // 解释：WTD 计算从本周第一天到当前日期的累计值，设为默认选项
				            
				            {"YTD", "Year-to-Date", "本年至今", "累计周期", "累计周期", 7, 0, "🎯"},
				            // 解释：YTD 计算从当年第一天到当前日期的累计值
				
				            {"DATE", "Date", "自定义日期", "基础周期", "精确周期", 99, 0, "📅"}
				            // 解释：DATE 允许用户自定义日期范围，提供最大灵活性
				        }
				    )
				
				RETURN
				TimeData
				*/
				```
			formatString: 0
			displayFolder: 开发复用\常用函数
			lineageTag: 1cdefb75-f9f4-40a8-b7f3-7060f2398619

		measure ADDCOLUMNS_创建品牌维度表 = ```
				
				/*
				/*
				功能：创建品牌维度表
				说明：从事实表提取唯一品牌值，建立标准化维度表
				注意：品牌包括主品牌、副品牌和产品线
				*/
				VAR BrandValues = 
				    DISTINCT(
				        SELECTCOLUMNS(
				            'M_Merch-Sales Mix by Label',
				            "Brand_Clean", 
				            TRIM(SUBSTITUTE('M_Merch-Sales Mix by Label'[Brand], " ", ""))
				        )
				    )
				RETURN
				ADDCOLUMNS(
				    BrandValues,
				    
				    // 主键：唯一标识符
				    "Brand_Key", RANKX(BrandValues, [Brand_Clean], , ASC, Dense),
				    
				    // 原始品牌代码
				    "Brand_Code", IF(ISBLANK([Brand_Clean]),"Unknown",[Brand_Clean]),
				    
				    // 品牌显示名称
				    "Brand_Name", 
				        SWITCH(
				            [Brand_Clean],
				            "RRL", "RRL",                     // RRL品牌
				            "Lauren", "Ralph Lauren",         // Ralph Lauren品牌
				            "Polo", "Polo",                   // Polo品牌
				            "CL", "Collection",               // Collection系列
				            "Overall", "Overall",             // 总计
				            BLANK(), "Unknown",
				            UPPER([Brand_Clean])                    // 其他品牌转为大写
				        ),
				    
				    // 品牌层级：标识品牌层级（主品牌、副品牌、产品线）
				    "Brand_Level",
				        SWITCH(
				            [Brand_Clean],
				            "RRL", "Sub-Brand",      // 副品牌
				            "Lauren", "Main-Brand",  // 主品牌
				            "Polo", "Main-Brand",    // 主品牌
				            "CL", "Collection",      // 系列
				            "Overall", "Total",      // 总计
				            "Brand"                  // 其他为普通品牌
				        ),
				    
				    // 品牌分组：将品牌归入业务组
				    "Brand_Group",
				        SWITCH(
				            [Brand_Clean],
				            "RRL", "Premium",        // 高端系列
				            "Lauren", "Premium",     // 高端系列
				            "Polo", "Core",          // 核心系列
				            "CL", "Collection",      // 精选系列
				            "Overall", "Overall",    // 总计
				            "Core"                   // 其他为核心品牌
				        ),
				    
				    // 排序顺序
				    "Sort_Order",
				        SWITCH(
				            [Brand_Clean],
				            "Overall", 1,            // 总计排第一
				            "RRL", 2,                // RRL
				            "Lauren", 3,             // Lauren
				            "Polo", 4,               // Polo
				            "CL", 5,                 // CL
				            99                       // 其他排在最后
				        )
				)
				*/
				```
			formatString: 0
			displayFolder: 开发复用\常用函数
			lineageTag: 9800be72-bc87-42ad-a730-7519b868ca08

		measure 顶部_深蓝色_#0c2340: =
				
				"#0c2340"
			displayFolder: 开发复用\颜色格式
			lineageTag: e730281b-a974-4a2c-9e16-19caebacc215

		measure 背景_纯白色_#ffffff: =
				
				"#ffffff"
			displayFolder: 开发复用\颜色格式
			lineageTag: 9c4f4f64-465e-4887-b615-17b0182270d6

		measure 书签背景_米白色_#f5f1ea: =
				
				"#f5f1ea"
			displayFolder: 开发复用\颜色格式
			lineageTag: ae976c2b-b275-4408-b00b-28c753442fe7

		measure 看板背景_浅灰色_#f0f0f0: =
				
				"#f0f0f0"
			displayFolder: 开发复用\颜色格式
			lineageTag: 6ff60e5e-1790-4119-925a-8b599fcb841a

		measure 筛选器文字_浅咖色_#be9f71: =
				
				"#be9f71"
			displayFolder: 开发复用\颜色格式
			lineageTag: fff91dd0-0b30-448e-8d16-869a6e954cc4

		measure 黄_亮黄色_#E1C233: =
				
				"#E1C233"
			displayFolder: 开发复用\颜色格式
			lineageTag: 5f8fdedb-2f54-4aab-a287-465c545cc6ab

		measure 红_玫瑰红_#D64550: =
				
				"#D64550"
			displayFolder: 开发复用\颜色格式
			lineageTag: 24d1e31a-4339-4c74-a122-64bc203ec261

		measure 绿_草绿色_#1A9018: =
				
				"#1A9018"
			displayFolder: 开发复用\颜色格式
			lineageTag: 11fb0ae0-7f04-4416-bc4b-4f2ea278b95a

		measure 条形图例1_中灰色_#bcbcbc: =
				
				"#bcbcbc"
			displayFolder: 开发复用\颜色格式
			lineageTag: 72089f60-ef6a-4675-8f43-48fb6fbfd9f3

		measure 条形图例2_深灰色_#8c8c8c: =
				
				"#8c8c8c"
			displayFolder: 开发复用\颜色格式
			lineageTag: 722db89c-6007-4e5d-ac9f-a8c0aa243efc

		measure 柱形图例_炭灰色_#808080: =
				
				"#808080"
			displayFolder: 开发复用\颜色格式
			lineageTag: 3b7055d1-758e-4977-8e83-7720cd28197b

		measure 卡片标题_暗灰色_#595959: =
				
				"#595959"
			displayFolder: 开发复用\颜色格式
			lineageTag: 72ee8cbb-24bf-4074-abc8-6784f9960651

		measure 饼图图例1_灰蓝色_#90a0c2: =
				
				"#90a0c2"
			displayFolder: 开发复用\颜色格式
			lineageTag: 3443b9b2-70bd-4f6f-988c-701fa4cc001b

		measure 饼图图例2_天蓝色_#6b9ad0: =
				
				"#6b9ad0"
			displayFolder: 开发复用\颜色格式
			lineageTag: 5299d1c3-febb-4b5f-8290-e4e9f418e79b

		measure 饼图图例3_海军蓝_#134885: =
				
				"#134885"
			displayFolder: 开发复用\颜色格式
			lineageTag: 2a29a52f-fe3f-40a2-893f-2abd8c30318a

		measure 饼图图例4_奶油色_#ffe8c6: =
				
				"#ffe8c6"
			displayFolder: 开发复用\颜色格式
			lineageTag: a9891e0d-f5e4-46da-b763-82c089b78a04

		measure 饼图图例5_石板灰_#4e5762: =
				
				"#4e5762"
			displayFolder: 开发复用\颜色格式
			lineageTag: 8226a3d0-98d3-4de7-bfaf-30ddf3fd44eb

		measure 饼图图例6_蜜桃色_#f3c279: =
				
				"#f3c279"
			displayFolder: 开发复用\颜色格式
			lineageTag: 8a35f1ab-6a0b-4c67-acf9-875e3d0e0cc1

		measure 饼图图例7_银灰色_#c4c4c4 =
				
				"#c4c4c4"
			displayFolder: 开发复用\颜色格式
			lineageTag: 6b63ea9c-da35-45a7-8b06-a62add5c27c8

		measure 表网格背景_象牙白_#f8f8f9: =
				
				"#f8f8f9"
			displayFolder: 开发复用\颜色格式
			lineageTag: ebf03531-7e4b-4275-a64e-39f11a3c5aa7

		measure 树形格子1_雾蓝色_#d8dee5: =
				
				"#d8dee5"
			displayFolder: 开发复用\颜色格式
			lineageTag: 3a136699-b894-471f-a902-29394f3bc9be

		measure 树形格子2_淡蓝色_#95afcf: =
				
				"#95afcf"
			displayFolder: 开发复用\颜色格式
			lineageTag: 6f237b6b-fc36-4cee-a6d0-f36aeb92f608

		measure 环形图嵌套_奶黄色_#ffe4bb = "#ffe4bb"
			displayFolder: 开发复用\颜色格式
			lineageTag: 3c2f8377-30aa-409b-b3b0-d7fe9d094ef2

		measure 今天日期 = ```
				TODAY()
				/*
				-- 1、TODAY() 返回的是包含时间部分的日期时间类型
				今天日期 = TODAY()  -- 实际值：2024-01-15 00:00:00
				-- 在字段格式中可用的自定义格式
				
				2、今天日期_文本 = FORMAT(TODAY(), "yyyy-MM-dd")
				-- 结果："2024-01-15"（文本）
				yyyy-MM-dd     -- 2024-01-15
				yyyy/MM/dd     -- 2024/01/15
				yyyy年M月d日   -- 2024年1月15日
				ddd, MMM d     -- Thu, Apr 16
				
				3、今天日期_纯日期 = 
				VAR a = TODAY()
				RETURN
				    DATE(YEAR(a), MONTH(a), DAY(a))
				-- 结果：2024-01-15（日期类型）
				*/
				```
			formatString: yyyy-mm-dd
			displayFolder: 日期和时间
			lineageTag: bdc72f97-8b97-4a95-9a36-fb1e1b8cd88b

			annotation PBI_FormatHint = {"isDateTimeCustom":true}

		measure 当前时间 =
				NOW()
				-- 获取当前日期和时间
			formatString: General Date
			displayFolder: 日期和时间
			lineageTag: 308ec99b-5f02-484b-adb1-c8cebb3eaf88

		measure UTC时间 =
				UTCNOW()
				-- 获取UTC时间（推荐用于跨时区）
				/*
				UTC时间（协调世界时）是全球统一的标准时间，不受时区或夏令时影响，以原子钟为基础精确计时
				
				-- 基于你的电脑系统时间
				本地日期 = TODAY()  -- 返回你电脑设置的日期
				本地时间 = NOW()    -- 返回你电脑设置的时间
				
				-- 基于Power BI服务所在数据中心的时钟
				服务日期 = TODAY()  -- 返回UTC时间（或数据中心本地时间）
				服务时间 = NOW()    -- 返回UTC时间（或数据中心本地时间）
				
				你的电脑（成都） → Power BI Desktop → 显示本地时间
				      ↓
				Power BI 服务（可能在美国、欧洲、亚洲数据中心） → 显示数据中心时间
				*/
			formatString: General Date
			displayFolder: 日期和时间
			lineageTag: 56ba98e8-2bef-42a5-bacb-ec760f28c143

		measure 当年年月 = FORMAT(TODAY(), "yyyy-MM")
			displayFolder: 日期和时间
			lineageTag: 5d5f9762-a9d0-4969-8f84-ca327932c36a

		measure 获取年、月、日等日期部分 = ```
				1
				/*
				1、基本日期函数
				-- 从日期中提取各部分
				年 = YEAR([日期])           -- 2024
				月 = MONTH([日期])          -- 4（数字）
				月名 = FORMAT([日期], "MMMM") -- "April"（英文）
				季度 = QUARTER([日期])      -- 2（第二季度）
				日 = DAY([日期])            -- 16
				星期几 = WEEKDAY([日期], 2) -- 2（周一=1，周日=7）
				周数 = WEEKNUM([日期], 2)   -- 16（一年中的第几周）
				
				2、日期计算函数
				-- 日期加减
				昨天 = [日期] - 1
				明天 = [日期] + 1
				下个月 = EDATE([日期], 1)    -- 加1个月
				上个月 = EDATE([日期], -1)   -- 减1个月
				明年 = EDATE([日期], 12)     -- 加12个月
				
				-- 日期区间
				月初 = STARTOFMONTH([日期])   -- 当月1号
				月末 = ENDOFMONTH([日期])     -- 当月最后一天
				季初 = STARTOFQUARTER([日期]) -- 季度第一天
				季末 = ENDOFQUARTER([日期])   -- 季度最后一天
				年初 = STARTOFYEAR([日期])    -- 当年1月1日
				年末 = ENDOFYEAR([日期])      -- 当年12月31日
				
				3、日期比较函数
				-- 日期差
				天数差 = DATEDIFF([开始日期], [结束日期], DAY)
				月数差 = DATEDIFF([开始日期], [结束日期], MONTH)
				年数差 = DATEDIFF([开始日期], [结束日期], YEAR)
				
				-- 是否在范围内
				是否本月 = 
				IF(
				    [日期] >= STARTOFMONTH(TODAY()) &&
				    [日期] <= ENDOFMONTH(TODAY()),
				    "是",
				    "否"
				)
				
				-- 相对日期
				是否过去7天 = 
				IF(
				    [日期] >= TODAY() - 7 &&
				    [日期] <= TODAY(),
				    "是",
				    "否"
				)
				*/
				```
			formatString: 0
			displayFolder: 日期和时间
			lineageTag: 5677bc32-8249-4761-9a9d-33c92948165e

		measure 动态北京时间 =
				
				/*
				动态北京时间
				功能：实时显示当前北京时间
				返回：格式化时间文本
				创建日期：2024-01-15
				注意：此度量值每秒自动刷新
				*/
				VAR UTCNOW = UTCNOW()  // 获取UTC时间
				VAR BEIJING_TIME = UTCNOW + TIME(8, 0, 0)  // 转换为UTC+8
				RETURN
				"北京时间：" & FORMAT(BEIJING_TIME, "yyyy-MM-dd HH:mm:ss")
				// -- 建议在导出前明确标注时区
				// "北京时间：" & FORMAT(UTCNOW() + TIME(8, 0, 0), "yyyy-MM-dd HH:mm:ss")
			displayFolder: 日期和时间
			lineageTag: 6a8ddbb4-1c62-49e4-a126-61e2d301adfb

		measure 日期的加减 =
				1
				/*
				-- 方法1：简单加法
				北京时间 = UTCNOW() + TIME(8, 0, 0)
				
				-- 方法2：使用 DATEADD
				北京时间 = DATEADD(UTCNOW(), 8, HOUR)
				*/
			formatString: 0
			displayFolder: 日期和时间
			lineageTag: cd758712-990f-4fc8-897f-10e70ddb6878

		measure 页面导航按钮5 = "Crowd"
			displayFolder: 页面导航
			lineageTag: 0686135d-3316-4901-8c9e-0d4557f3a905

		measure 页面导航字体颜色_选中 = "#0C2340"
			displayFolder: 页面导航
			lineageTag: 7bbb2d8b-f126-4109-b3c7-56a76442afdd

		measure 页面导航字体颜色_未选中 = "#595959"
			displayFolder: 页面导航
			lineageTag: 34b6d009-448d-430c-98e1-f37487a52ac8

		measure 页面导航填充颜色_选中 = "#EEE7DB"
			displayFolder: 页面导航
			lineageTag: b20afb32-0501-4fbf-872c-0a333276be60

		measure 页面导航填充颜色_未选中 = "#FFFFFF"
			displayFolder: 页面导航
			lineageTag: 3c57fda1-1b38-4ab4-9e8c-d75b64344ab3

		measure 页面导航填充悬停颜色 = "#FFFFFF"
			displayFolder: 页面导航
			lineageTag: 6aff4626-3cb7-4359-bed7-f48507693f59

		measure 页面导航按钮4 = "Keyword"
			displayFolder: 页面导航
			lineageTag: 685b4be6-e77b-4ffb-adcd-c72fd9c23751

		measure 页面导航按钮3 = "SKU Sales Tracking"
			displayFolder: 页面导航
			lineageTag: ab95197a-3d10-49bd-88d2-9ec8a9c54795

		measure 页面导航按钮1 = "Merchandise Performance Overview"
			displayFolder: 页面导航
			lineageTag: bd2d9170-dfe4-41eb-86a1-2f1abb7bd2ee

		measure 页面导航按钮2 = "Dimension Cross Analysis"
			displayFolder: 页面导航
			lineageTag: 0044b225-4fe5-4937-a9fe-bf4ec94f1ae9

		measure 按钮组1 = "TTL"
			displayFolder: 页面按钮
			lineageTag: 47b6c97f-9323-4b5d-b1ed-8cd714398863

		measure 按钮组2 = "TM"
			displayFolder: 页面按钮
			lineageTag: be6393b8-ec5f-403e-85fb-f4b78c46b072

		measure 按钮组3 = "JD"
			displayFolder: 页面按钮
			lineageTag: 6d374008-3afe-4080-9b75-c954647ff807

		measure 按钮边框_选中1 = "#b8944d"
			displayFolder: 页面按钮
			lineageTag: 6c76d325-5d01-4467-8493-e78b5b94e8a0

		measure 按钮边框_未选中1 = "#e0dcd4"
			displayFolder: 页面按钮
			lineageTag: 4ce2929a-249f-4d04-9ed4-08b45cd3b23f

		measure 'HTML Content视觉对象多指标、多维度文本循环滚动' = ```
				
				/*
				HTML_Scrolling_Text("销售业绩" & FORMAT([总计],"#,#元") & "，业绩达成率" & FORMAT([占总计百分比（不受任何筛选影响）],"0.00%"))
				/*
				FUNCTION HTML_Scrolling_Text =
				(TextMeasure:string)=>
				"<style>
				    .scroll-container {
				        width: 100%;
				        max-width: 1000px;
				        overflow: hidden;
				    }
				        
				    .scrolling-text {
				        white-space: nowrap;
				        display: inline-block;
				        padding-left: 100%;
				        animation: scroll 25s linear infinite;
				        font-size: 1.8rem;
				        font-weight: bold;
				        text-shadow: 1px 1px 3px rgba(0, 0, 0, 0.5);
				        }
				
				        @keyframes scroll {
				            0% {
				                transform: translateX(0);
				            }
				            100% {
				                transform: translateX(-100%);
				            }
				        }
				    </style>
				    <div class='scroll-container'>
				        <div class='scrolling-text'>
				            " & TextMeasure & "
				        </div>
				    </div>"
				*/
				*/
				```
			formatString: 0
			displayFolder: 函数\HTML
			lineageTag: b63beaa8-9bf2-4f61-8721-e8c57c809028

		measure '帕累托累计占比(ADDCOLUMNS 版本)' = ```
				
				/*
				// ========================================
				// 度量值: Sales Pareto % (ADDCOLUMNS 版本)
				// Display Folder: RATIO
				// 用途: 帕累托分析中的累计销售额占比
				// 说明: 
				//   - 按销售额降序排列后，计算累计占比
				//   - 使用 ADDCOLUMNS ALLSELECTED(全表) 预计算虚拟表
				//   - 再用 FILTER + 变量比较完成累计筛选，避免上下文干扰
				//   - 关键点: 基表使用 ADDCOLUMNS(ALLSELECTED(全表), [子类别])
				//     而非 ALLSELECTED([子类别])
				// ========================================
				
				    // ── Step 1: 获取当前行（子类别）的销售额 ──
				    VAR __CurrentSales = SUM('G帕累托分析模板数据'[销售额])
				    
				    // ── Step 2: 构建虚拟表 ──
				    VAR __AllChannels = 
				        ADDCOLUMNS(
				                ALLSELECTED('G帕累托分析模板数据'),
				            "@Sales", CALCULATE(SUM('G帕累托分析模板数据'[销售额]))
				        )
				    
				    // ── Step 3: 计算累计销售额 ──
				    // 筛选出销售额 >= 当前行的所有子类别（即排名在当前行之前或并列的），
				    // 对其 @Sales 求和得到累计值
				    VAR __CumulativeSales = 
				        SUMX(
				            FILTER(
				                __AllChannels,
				                [@Sales] >= __CurrentSales
				            ),
				            [@Sales]
				        )
				    
				    // ── Step 4: 计算总销售额 ──
				    VAR __TotalSales = 
				        SUMX(
				            __AllChannels,
				            [@Sales]
				        )
				    
				    // ── Step 5: 返回累计占比 = 累计值 / 总计 ──
				    RETURN
				        DIVIDE(__CumulativeSales, __TotalSales, 0)
				*/
				```
			formatString: 0
			displayFolder: 分析模型\帕累托
			lineageTag: 72924941-b1ae-4d36-b8fa-72a87d8292ee

		measure '帕累托累计占比(SUMMARIZE 版本)' = ```
				
				/*
				// ========================================
				// 度量值: Sales Pareto % V2
				// Display Folder: RATIO
				// 用途: 帕累托累计占比（SUMMARIZE 版本）
				// ========================================
				
				    VAR __CurrentSales = SUM('G帕累托分析模板数据'[销售额])
				    
				    VAR __ChannelSales = 
				        SUMMARIZE(
				            ALLSELECTED('G帕累托分析模板数据'),
				            'G帕累托分析模板数据'[子类别],
				            "@Sales", CALCULATE(SUM('G帕累托分析模板数据'[销售额]))
				        )
				    
				    VAR __CumulativeSales = 
				        SUMX(
				            FILTER(
				                __ChannelSales,
				                [@Sales] >= __CurrentSales
				            ),
				            [@Sales]
				        )
				    
				    VAR __TotalSales = SUMX(__ChannelSales, [@Sales])
				    
				    RETURN 
				        DIVIDE(__CumulativeSales, __TotalSales, 0)
				*/
				```
			formatString: 0.00%;-0.00%;0.00%
			displayFolder: 分析模型\帕累托
			lineageTag: adb5fdfc-5f61-415d-8a44-89b5049db1f1

		measure '帕累托累计占比(CALCULATE 嵌套版)' = ```
				
				/*
				// ========================================
				// 度量值: Sales Pareto % (CALCULATE 嵌套版)
				// Display Folder: RATIO
				// 用途: 帕累托累计占比（CALCULATE 嵌套版）
				// 说明: 
				//   - 纯 CALCULATE + FILTER 实现，不借助虚拟表变量
				//   - 要求视觉对象按销售额降序排列
				//   - 原理: 利用 FILTER + CALCULATE 上下文转换，
				//     在 ALLSELECTED 全表的子类别列表中逐行求值并筛选出
				//     销售额 >= 当前行的所有子类别，再对筛选结果求和得到累计值
				//   - 注意: 此处使用 ALLSELECTED(全表) 而非 ALLSELECTED(单列)，
				//     确保 FILTER 迭代时的筛选行为与 SUMMARIZE 版本一致
				// ========================================
				
				    // ── Step 1: 获取当前行（子类别）的销售额 ──
				    // 在度量值中直接使用 SUM，由视觉对象的筛选上下文决定当前子类别
				    VAR __CurrentSales = SUM('G帕累托分析模板数据'[销售额])
				    
				    // ── Step 2: 计算累计销售额 ──
				    // FILTER 遍历 ALLSELECTED(全表) 按子类别分组后的每个值，
				    // 对每一行做 CALCULATE(SUM(...)) 获取该子类别的销售额，
				    // 仅保留销售额 >= 当前行值的子类别，外层 CALCULATE 对筛选结果求和
				    VAR __CumulativeSales = 
				        CALCULATE(
				            SUM('G帕累托分析模板数据'[销售额]),
				            FILTER(
				                ALLSELECTED('G帕累托分析模板数据'),
				                CALCULATE(SUM('G帕累托分析模板数据'[销售额])) >= __CurrentSales
				            )
				        )
				    
				    // ── Step 3: 计算总销售额（所有可见子类别的总和） ──
				    VAR __TotalSales = CALCULATE(
				        SUM('G帕累托分析模板数据'[销售额]),
				        ALLSELECTED('G帕累托分析模板数据')
				    )
				    
				    // ── Step 4: 返回累计占比 = 累计值 / 总计 ──
				    RETURN
				        DIVIDE(__CumulativeSales, __TotalSales, 0)
				*/
				```
			formatString: 0.00%;-0.00%;0.00%
			displayFolder: 分析模型\帕累托
			lineageTag: 58ea6808-9ab9-485b-b24a-f8f8e36372b6

		measure 占当前筛选上下文总计（受外部筛选器影响） = ```
				
				/*
				// ========================================
				// 度量值: Sales % of Grand Total
				// Display Folder: RATIO
				// 用途: 当前销售额占当前筛选上下文总计的百分比
				// 说明: 保留外部切片器筛选，只清除视觉对象内的行/列筛选
				// ========================================
				
				    VAR __CurrentSales = SUM('G帕累托分析模板数据'[销售额])
				    VAR __GrandTotal = CALCULATE(
				        SUM('G帕累托分析模板数据'[销售额]),
				        ALLSELECTED('G帕累托分析模板数据')   // 只清除视觉对象内部筛选
				    )
				    
				    RETURN
				        DIVIDE(__CurrentSales, __GrandTotal, 0)
				*/
				```
			formatString: 0.00%;-0.00%;0.00%
			displayFolder: 分析模型\帕累托
			lineageTag: 2276eece-8488-445d-97d8-5aaf7d2451b6

		measure 占总计百分比（不受任何筛选影响） = ```
				
				/*
				// ========================================
				// 度量值: Sales % of Total
				// Display Folder: RATIO
				// 用途: 当前销售额占全局总计的百分比
				// 说明: 始终基于全部数据计算分母，不受视觉对象行/列筛选影响
				// ========================================
				
				    VAR __CurrentSales = SUM('G帕累托分析模板数据'[销售额])
				    VAR __TotalSales = CALCULATE(
				        SUM('G帕累托分析模板数据'[销售额]),
				        REMOVEFILTERS()           // 清除所有筛选器，获取全局总计
				    )
				    
				    RETURN
				        DIVIDE(__CurrentSales, __TotalSales, 0)
				*/
				```
			formatString: 0.00%;-0.00%;0.00%
			displayFolder: 分析模型\帕累托
			lineageTag: a60c2161-bd6e-44db-b781-3538d1958b79

		measure 总计 = ```
				
				/*
				// ========================================
				// 度量值: Sales % of Total
				// Display Folder: RATIO
				// 用途: 当前销售额总计
				// 说明: 汇总,受视觉对象行/列筛选影响
				// ========================================
				
				    VAR __CurrentSales = SUM('G帕累托分析模板数据'[销售额])
				    
				    RETURN
				        __CurrentSales
				*/
				```
			formatString: #,0
			displayFolder: 分析模型\帕累托
			lineageTag: fef62889-745b-4c1c-97a2-87e3844dda57

		measure 表格矩阵、按钮切片器、新卡片图条件格式图标 =
				
				/*
				// ========================================
				// 度量值: SVG_Shape
				// 功能: 表格矩阵、按钮切片器、新卡片图条件格式图标
				// 参数: 形状编号（1-圆，2-正方形，3-菱形，4-五角星，5-空心圆）、颜色（支持英文颜色名称、RGB）
				// ========================================
				SVG_Shape(if([占当前筛选上下文总计（受外部筛选器影响）]>=0.5,1,5),if([占当前筛选上下文总计（受外部筛选器影响）]>=0.5,"green","rgb(255,0,0)"))
				/*
				data:image/svg+xml;utf8,<svg width='400' height='30' xmlns='http://www.w3.org/2000/svg'>
				    <foreignObject x='0' y='0' width='400' height='30'>
				        <div xmlns='http://www.w3.org/1999/xhtml' style='display: flex; align-items: center; justify-content: left; height: 100%;'>
				            <span style='font-size: 20px; color: blue; background-color: lightgrey; padding: 5px 15px; border-radius: 20px;'>SVG_Shape</span>
				        </div>
				    </foreignObject>
				</svg>
				*/
				*/
			formatString: 0
			displayFolder: 函数\SVG
			lineageTag: 38cf75c9-c00d-4482-9a88-f17095f85cec

		measure 表格矩阵、按钮切片器实现指定颜色的渐变条形图 = ```
				
				/*
				// ========================================
				// 分类：SVG图表
				// 度量值: SVG_Gradient_Bar
				// 功能: 表格矩阵、按钮切片器实现指定颜色的渐变条形图
				// 参数: 维度表、指标、颜色
				// ========================================
				SVG_Gradient_Bar('G帕累托分析模板数据',CALCULATE(SUM('G帕累托分析模板数据'[销售额])),"Brown")
				/*
				FUNCTION SVG_Gradient_Bar = 
				(TableForBar:anyref,MeasureForBar:numeric expr,Color:string)=>
				VAR numerator =
				    MAXX ( TableForBar, MeasureForBar)
				VAR MaxValue =
				    MAXX ( ALLSELECTED(TableForBar), MeasureForBar)
				VAR LinearGradient= "
				    <defs>
				    <linearGradient id='wujunmin'>
				        <stop offset='0%' style='stop-color:white'/>
				        <stop offset='100%' style='stop-color:" & Color & "'/>
				    </linearGradient>
				    </defs>"
				VAR SVG =  "
				    data:image/svg+xml;utf8,
				    <svg xmlns='http://www.w3.org/2000/svg' width='200' height='30' > " & 
				        LinearGradient & "
				        <rect rx='2' x='0' y='5' width='" & 200 * numerator / MaxValue & "' height='20' 
				            fill='url(#wujunmin)'
				        />
				    </svg>"
				RETURN
				    SVG
				*/
				*/
				```
			formatString: 0
			displayFolder: 函数\SVG
			lineageTag: 60cd9868-1078-4428-a9c9-44226d68ecb9

		measure 表格矩阵、按钮切片器、新卡片图展示华夫饼样式的百分比02 =
				
				/*
				// ========================================
				// 分类：SVG图表
				// 度量值: SVG_Waffle
				// 功能: 表格矩阵、按钮切片器、新卡片图展示华夫饼样式的百分比
				// 参数: 百分比指标、颜色（支持英文颜色名称、RGB）
				// ========================================
				SVG_Waffle([占总计百分比（不受任何筛选影响）],IF([占总计百分比（不受任何筛选影响）]<0.5,"Brown","green"))
				
				/*
				FUNCTION SVG_Waffle =
				    (PctMeasure:numeric,Color:string)=>
				    VAR t =
				        GENERATESERIES ( 1, 10 )
				    VAR tPlus =
				        GENERATE ( SELECTCOLUMNS ( t, "Value1", [Value] ), t )
				    VAR tPlusPlus =
				        ADDCOLUMNS ( tPlus, "Index", RANKX ( tPlus, [Value] + [Value1] / 100,, ASC ) )
				    VAR tWaffle =
				        ADDCOLUMNS (
				            tPlusPlus,
				            "circle",
				                "<circle cx='" & [Value] * 10 -5  & "' cy='" & [Value1] * 10 -5 & "' r='4' fill='"
				                    & IF ( [Index] <= ROUND (PctMeasure * 100, 0 ), Color , "LightGrey" ) & "' />")
				    RETURN
				        "data:image/svg+xml;utf8,<svg xmlns='http://www.w3.org/2000/svg' id='wujunmin' width='100' height='100'>
				            <g transform='rotate(-90,50,50)'>" & CONCATENATEX ( tWaffle, [circle] ) & "</g>
				        </svg> "
				*/
				*/
			formatString: 0
			displayFolder: 函数\SVG
			lineageTag: 620e23ed-ef02-4809-ae19-201f1d46409b

		measure 表格矩阵、按钮切片器、新卡片图展示华夫饼样式的百分比 =
				
				/*
				// ========================================
				// 分类：SVG图表
				// 度量值: SVG_Waffle
				// 功能: 表格矩阵、按钮切片器、新卡片图展示华夫饼样式的百分比
				// 参数: 百分比指标、颜色（支持英文颜色名称、RGB）
				// ========================================
				SVG_Waffle([占当前筛选上下文总计（受外部筛选器影响）],IF([占当前筛选上下文总计（受外部筛选器影响）]<0.5,"Brown","green"))
				
				/*
				FUNCTION SVG_Waffle =
				    (PctMeasure:numeric,Color:string)=>
				    VAR t =
				        GENERATESERIES ( 1, 10 )
				    VAR tPlus =
				        GENERATE ( SELECTCOLUMNS ( t, "Value1", [Value] ), t )
				    VAR tPlusPlus =
				        ADDCOLUMNS ( tPlus, "Index", RANKX ( tPlus, [Value] + [Value1] / 100,, ASC ) )
				    VAR tWaffle =
				        ADDCOLUMNS (
				            tPlusPlus,
				            "circle",
				                "<circle cx='" & [Value] * 10 -5  & "' cy='" & [Value1] * 10 -5 & "' r='4' fill='"
				                    & IF ( [Index] <= ROUND (PctMeasure * 100, 0 ), Color , "LightGrey" ) & "' />")
				    RETURN
				        "data:image/svg+xml;utf8,<svg xmlns='http://www.w3.org/2000/svg' id='wujunmin' width='100' height='100'>
				            <g transform='rotate(-90,50,50)'>" & CONCATENATEX ( tWaffle, [circle] ) & "</g>
				        </svg> "
				*/
				*/
			formatString: 0
			displayFolder: 函数\SVG
			lineageTag: b4e713ab-0110-4748-aec8-d9d087d579f6

		measure 筛选控制器 = COUNTROWS( 'A_Measure' )
			formatString: 0
			displayFolder: 开发复用\筛选相关
			lineageTag: 2cdaacec-9ffe-4fcb-8a1e-6a1a7157cb63

		measure 面积折线图_by_day =
				
				/*
				SVG_MiniAreaChart_by_day(
				    '订单表',                      -- 表引用
				    '日期表'[Date],                -- 日期列
				    SUM('订单表'[销售数量]),        -- 聚合表达式（EXPR 参数）
				    260,                           -- 宽度
				    100,                           -- 高度
				    0, 120, 212                    -- RGB 颜色：Power BI 蓝
				)
				*/
			formatString: 0
			displayFolder: 函数\SVG
			lineageTag: d645a052-2e77-4ef3-b2bc-edac3fbe3cda

		measure 面积折线图_等距排列 =
				
				/*
				SVG_MiniAreaChart('日期表'[Date], SUM('订单表'[销售数量]), 260, 100, 0, 120, 212)
				/*
				// 日粒度
				订单趋势_日 = SVG_MiniAreaChart('日期表'[Date], SUM('订单表'[销售数量]), 260, 100, 0, 120, 212)
				
				// 月粒度（传入月份列；日期/整数/文本均可，文本需设置「按列排序」）
				订单趋势_月 = SVG_MiniAreaChart('日期表'[YearMonth], SUM('订单表'[销售数量]), 260, 100, 0, 120, 212)
				
				// 年粒度
				订单趋势_年 = SVG_MiniAreaChart('日期表'[Year], SUM('订单表'[销售数量]), 260, 100, 0, 120, 212)
				
				// 甚至可以是产品类别、地区等非日期维度
				销量趋势_地区 = SVG_MiniAreaChart('地区表'[地区], SUM('订单表'[销售数量]), 200, 80, 40, 167, 69)
				*/
				*/
			formatString: 0
			displayFolder: 函数\SVG
			lineageTag: a1168730-32cc-43b1-a470-aa8dce3bd0d1

		measure 三次贝塞尔曲线_by_day =
				
				/*
				SVG_SmoothArea_by_day(
				    '订单表',
				    '日期表'[Date],
				    SUM('订单表'[销售数量]),
				    260, 100,      // 宽 260，高 100
				    0, 120, 212    // Power BI 蓝
				)
				*/
			formatString: 0
			displayFolder: 函数\SVG
			lineageTag: 30b24b5e-f948-4b0f-ab53-79fa0d3ab780

		measure 三次贝塞尔曲线_等距排列 = ```
				
				 /*
				SVG_SmoothArea_Universal('日期表'[Date], SUM('订单表'[销售数量]), 260, 100, 0, 120, 212)
				// ---------- 版本 2：通用等距（月/年/周/任意分类） ----------
				/*
				订单趋势_月 = SVG_SmoothArea_Universal('日期表'[YearMonth], SUM('订单表'[销售数量]), 260, 100, 0, 120, 212)
				订单趋势_年 = SVG_SmoothArea_Universal('日期表'[Year],     SUM('订单表'[销售数量]), 260, 100, 0, 120, 212)
				销量趋势_地区 = SVG_SmoothArea_Universal('地区表'[地区],    SUM('订单表'[销售数量]), 200, 80,  40, 167, 69)
				*/
				*/
				```
			formatString: 0
			displayFolder: 函数\SVG
			lineageTag: 8eee9e89-b491-4037-81df-a85ba54b89d6

		measure '千分位 整数' =
				
				"#,##0"
			displayFolder: 开发复用\值格式
			lineageTag: 5f497d0a-a8e4-43d4-b1d4-793195f9284c

		measure '千分位 整数 美元符号' =
				
				"$#,##0"
			displayFolder: 开发复用\值格式
			lineageTag: 368a6237-7739-47b3-ad90-07205c2f2f7f

		measure 只带负号的百分比整数 =
				
				"#,##0%;-#,##0%;0%"
				/*
				注意事项：
				或者使用FORMAT(__Value, "#,##0.0%")，负值指定也会带上负号。
				1、如果数值已经乘以100，使用0.00而不是#,##0.00
				2、如果需要千分位分隔符，可以简化为+0.00%;-0.00%;0.00%
				3、如果零值不显示，可以将第三部分改为""，如：+0.00%;-0.00%;""
				关键区别：
				1、#,##0.00：有千分位分隔符，适合大数值（如：1,234.56）
				2、0.00：无千分位分隔符，适合常规数值（如：1234.56）
				*/
			displayFolder: 开发复用\值格式
			lineageTag: 04afeafe-356e-4d32-bafa-5ea03affc05e

		measure UNICODE正方形 = UNICHAR(9632)
			displayFolder: 开发复用\字符相关
			lineageTag: 3052966a-060c-4b1a-a551-2578d5882b61

		measure '热力矩阵图 颜色自适应 圆角' =
				
				/*
				VAR _MinPct = MIN('Txn% 切片器'[Value])
				VAR _MaxPct = MAX('Txn% 切片器'[Value])
				RETURN
				    SVG_Heatmap_Cell(
				        [列100%],
				        _MinPct,
				        _MaxPct,
				        "#,##0%;#,##0%;0%",
				        "215,222,228",
				        "149,176,206",
				        "0,0,0",
				        "179,179,179",
				        "102,102,102",
				        "255,255,255",
				        "rgb(215,222,228)",
				        "rgb(179,179,179)",
				        88,
				        33,
				        12,
				        4
				    )
				    */
			formatString: 0
			displayFolder: 函数\SVG
			lineageTag: 0fdfe9c8-5308-4afa-92c9-f59e961b68ae

		measure 'K M B % 混合格式' =
				
				VAR MeasureValue =
				    CALCULATE ( SUM ( 'A_Measure'[sort_order] ) )
				VAR vIsRatio =
				    IF (
				        IFERROR ( FIND ( "%", MeasureValue ), BLANK () ) <> BLANK (),
				        TRUE (),
				        FALSE ()
				    )
				// 根据柱形值的大小和是否包含百分比信息，定义了柱形值的格式。
				/*
				1E3    1 × 10³    1,000    一千
				1E6    1 × 10⁶    1,000,000    一百万
				1E9    1 × 10⁹    1,000,000,000    十亿
				*/
				VAR MeasureFormat =
				    SWITCH (
				        TRUE (),
				        vIsRatio, "0.0%",
				        MeasureValue < 1E3, "#,##0",
				        MeasureValue < 1E6, "#,##0,.0""K""",     // 1个逗号 = ÷1,000，显示 1.5K
				        MeasureValue < 1E9, "#,##0,,.0""M""",    // 2个逗号 = ÷1,000,000，显示 1.5M
				        "#,##0,,,.0""B"""                        // 3个逗号 = ÷1,000,000,000，显示 1.5B
				    )
				VAR Label =
				    FORMAT ( MeasureValue, MeasureFormat )
				
				RETURN Label
			displayFolder: 开发复用\图表相关
			lineageTag: 922483fd-5c0c-45f2-bbfb-b47807907f72

		measure '柱形 渐变 动画' =
				
				/*
				VAR _CurrentValue = CALCULATE ( SUM ( '订单表'[销售数量] ) )
				VAR _MaxValue =
				    MAXX (
				        SUMMARIZE (
				            ALLSELECTED ( '日期表' ),
				            '日期表'[月份名称],
				            "@Sales", CALCULATE ( SUM ( '订单表'[销售数量] ) )
				        ),
				        [@Sales]
				    )
				VAR _AxisLabel = SELECTEDVALUE ( '日期表'[月份名称] )
				RETURN
				    SVG_Gradient_Animation_Bar_Chart(
				                _CurrentValue,
				                _MaxValue,
				                _AxisLabel,
				                0,
				                50,
				                250,
				                30,
				                "#d5b0aa",
				                "#4f2958",
				                "#2a114b",
				                1,
				                0,
				                18
				    )
				    */
			formatString: 0
			displayFolder: 函数\SVG
			lineageTag: b76207d6-95b4-4316-9c2f-fc713aa78a2f

		measure '0%~100% 切片器' =
				
				// 左闭右开
				GENERATESERIES(0, 1.01, 0.01)
			displayFolder: 开发复用\筛选相关
			lineageTag: dbf681db-2b86-4d10-bd02-2927b13e05c0

			annotation PBI_FormatHint = {"isGeneralNumber":true}

		measure 'HTML Content 染色文本' =
				
				/*
				VAR v_Growth = [完成率 01]
				VAR v_Color = IF(v_Growth > 0, "#1A9018", "#D64550")
				VAR v_Arrow = IF(v_Growth > 0, "▲", "▼")
				RETURN
				    "本月增长 <span style='color:" & v_Color & "; font-weight:bold'>"
				    & v_Arrow & " " & FORMAT(v_Growth, "+0.0%;-0.0%;0%")
				    & "</span>"
				    */
			formatString: 0
			displayFolder: 函数\HTML
			lineageTag: 9551fa87-3cfd-4e6f-a0f9-8c8f3a17c7bc

		measure '菱形进度条 独立着色' =
				
				/*
				/// ============================================================
				    /// 功能：生成 SVG 菱形进度条（◆◆◇◇），支持逐字独立着色
				    /// 背景：原生 REPT 无法对单元格内部分文本染色，必须改用 SVG 逐字着色。
				    /// 用法：放入矩阵/表格的「值」区域，将度量值「数据类别」设为「图像 URL」
				    /// 特性：
				    ///   1. 以 maxRateExpr 为 100% 基准，决定一行共显示多少个菱形
				    ///   2. 以 rateExpr 计算实心菱形（◆）数量，剩余显示空心菱形（◇）
				    ///   3. 每个菱形为独立 <text> 元素，可分别指定 fill 颜色
				    ///   4. 画布宽度自动根据总菱形数 × 字符宽度计算，无多余留白
				    /// 参数：
				    ///   rateExpr    : EXPR   — 当前完成率（0~1 小数），如 [完成率 01]
				    ///   maxRateExpr : EXPR   — 当前上下文最大完成率（作为满格基准），如 [完成率 MAX]
				    ///   doneColor   : STRING — 实心菱形颜色，如 "#1A9018"
				    ///   undoneColor : STRING — 空心菱形颜色，如 "#D64550"
				    ///   fontSize    : INT64  — 菱形符号字号（px），如 40
				    ///   charWidth   : INT64  — 每个菱形水平占用像素宽度，如 22
				    ///   svgHeight   : INT64  — SVG 画布高度（px），如 26
				    ///   baseY       : INT64  — 菱形基线垂直位置（px），如 30
				    /// ============================================================
				    SVG_DiamondShapedProgressBar(
				    [完成率 01],          // rateExpr    : 当前完成率
				    [完成率 MAX],         // maxRateExpr : 当前上下文最大完成率（作为满格基准）
				    "#1A9018",            // doneColor   : 已完成颜色（绿色）
				    "#D64550",            // undoneColor : 未完成颜色（红色）
				    40,                   // fontSize    : 菱形字号（px）
				    22,                   // charWidth   : 单个菱形水平宽度（px）
				    26,                   // svgHeight   : SVG 画布高度（px）
				    30                    // baseY       : 菱形基线垂直位置（px）
				)
				*/
			formatString: 0
			displayFolder: 函数\SVG
			lineageTag: 0bae06c9-8204-48fe-a5e7-a3d01db6451c

		measure 'win+. 输入法符号' =
				
				/*
				/*
				REPT：按给定次数重复文本。 使用 REPT 用文本字符串的多个实例填充单元格。
				这样就没法显示具体值了。
				◇ ◆ ● ◌ ★ ☆ ◇ ◆  ▷ ▶ ◁ ◀  ♡ ♥ ♢ ♦ ♧ ♣ ★ ☆ 💚💚❤️❤️💔💔💛💛🤍🤍  "▲", "▼"
				*/
				VAR a=ROUND([完成率 01]*10,0)
				VAR b=ROUND([完成率 MAX]*10,0)
				RETURN
				REPT( "◆", a ) & REPT( "◇", IF(b<=10, 10 - a, b - a ))
				*/
			formatString: 0
			displayFolder: 开发复用\字符相关
			lineageTag: 3f44a436-7036-4da6-b4a1-396c1c088209

		measure 字符拼接 = ```
				
				VAR _SelectedProducts = ALLSELECTED('A_Measure'[sort_order])
				VAR _Count = COUNTROWS(_SelectedProducts)
				VAR _Result = 
				    IF(
				        _Count = 1,
				        MAX('A_Measure'[sort_order]),           // 单选：返回原始产品值
				        CONCATENATEX(_SelectedProducts, 'A_Measure'[sort_order], " & ")  // 多选：用 & 拼接
				    )
				RETURN _Result
				```
			displayFolder: 开发复用\字符拼接
			lineageTag: dd31f449-5406-4e17-b743-2204f33268e7

			annotation PBI_FormatHint = {"isGeneralNumber":true}

		measure CONCATENATEX =
				1
				/*
				CONCATENATEX(
				    表,
				    表达式,
				    分隔符,
				    排序表达式, [排序方向],   -- ← 第4、5个参数才是 ORDER BY
				    [排序表达式2], [排序方向2]...
				)
				*/
			formatString: 0
			displayFolder: 开发复用\常用函数
			lineageTag: 3eb20003-bfeb-49b8-b0ad-028362765214

		measure TOPN =
				1
				/*
				TOPN(
				    n_value,                    -- 返回的最大行数（但遇并列值时可能超量）
				    table,                      -- 源表或表表达式
				    orderBy_expression,         -- 第一排序键（决定"谁在前"）
				    [order],                    -- 方向：ASC / DESC（默认 DESC）
				    [orderBy_expression2],      -- 第二排序键（可选，用于打破平手）
				    [order2],                   -- 方向（可选）
				    ...
				)
				一句话总结：TOPN 负责"挑出前 N 个值"，但不负责"排好序交给你"。 它返回的表在 DAX 中视为无序集合，后续必须再次显式 ORDER BY。
				要点                    说明
				返回类型是表（Table）     TOPN 是表函数，不能单独作为度量值最终结果，必须被 CONCATENATEX、SELECTCOLUMNS、SUMX 等函数消费
				返回的表 = 无序集合         虽然内部按 orderBy_expression 筛选出了前 N 行，但交出去的表不保留任何行顺序。后续迭代必须再次显式 ORDER BY
				并列（Tie）会超量返回     如果第 n 行与第 n+1 行的排序键值相同，它们会被一起返回。最终行数可能 > n_value
				默认排序方向是 DESC         不写 [order] 时，默认按降序取前 N。想取最小的 N 个，必须显式写 ASC
				支持多键排序            可以写多组 orderBy_expression + order，实现"先按销售额降序，再按日期升序"
				*/
			formatString: 0
			displayFolder: 开发复用\常用函数
			lineageTag: 9bc917a2-9062-415c-b2ac-3fc398756682

		measure 字符拼接_排序 = ```
				
				// 控制拼接顺序
				VAR _SelectedProducts = ALLSELECTED('A_Measure'[sort_order])
				VAR _Count = COUNTROWS(_SelectedProducts)
				VAR _Result = 
				    IF(
				        _Count = 1,
				        MAX('A_Measure'[sort_order]),
				        CONCATENATEX(
				            _SelectedProducts, 
				            'A_Measure'[sort_order], 
				            " & ",
				            'A_Measure'[sort_order], DESC  // 按产品名称升序排列
				        )
				    )
				RETURN _Result
				```
			displayFolder: 开发复用\字符拼接
			lineageTag: d52a8bf8-fff9-4846-9b6a-ad36edcd5a63

			annotation PBI_FormatHint = {"isGeneralNumber":true}

		measure 字符拼接_截断 = ```
				
				/*
				限制显示个数（如最多显示3个，超出用"等N项"）
				TOPN 是"筛选器"，不是"排序器"。 它返回的表在 DAX 里被视为无序集合。想让拼接结果有序，必须在 CONCATENATEX 中显式声明 ORDER BY。
				*/
				VAR _SelectedProducts = ALLSELECTED('A_Measure'[sort_order])
				VAR _Count = COUNTROWS(_SelectedProducts)
				VAR _First3 = TOPN(3, _SelectedProducts, 'A_Measure'[sort_order], ASC)
				VAR _Result = 
				    IF(
				        _Count = 1,
				        MAX('A_Measure'[sort_order]),
				        IF(
				            _Count <= 3,
				            // 多选 ≤3 个：直接拼接，显式按产品名升序
				            CONCATENATEX(
				                _SelectedProducts, 
				                'A_Measure'[sort_order], 
				                " & ",
				                'A_Measure'[sort_order], ASC
				            ),
				            // 多选 >3 个：先 TOPN 取前3，再显式排序拼接
				            CONCATENATEX(
				                _First3, 
				                'A_Measure'[sort_order], 
				                " & ",
				                'A_Measure'[sort_order], ASC
				            ) & " 等" & _Count & "项"
				        )
				    )
				RETURN _Result
				```
			displayFolder: 开发复用\字符拼接
			lineageTag: cb0c10b3-3564-4c44-9080-6eb64bd825bc

			annotation PBI_FormatHint = {"isGeneralNumber":true}

		measure CALCULATETABLE =
				1
				/*
				CALCULATETABLE(
				    <表表达式>,           // 必填：要返回的表（可以是物理表或表函数，如 FILTER、VALUES 等）
				    <筛选器1>,            // 可选：修改筛选上下文的条件
				    <筛选器2>,
				    ...
				)
				一句话总结：CALCULATETABLE(表, 筛选1, 筛选2...) 在修改后的筛选上下文中返回一张表；筛选器之间是 AND 交集；需要 OR 时用 FILTER 包一层；与 CALCULATE 语法完全对称，只是返回类型不同。
				*/
			formatString: 0
			displayFolder: 开发复用\常用函数
			lineageTag: 8deb2528-7db6-411f-8099-505e21f2c81e

		measure COUNTROWS =
				1
				/*
				COUNTROWS(
				<表表达式>            // 必填：任意返回表的表达式（物理表、表变量或表函数结果）
				)
				一句话总结：COUNTROWS(表) 返回指定表的总行数；对空表返回 0；常用于度量值中统计筛选后的结果行数。
				*/
			formatString: 0
			displayFolder: 开发复用\常用函数
			lineageTag: 55064fd2-6eb0-4721-8da6-c43da8b367fe

		measure USERELATIONSHIP =
				1
				/*
				USERELATIONSHIP(
				<列名1>,              // 必填：关系中的"多"端列（事实表外键）
				<列名2>               // 必填：关系中的"一"端列（维度表主键）
				)
				一句话总结：USERELATIONSHIP(列1, 列2) 在单次计算中临时激活两列之间的非活动关系；必须配合 CALCULATE / CALCULATETABLE 使用，且仅在当前计算内生效。
				多选时，这段 DAX 利用的是并集筛选（OR），返回「至少买过其中一款产品」的客户数；
				需要改用交集思路，例如用迭代检查每个产品是否都有购买记录，或利用 SUMMARIZE + COUNTROWS 做筛选，而不是直接用 VALUES 取并集。
				*/
			formatString: 0
			displayFolder: 开发复用\常用函数
			lineageTag: df7dd6d6-c4c6-405a-823b-027b30446ed9

		measure NATURALINNERJOIN =
				1
				/*
				NATURALINNERJOIN(
				<左表>,               // 必填：左侧表表达式（物理表、变量或表函数）
				<右表>                // 必填：右侧表表达式
				)
				一句话总结：NATURALINNERJOIN(左表, 右表) 基于两表的同名列执行自然内连接，仅返回匹配行，结果包含两表全部列（同名列不重复出现）。
				*/
			formatString: 0
			displayFolder: 开发复用\常用函数
			lineageTag: f62787e2-5d98-49a7-a160-a9d66e7c5758

		measure '1 客户数' = ```
				1
				/*
				矩阵分析模型 四象限分析 产品关联分析 简化版的波士顿矩阵/GE矩阵思维
				客户数 = 
				/*
				VALUES('订单表'[客户姓名]) —— 返回当前筛选上下文中，该列不重复且可见的值构成的单列表（会自动排除因关系筛选而不可见的值）。
				COUNTROWS(...) —— 计算这个单列表有多少行。
				结果：统计当前上下文里有多少个不同的客户姓名。
				*/
				COUNTROWS(VALUES('订单表'[客户姓名]))
				*/
				```
			formatString: 0
			displayFolder: 分析模型\基于购物篮数据的GE矩阵
			lineageTag: 056a012d-cda4-4bb2-9a84-60e4278e9089

		measure '2 同时购买A和B的客户数' = ```
				2
				/*
				同时购买A和B的客户数 = 
				/*
				如果 '关联产品表'[产品名称] 切片器同时选中了多个产品（比如 A、B、C），这段 DAX 表达的意思是：
				购买过 A、B、C 中任意一个产品的客户数（OR 逻辑），而非「同时购买 A 且 B 且 C」的客户数（AND 逻辑）。
				
				*/
				VAR Bcustomer=
				
				    CALCULATETABLE(
				
				        VALUES('订单表'[客户姓名]),
				
				        USERELATIONSHIP('关联产品表'[产品名称],'订单表'[产品名称]),
				
				        ALL('产品表')
				
				    )
				
				RETURN CALCULATE([客户数],Bcustomer)
				*/
				```
			formatString: 0
			displayFolder: 分析模型\基于购物篮数据的GE矩阵
			lineageTag: 9e8b3e07-c83e-489a-afce-1cf9bfd6c68e

		measure '3 关联客户占比' =
				3
				/*
				关联客户占比 = DIVIDE([同时购买A和B的客户数],[客户数],BLANK())
				*/
			formatString: 0
			displayFolder: 分析模型\基于购物篮数据的GE矩阵
			lineageTag: 447e43f8-5fed-4f61-83f4-886e61dc6ee4

		measure '4 L销售额' =
				4
				/*
				L销售额 = SUM('订单表'[销售额])
				*/
			formatString: 0
			displayFolder: 分析模型\基于购物篮数据的GE矩阵
			lineageTag: b975f6e0-f471-4816-bf52-afb90d7d9a8b

		measure '5 关联产品B的销售额' = ```
				5
				/*
				关联产品B的销售额 = 
				// 仅仅计算购买了产品B的金额有多少？
				CALCULATE([L销售额],
				
				    USERELATIONSHIP('关联产品表'[产品名称],'订单表'[产品名称]),
				
				    ALL('产品表') )
				*/
				```
			formatString: 0
			displayFolder: 分析模型\基于购物篮数据的GE矩阵
			lineageTag: 239a8903-143b-4949-a401-28430f82fc86

		measure '6 同时购买A和B的客户中，购买产品B的金额' = ```
				6
				/*
				同时购买A和B的客户中，购买产品B的金额 = 
				// 先找出产品A和产品B的客户列表，然后通过 NATURALINNERJOIN 函数找出这两个客户列表的交集，也就是同时购买了这两种产品的客户
				// 再计算同时购买A和B的客户中，购买产品B的金额。
				// 客户重合比例高的两个产品，带来的关联产品的销售额并不一定高，这个跟产品价格、购买数量都有关系。
				/*
				切片器多选时，这段代码计算的是：买过产品 A、且至少买过一款选中关联产品的客户，他们购买这些关联产品的总金额。
				它不是「同时购买 A 和 B」的金额，也不是「购买 B 的金额」——因为 Bcustomer 已经变成并集客户池，且最终度量值 [关联产品B的销售额] 在多选上下文通常也会汇总所有选中产品。
				*/
				VAR Acustomer=
				
				    CALCULATETABLE(VALUES('订单表'[客户姓名]))
				
				VAR Bcustomer=
				
				    CALCULATETABLE(
				
				        VALUES('订单表'[客户姓名]),
				
				        USERELATIONSHIP('关联产品表'[产品名称],'订单表'[产品名称]),
				
				        ALL('产品表'))
				
				RETURN 
				// [关联产品B的销售额]： 计算购买产品A的客户中，购买了产品B的金额有多少？
				    CALCULATE([关联产品B的销售额],
				// 同时购买产品A和B的客户表集合
				        NATURALINNERJOIN(Acustomer,Bcustomer))
				*/
				```
			formatString: 0
			displayFolder: 分析模型\基于购物篮数据的GE矩阵
			lineageTag: b8e7b0af-56ec-49c3-8d77-a3253df67b4e

		measure '7 平均_所有产品的关联销售额' = ```
				7
				/*
				平均_所有产品的关联销售额 = 
				/*
				功能：针对当前关联产品切片器选中的产品（单选或多选），
				      遍历「产品表」中的每一个产品作为 A，
				      分别计算「同时购买 A 和选中关联产品的客户中，购买选中关联产品的金额」，
				      最后对所有产品 A 的结果求算术平均值。
				      
				用法：放入卡片图，或作为矩阵/表格的总计行度量值。
				      若放入矩阵行中，每行显示相同的整体平均值（类似总计效果）。
				      
				范围选择：
				  ALL('产品表')        → 产品表所有产品都参与平均（不受产品表切片器影响）
				  ALLSELECTED('产品表')→ 只平均当前可见的产品（受产品表切片器影响）
				  VALUES('产品表')     → 只平均当前上下文中有数据的产品（最严格）
				每次迭代都是独立、正确的计算，最后 AVERAGEX 对所有结果求平均。
				*/
				
				AVERAGEX(
				    ALL('产品表'[产品名称]),  -- 遍历产品表所有产品；改为 ALLSELECTED 则只算当前可见产品
				    [同时购买A和B的客户中，购买产品B的金额]
				)
				*/
				```
			formatString: 0
			displayFolder: 分析模型\基于购物篮数据的GE矩阵
			lineageTag: c4c26323-55f7-4ca3-bc24-693b9d4e20d4

		measure '8 平均关联销售额 已选中' = ```
				8
				/*
				平均关联销售额 已选中 = 
				/*
				功能：对于当前行的产品 A，分别计算它与每个选中关联产品（B/C/D...）的交集销售额，
				      然后对这些单个结果求平均值。
				      
				用法：放入矩阵/表格，与 [同时购买A和B的客户中_购买产品B的金额] 配合使用。
				*/
				
				// 1. 固定产品 A 的客户池（当前行上下文，不受后续迭代影响）
				VAR Acustomer = CALCULATETABLE(VALUES('订单表'[客户姓名]))
				
				// 2. 获取切片器上选中的所有关联产品（B、C、D...）
				VAR SelectedProducts = VALUES('关联产品表'[产品名称])
				
				RETURN
				    AVERAGEX(
				        SelectedProducts,                    // 逐个产品迭代：第一次 B，第二次 C...
				        VAR CurrentB = '关联产品表'[产品名称]  // 捕获当前迭代的产品名称
				
				        // 3. 单独计算 CurrentB 的客户池（强制单选，避免多选合并）
				        VAR Bcustomer = 
				            CALCULATETABLE(
				                VALUES('订单表'[客户姓名]),
				                USERELATIONSHIP('关联产品表'[产品名称], '订单表'[产品名称]),
				                ALL('产品表'),
				                '关联产品表'[产品名称] = CurrentB   // 关键：锁定单个产品
				            )
				
				        // 4. 产品 A 和 CurrentB 的交集客户
				        VAR CommonCustomers = NATURALINNERJOIN(Acustomer, Bcustomer)
				
				        // 5. 计算这些交集客户购买 CurrentB 的金额
				        //    此处显式传入 CurrentB 筛选，覆盖外部多选上下文
				        RETURN 
				            CALCULATE(
				                [关联产品B的销售额],
				                CommonCustomers,
				                '关联产品表'[产品名称] = CurrentB
				            )
				    )
				*/
				```
			formatString: 0
			displayFolder: 分析模型\基于购物篮数据的GE矩阵
			lineageTag: 79db7b75-e9aa-4422-a93f-8bbf2ce872aa

		measure '9 平均_所有产品的关联客户占比' = ```
				9
				/*
				平均_所有产品的关联客户占比 = 
				/*
				功能：针对当前关联产品切片器选中的产品（单选或多选），
				      遍历「产品表」中的每一个产品作为 A，
				      分别计算「同时购买 A 和选中关联产品的客户中，购买选中关联产品的金额」，
				      最后对所有产品 A 的结果求算术平均值。
				      
				用法：放入卡片图，或作为矩阵/表格的总计行度量值。
				      若放入矩阵行中，每行显示相同的整体平均值（类似总计效果）。
				      
				范围选择：
				  ALL('产品表')        → 产品表所有产品都参与平均（不受产品表切片器影响）
				  ALLSELECTED('产品表')→ 只平均当前可见的产品（受产品表切片器影响）
				  VALUES('产品表')     → 只平均当前上下文中有数据的产品（最严格）
				*/
				
				AVERAGEX(
				    ALL('产品表'[产品名称]),  -- 遍历产品表所有产品；改为 ALLSELECTED 则只算当前可见产品
				    [关联客户占比]
				)
				*/
				```
			formatString: 0
			displayFolder: 分析模型\基于购物篮数据的GE矩阵
			lineageTag: 9c64f934-f981-414b-91d3-f565775f6e5e

		measure '91 运行总和 可视化计算' =
				91
				/*
				运行总和 = RUNNINGSUM([同时购买A和B的客户中，购买产品B的金额])
				*/
			formatString: 0
			displayFolder: 分析模型\基于购物篮数据的GE矩阵
			lineageTag: e4cee50e-95cb-4729-9981-33842cb8d092

		measure '92 四象限配色' = ```
				92
				/*
				四象限配色 = 
				SWITCH(
				    TRUE(),
				    AND([同时购买A和B的客户中，购买产品B的金额]>=[平均_所有产品的关联销售额],[关联客户占比]>=[平均_所有产品的关联客户占比]),"#FF6440",
				    AND([同时购买A和B的客户中，购买产品B的金额]>=[平均_所有产品的关联销售额],[关联客户占比]<[平均_所有产品的关联客户占比]),"#FFBC00",
				    AND([同时购买A和B的客户中，购买产品B的金额]<[平均_所有产品的关联销售额],[关联客户占比]>=[平均_所有产品的关联客户占比]),"#00B74A",
				    AND([同时购买A和B的客户中，购买产品B的金额]<[平均_所有产品的关联销售额],[关联客户占比]<[平均_所有产品的关联客户占比]),"#7277D8"
				)
				*/
				```
			formatString: 0
			displayFolder: 分析模型\基于购物篮数据的GE矩阵
			lineageTag: 65a8c30d-bb52-4736-9c0e-258826a5f88f

		measure 1：变动成本 =
				"1M：变动成本"
				/*
				/*
				盈亏平衡分析是研究固定成本、变动成本、
				销售数量、销售价格与利润之间数量关系
				的一种方法，也被称为量本利分析，是企
				业进行价格制定、销售计划、盈利预测等
				经营活动的重要工具；
				假设某个产品预测计划中，有单位变动成
				本、前期固定投入和销售毛利率三个变量，
				在不考虑其他税费的情况下，达到什么销
				量才能实现盈利呢？
				参数：单位变动成本 = SELECTEDVALUE('参数_单位变动成本'[列：单位变动成本])
				参数：销量 = SELECTEDVALUE('参数_销量'[列：销量])
				*/
				[参数：单位变动成本] * [参数：销量]
				*/
			displayFolder: 分析模型\盈亏平衡分析
			lineageTag: 715035bf-0e34-415f-8e23-dd5176da79bc

		measure 2：总成本 =
				"2M：总成本"
				/*
				/*
				参数：单位变动成本 = SELECTEDVALUE('参数_单位变动成本'[列：单位变动成本])
				参数：销量 = SELECTEDVALUE('参数_销量'[列：销量])
				参数：固定成本 = SELECTEDVALUE('参数_固定成本'[列：固定成本])
				参数：毛利率 = SELECTEDVALUE('参数_毛利率'[列：毛利率])
				*/
				[参数：固定成本] + [1M：变动成本]
				*/
			displayFolder: 分析模型\盈亏平衡分析
			lineageTag: 1ec5cdf8-4775-4531-bdab-6ff974e1ee70

		measure 3：收入 = ```
				"3M：收入"
				/*
				/*
				收入 = 变动成本 + 毛利
				     = 变动成本 + (收入 × 毛利率)
				     = 变动成本 ÷ (1 - 毛利率)
				收入 = 售价 × 销量
				变动成本 = 单位变动成本 × 销量
				毛利 = 收入 - 变动成本 = 收入 × 毛利率
				毛利率 = 毛利 ÷ 收入
				公式推导：
				    毛利率 = (收入 - 变动成本) ÷ 收入
				       = 1 - (变动成本 ÷ 收入)
				    (变动成本 ÷ 收入) = 1 - 毛利率
				    收入 = 变动成本 - 变动成本 ÷ 毛利率
				        = 变动成本 ÷ (1 - 毛利率)
				    收入 = 毛利 + 变动成本 = 变动成本 + (收入 × 毛利率)
				*/
				DIVIDE( [1M：变动成本] , 1-[参数：毛利率] )
				*/
				
				```
			displayFolder: 分析模型\盈亏平衡分析
			lineageTag: 1ae6158e-d096-470b-ab31-c4d6b2b0b1ca

		measure 7：盈亏平衡销售量 = ```
				"7M：盈亏平衡销售量"
				/*
				SUMX(
				    ALL( '参数_销量' ),
				    IF([3M：收入] = [5M：盈亏平衡点]  , [参数：销量])
				)
				*/
				
				```
			displayFolder: 分析模型\盈亏平衡分析
			lineageTag: ea0e60aa-a73e-4e51-bd47-c9b3933973ca

		measure 4：利润 = ```
				"4M：利润"
				/*
				[3M：收入] - [2M：总成本]
				*/
				
				```
			displayFolder: 分析模型\盈亏平衡分析
			lineageTag: 4af7e2ef-4eb9-4c3d-904b-2dcd1cc49430

		measure 5：盈亏平衡点 = ```
				"5M：盈亏平衡点"
				/*
				/*
				关键是盈亏平衡点的确定，直观的逻辑是收入曲线和成本曲线的交叉点，也就是利润为0对应的点，但在实际情况中，可能并不存在利润正好等于0的点，所以这里将盈亏平衡点的逻辑定义为利润非负的最小值所对应的点。
				*/
				-- 盈亏平衡点的计算逻辑，迭代每一个销量对应的利润，并返回利润非负的最小值
				VAR _bep = MINX( ALL('参数_销量'),IF([4M：利润] > 0 , [4M：利润]))
				// 返回盈亏平衡点对应的收入
				RETURN IF([4M：利润] = _bep , [3M：收入] ) 
				*/
				
				```
			displayFolder: 分析模型\盈亏平衡分析
			lineageTag: 527de099-0d00-45e2-820c-b711a94c59a1

		measure 6：盈亏平衡收入 = ```
				"6M：盈亏平衡收入"
				/*
				SUMX( ALL( '参数_销量' ) , [5M：盈亏平衡点] )
				*/
				
				```
			displayFolder: 分析模型\盈亏平衡分析
			lineageTag: 23a5c15c-1f48-4f26-9410-8af4d1cf4267

		measure '1.CONTAINSSTRING：信息函数' =
				1
				/*
				功能：检查一个字符串是否包含另一个字符串（不区分大小写）。
				CONTAINSSTRING(<文本>, <查找的文本>)
				✅ 不区分大小写（例如："A" 和 "a" 视为相同）
				✅ 支持通配符：?（单个字符）和 *（多个字符）：
				// 查找类似 "A-123" 格式的产品代码
				CONTAINSSTRING(Products[Code], "A-???")  // 匹配 A-123, A-ABC, A-X1Y
				// * 表示任意长度的任意字符
				CONTAINSSTRING("apple", "*pp*")   // TRUE - 任何包含 "pp" 的字符串
				CONTAINSSTRING("apple", "a*e")     // TRUE - 以 "a" 开头，以 "e" 结尾
				CONTAINSSTRING("apple", "*")       // TRUE - 总是返回 TRUE
				函数                     区分大小写    通配符支持   功能说明
				CONTAINSSTRING​          ❌ 否        ✅ 是       检查字符串是否包含子字符串
				CONTAINSSTRINGEXACT     ✅ 是       ✅ 是       区分大小写的版本
				SEARCH                  ❌ 否       ✅ 是       返回子字符串位置（类似 CONTAINSSTRING，但返回数字）
				FIND                    ✅ 是       ❌ 否       区分大小写，返回子字符串位置
				*/
			formatString: 0
			displayFolder: 开发复用\常用函数
			lineageTag: 42f46967-a86f-4a2a-8e55-2ac59506e87c

		measure 判断x轴是否落于全局筛选之中_timeframe（日/周/月/季/年） = ```
				
				/*
				// ========================================
				// 度量值: IsTimeFrameVisible
				// Display Folder: Sales Trend
				// 用途: 判断柱形图/趋势图 X 轴当前遍历的 timeframe（日/周/月/季/年）
				//       是否落在起止切片器选定的范围内（同粒度 + Key 在 [MinKey, MaxKey] 区间）
				// 返回: 1（显示）或 0（隐藏）
				// 依赖: Slicer_Time_Frame[TimeFrame_ID, TimeFrame_Key],
				//       Slicer_Time_Frame_Min[TimeFrame_ID, TimeFrame_Key, TimeFrame_Value],
				//       Slicer_Time_Frame_Max[TimeFrame_ID, TimeFrame_Key, TimeFrame_Value]
				// 使用方式: 作为柱形图/趋势图 X 轴（Slicer_Time_Frame）的视觉对象级别筛选器
				//           筛选条件: IsTimeFrameVisible = 1
				// 设计说明:
				//   1. 粒度一致性校验：X 轴当前行粒度必须与 Min/Max 切片器选择的粒度一致
				//      （Min/Max 切片器应受同一粒度选择器联动，保持同粒度）
				//   2. Key 范围校验：同粒度下比较 TimeFrame_Key，确保 X 轴柱子在 [MinKey, MaxKey] 区间
				//   3. 若 Min/Max 未选择，默认显示 X 轴主表全部同粒度行（取主表 Min/Max Key）
				// ========================================
				    // ── 步骤1：获取 X 轴当前行的粒度与 Key ──
				    VAR __CurrentTimeFrameID = SELECTEDVALUE(Slicer_Time_Frame[TimeFrame_ID])
				    VAR __CurrentKey = SELECTEDVALUE(Slicer_Time_Frame[TimeFrame_Key])
				    // ── 步骤2：获取起止切片器选定的粒度 ──
				    VAR __MinTimeFrameID = SELECTEDVALUE(Slicer_Time_Frame_Min[TimeFrame_ID])
				    VAR __MaxTimeFrameID = SELECTEDVALUE(Slicer_Time_Frame_Max[TimeFrame_ID])
				    // ── 步骤3：粒度一致性校验 ──
				    // X 轴当前行粒度必须与起止切片器选择的粒度一致，才参与 Key 比较
				    VAR __IsSameGranularity =
				        NOT ISBLANK(__CurrentTimeFrameID)
				        && __CurrentTimeFrameID = __MinTimeFrameID
				        && __CurrentTimeFrameID = __MaxTimeFrameID
				    // ── 步骤4：获取起止切片器选定的 Key（同粒度下比较）──
				    // 若未选择，默认取 X 轴主表的最小/最大 Key，确保全部显示
				    VAR __MinKey =
				        IF(
				            ISFILTERED(Slicer_Time_Frame_Min[TimeFrame_Value]),
				            MIN(Slicer_Time_Frame_Min[TimeFrame_Key]),
				            MIN(Slicer_Time_Frame[TimeFrame_Key])
				        )
				    VAR __MaxKey =
				        IF(
				            ISFILTERED(Slicer_Time_Frame_Max[TimeFrame_Value]),
				            MAX(Slicer_Time_Frame_Max[TimeFrame_Key]),
				            MAX(Slicer_Time_Frame[TimeFrame_Key])
				        )
				    // ── 步骤5：判断当前 Key 是否在 [MinKey, MaxKey] 区间内 ──
				    RETURN
				        IF(
				            NOT __IsSameGranularity, 0,
				            IF(
				                __CurrentKey >= __MinKey && __CurrentKey <= __MaxKey,
				                1,  // 在范围内：柱子显示
				                0   // 不在范围内：柱子隐藏
				            )
				        )
				*/
				
				```
			formatString: 0
			displayFolder: 开发复用\筛选相关
			lineageTag: afaee6b5-5670-4bf5-957c-a949ec2cb7e6

		measure 换行符UNICHAR(10) = ```
				" "
				/*
				UNICHAR(32)​   普通空格​ (Space)                             键盘上打的空格。在 HTML / Power BI 渲染中受"空白折叠"规则限制，多个连续空格会被合并成 1 个。
				UNICHAR(160)​ 不换行空格​ (Non-breaking Space, &nbsp;)      专门用来强制保留空格的字符。HTML 不会把它折叠，多个就显示多个，且不会自动换行。是你当前形状 Tooltip 里唯一能用的"空格"。
				UNICHAR(10)​  换行符​ (Line Feed, LF)                       相当于代码里的 \n。在 Power BI 的卡片图、报表页面 Tooltip（开启 Word wrap）中能正常换行；但在形状/按钮的 Action Tooltip​ 中会被直接剥除。
				UNICHAR(13)​  回车符​ (Carriage Return, CR)                 相当于代码里的 \r。通常和 UNICHAR(10) 搭配写成 UNICHAR(13) & UNICHAR(10)（即 Windows 的 CRLF 换行），但在 Power BI 默认 Tooltip 里同样基本无效。
				CHAR(8203) = U+200B 零宽空格，肉眼不可见但占字符位，是数仓里导致 DISTINCT 虚高、JOIN 漏匹配、GROUP BY 多出空壳分组 的头号隐形元凶。
				*/
				// -- 第一行标题
				// "TAR ACH% display rules" & 
				// -- 尝试换行 + 用非断行空格撑开一段距离
				// UNICHAR(10) & REPT(UNICHAR(160), 86) & 
				// -- 正文内容（如果不需要英文引号，把 ""-"" 改回 - 即可）
				// "TAR ACH% is shown as ""-"" for Day and Week, for Timeframes not applicable to the metric, or when target data is unavailable for the selected period."
				```
			displayFolder: 开发复用\字符相关
			lineageTag: 1c648c57-ef95-42a9-98cc-be7e43d1f8cd

		measure 切片器标题_#252423: =
				
				"#252423"
			displayFolder: 开发复用\颜色格式
			lineageTag: f6a56f13-993e-4dc9-af73-6f9921078da0

		measure 页面导航填充颜色_禁用 = "#DADEE3"
			displayFolder: 页面导航
			lineageTag: d50f5670-d13c-4ba9-be3a-4e1cc9f3cf57

		column Column
			isHidden
			formatString: 0
			lineageTag: 01708961-56cd-4703-9278-4f7a22a43adc
			summarizeBy: sum
			isNameInferred
			sourceColumn: [Column]

			annotation SummarizationSetBy = Automatic

		partition A_资源库 = calculated
			mode: import
			source = Row("Column", BLANK())

		annotation PBI_Id = 8000accb53d0435ab562edffc2cc1ed6

		annotation 436ba87b-9c83-4389-a31b-ebd06a36be98 = {"Expression":""}

