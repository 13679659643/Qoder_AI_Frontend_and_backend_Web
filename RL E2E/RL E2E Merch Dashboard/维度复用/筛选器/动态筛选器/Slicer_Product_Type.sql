let
    源 = Odbc.Query(DBConnection, 
    "
select distinct product_type,
    CASE 
    WHEN product_type rlike '[0-9]{2}$' THEN 
        concat(
            substr(product_type, 1, length(product_type) - 2), 
            lpad(cast(cast(substr(product_type, length(product_type) - 1, 2) as int) + 1 as string), 2, '0')
        )
    ELSE 
        product_type 
END AS product_type_prev
 from " & ADS & ".a02_e2e_product_performance_sales_summary_d
WHERE product_type IS NOT NULL
;")
in
    源