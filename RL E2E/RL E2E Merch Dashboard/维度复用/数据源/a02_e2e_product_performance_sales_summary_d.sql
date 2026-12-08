let
    源 = Odbc.Query(DBConnection, 
    "select 
*,
    CASE 
    WHEN product_type rlike '[0-9]{2}$' THEN 
        concat(
            substr(product_type, 1, length(product_type) - 2), 
            lpad(cast(cast(substr(product_type, length(product_type) - 1, 2) as int) + 1 as string), 2, '0')
        )
    ELSE 
        product_type 
END AS product_type_prev
FROM " & ADS & ".a02_e2e_product_performance_sales_summary_d
WHERE platform IN ('JD', 'TM', 'RLE', 'DY');"),
    更改的类型 = Table.TransformColumnTypes(源,{{"data_date", type date}})
in
    更改的类型