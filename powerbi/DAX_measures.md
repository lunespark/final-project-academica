# DAX-меры для отчёта

Ниже - все меры по модели данных, с указанием, на какой странице дашборда они используются.

## Модель данных

Связи (star-ish schema):

```
public_orders[client_id]          -> public_clients[client_id]
public_orders[order_status_id]    -> public_order_status[status_id]
public_sales[order_id]            -> public_orders[order_id]
public_sales[item_id]             -> public_items[item_id]
public_sales[item_id]             -> nomenclature_reference[item_id]
public_stocks[item_id]            -> public_items[item_id]
public_stocks[warehouse_id]       -> public_wb[warehouse_id]
public_revenue_wb[warehouse_id]   -> public_wb[warehouse_id]
public_staff[warehouse_id]        -> public_wb[warehouse_id]
tariffs_and_shipping[region]      -> public_clients[region]   (через region как ключ)
```

## Базовые меры

```DAX
Total Sales =
    SUM ( public_sales[sale_amount] )

Total Cost =
    SUMX (
        public_sales,
        public_sales[quantity] * RELATED ( public_items[price] )
    )

Profit =
    [Total Sales] - [Total Cost]

Profit Margin % =
    DIVIDE ( [Profit], [Total Sales], 0 )
```

Применяются на стр. 1 (KPI-карточки Total Sales / Cost / Profit / Margin).

## Средний чек и количество заказов

```DAX
Orders Count =
    DISTINCTCOUNT ( public_orders[order_id] )

Average Order Value =
    DIVIDE ( [Total Sales], [Orders Count], 0 )
```

Стр. 1 (AOV), стр. 3 (AOV по регионам).

## Возвраты и отмены

```DAX
Returned Orders =
    CALCULATE (
        [Orders Count],
        public_order_status[status_name] = "Returned"
    )

Canceled Orders =
    CALCULATE (
        [Orders Count],
        public_order_status[status_name] = "Canceled"
    )

Returns Rate % =
    DIVIDE ( [Returned Orders], [Orders Count], 0 )

Cancel Rate % =
    DIVIDE ( [Canceled Orders], [Orders Count], 0 )
```

Стр. 5 (инсайт про возвраты), slicer на стр. 1.

## Логистика

```DAX
Warehouse Revenue =
    SUM ( public_revenue_wb[revenue_amount] )

Shipping Cost Total =
    SUMX (
        tariffs_and_shipping,
        tariffs_and_shipping[base_tariff] + tariffs_and_shipping[additional_costs]
    )

Shipping to Revenue Ratio % =
    DIVIDE ( [Shipping Cost Total], [Warehouse Revenue], 0 )

Stock Quantity =
    SUM ( public_stocks[quantity_in_stock] )
```

Стр. 2 (KPI + heatmap остатков).

## Клиенты и регионы

```DAX
Clients Count =
    DISTINCTCOUNT ( public_clients[client_id] )

New Clients (Month) =
    CALCULATE (
        [Clients Count],
        DATESBETWEEN (
            public_clients[registration_date],
            STARTOFMONTH ( public_clients[registration_date] ),
            ENDOFMONTH  ( public_clients[registration_date] )
        )
    )
```

Стр. 3 (динамика регистраций).

## Сотрудники

```DAX
Staff Count =
    COUNTROWS ( public_staff )

Salary Fund =
    SUM ( public_staff[salary] )

Average Salary =
    DIVIDE ( [Salary Fund], [Staff Count], 0 )

Revenue per Employee =
    DIVIDE ( [Warehouse Revenue], [Staff Count], 0 )
```

Стр. 4.

## Меры времени (опционально)

```DAX
Sales Last Year =
    CALCULATE ( [Total Sales], SAMEPERIODLASTYEAR ( 'Date'[Date] ) )

Sales YoY % =
    DIVIDE (
        [Total Sales] - [Sales Last Year],
        [Sales Last Year],
        0
    )
```

Нужны при наличии календарной таблицы `Date`. В текущем датасете продажи идут один год (2024-2025), поэтому YoY считается частично и в отчёте не показан.

## M-queries (Power Query)

Источник - MySQL 49.13.21.61, порт 3306, пользователь student, БД Student. Пример загрузки таблицы (M):

```m
let
    Source = MySQL.Database("49.13.21.61:3306", "Student", [ReturnSingleDatabase=true]),
    public_sales = Source{[Name="public_sales"]}[Data],
    #"Changed Type" = Table.TransformColumnTypes(public_sales,{
        {"sale_id", Int64.Type},
        {"order_id", Int64.Type},
        {"sale_date", type date},
        {"item_id", Int64.Type},
        {"quantity", Int64.Type},
        {"sale_amount", type number}
    })
in
    #"Changed Type"
```

Аналогично для остальных 15 таблиц (меняется только Name).
