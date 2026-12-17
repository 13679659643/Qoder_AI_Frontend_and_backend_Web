SELECT
    `etl_time`, -- etl时间
    `timeframe_id` AS `TimeFrame_ID`, -- 时间框架ID
    `timeframe_label` AS `TimeFrame_Label`, -- 时间框架标签
    `timeframe_sort` AS `TimeFrame_Sort`, -- 时间框架排序
    `timeframe_value` AS `TimeFrame_Value`, -- 当前时间段名称
    `timeframe_key` AS `TimeFrame_Key`, -- 当前时间段Key
    `id_sort` AS `ID_Sort`, -- ID排序
    `timeframe_min` AS `TimeFrame_Min`, -- 当前时间段起始自然日
    `timeframe_max` AS `TimeFrame_Max`, -- 当前时间段结束自然日
    `ly_timeframe_value` AS `TimeFrame_Value_LY`, -- 去年同期时间段名称
    `ly_timeframe_key` AS `TimeFrame_Key_LY`, -- 去年同期时间段Key
    `ly_timeframe_min` AS `TimeFrame_Min_LY`, -- 去年同期起始自然日
    `ly_timeframe_max` AS `TimeFrame_Max_LY` -- 去年同期结束自然日
FROM 
	    indep_rl_dim.dim_t00_bi_fiscal_calendar
        ORDER BY ID_Sort DESC



let
    源 = Odbc.Query("dsn=bytehouse_rl", 
    "
    SELECT
    `etl_time`, -- etl时间
    `timeframe_id` AS `TimeFrame_ID`, -- 时间框架ID
    `timeframe_label` AS `TimeFrame_Label`, -- 时间框架标签
    `timeframe_sort` AS `TimeFrame_Sort`, -- 时间框架排序
    `timeframe_value` AS `TimeFrame_Value`, -- 当前时间段名称
    `timeframe_key` AS `TimeFrame_Key`, -- 当前时间段Key
    `id_sort` AS `ID_Sort`, -- ID排序
    `timeframe_min` AS `TimeFrame_Min`, -- 当前时间段起始自然日
    `timeframe_max` AS `TimeFrame_Max`, -- 当前时间段结束自然日
    `ly_timeframe_value` AS `TimeFrame_Value_LY`, -- 去年同期时间段名称
    `ly_timeframe_key` AS `TimeFrame_Key_LY`, -- 去年同期时间段Key
    `ly_timeframe_min` AS `TimeFrame_Min_LY`, -- 去年同期起始自然日
    `ly_timeframe_max` AS `TimeFrame_Max_LY` -- 去年同期结束自然日
FROM 
	    indep_rl_dim.dim_t00_bi_fiscal_calendar t1
WHERE (t1.`TimeFrame_ID` = 'Day' AND t1.`timeframe_value` >='2025-01-01' AND t1.`timeframe_value` < CURDATE() AND t1.`timeframe_max` < CURDATE()) 
OR (t1.`TimeFrame_ID` = 'Week' AND t1.`TimeFrame_Key` >=202540 AND t1.`timeframe_max` < CURDATE())
OR (t1.`TimeFrame_ID` = 'Month' AND t1.`TimeFrame_Key` >=202510 AND t1.`timeframe_max` < CURDATE())
OR (t1.`TimeFrame_ID` = 'Quarter' AND t1.`TimeFrame_Key` >=202504 AND t1.`timeframe_max` < CURDATE())
OR (t1.`TimeFrame_ID` = 'Year' AND t1.`TimeFrame_Key` >=2025 AND t1.`timeframe_max` < CURDATE())
ORDER BY ID_Sort DESC
    ")
in
    源

Day\Week\Month\Quarter\Year
数据样式（含 LY 字段）：
TimeFrame_ID	TimeFrame_Label	TimeFrame_Sort	TimeFrame_Value	TimeFrame_Key	ID_Sort	    TimeFrame_Min	TimeFrame_Max	TimeFrame_Value_LY	TimeFrame_Key_LY	TimeFrame_Min_LY	TimeFrame_Max_LY
Week	        周	            2	            2026 Week14	    202614	        10130700	 2025-06-29	    2025-07-05	     2025 Week14	    202514	            2024-06-30	        2024-07-06
Week	        周	            2	            2025 Week45	    202545	        10127250	 2025-02-02	    2025-02-08	     2024 Week45	    202445	            2024-02-04	        2024-02-10
Day	            天	            1	            2025-01-01	    20250101	    20250101	 2025-01-01	    2025-01-01	     2024-01-01	        20240101	        2024-01-01	        2024-01-01
Day	            天	            1	            2025-01-02	    20250102	    20250102	 2025-01-02	    2025-01-02	     2024-01-02	        20240102	        2024-01-02	        2024-01-02
Quarter	        季	            4	            2026 Q3	        202603	        202603	     2025-09-28	    2025-12-27	     2025 Q3	        202503	            2024-09-29	        2024-12-28
Year	        年	            5	            2026	        2026	        2026	     2025-03-30	    2026-03-28	     2025	            2025	            2024-03-31	        2025-03-29
Month	        月	            3	            2026-10	        202610	        2026100	     2025-12-28	    2026-01-24	     2025-10	        202510	            2024-12-29	        2025-01-25