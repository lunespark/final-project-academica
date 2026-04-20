-- финальный проект, блок SQL
-- mysql 8

create database if not exists final_project default charset utf8mb4;
use final_project;


-- таблица с клиентами
drop table if exists customer_info_raw;
create table customer_info_raw (
    id_client              bigint primary key,
    total_amount           decimal(14,2),
    gender                 varchar(8),
    age                    int,
    count_city             int,
    response_communcation  tinyint,
    communication_3month   tinyint,
    tenure                 int
);


-- таблица с транзакциями (одна строка = позиция чека)
drop table if exists transactions_raw;
create table transactions_raw (
    date_new        varchar(10),     -- приходит как dd/mm/yyyy, потом распарсим
    id_check        bigint,
    id_client       bigint,
    count_products  decimal(12,3),
    sum_payment     decimal(14,2)
);

create index ix_tx_client on transactions_raw(id_client);
create index ix_tx_check  on transactions_raw(id_check);


-- грузим из csv (если local_infile выключен - импортнуть через dbeaver)
-- set global local_infile = 1;

load data local infile '/Users/aldiyar_k/Desktop/academica/final-project/customer_info.xlsx - QUERY_FOR_ABT_CUSTOMERINFO_0002.csv'
into table customer_info_raw
fields terminated by ',' optionally enclosed by '"'
lines terminated by '\n'
ignore 1 lines
(id_client, total_amount, gender, age, count_city,
 response_communcation, communication_3month, tenure);

load data local infile '/Users/aldiyar_k/Desktop/academica/final-project/transactions_info.xlsx - TRANSACTIONS (1).csv'
into table transactions_raw
fields terminated by ',' optionally enclosed by '"'
lines terminated by '\n'
ignore 1 lines
(date_new, id_check, id_client, count_products, sum_payment);


-- проверим что прогрузилось
select count(*) from customer_info_raw;
select count(*) from transactions_raw;


-- в транзакциях один чек размазан на много строк
-- надо схлопнуть до уровня чека

drop view if exists v_tx;
create view v_tx as
select
    str_to_date(date_new, '%d/%m/%Y') as dt,
    id_check,
    id_client,
    count_products,
    sum_payment
from transactions_raw;


drop view if exists v_check_level;
create view v_check_level as
select
    id_client,
    id_check,
    min(dt)             as dt,
    sum(count_products) as products_cnt,
    sum(sum_payment)    as check_amt
from v_tx
group by id_client, id_check;


-- собираю витрину на клиента (ABT)
-- к инфе о клиенте добавляю агрегаты по чекам
drop table if exists abt_customer;
create table abt_customer as
select
    c.id_client,
    c.total_amount,
    c.gender,
    c.age,
    c.count_city,
    c.response_communcation,
    c.communication_3month,
    c.tenure,

    count(t.id_check)                as checks_cnt,
    coalesce(sum(t.check_amt), 0)    as sum_payment_total,
    avg(t.check_amt)                 as avg_check_amt,
    coalesce(sum(t.products_cnt), 0) as products_total,
    avg(t.products_cnt)              as avg_products_per_check,

    min(t.dt) as first_purchase_dt,
    max(t.dt) as last_purchase_dt,
    case when max(t.dt) is null then null
         else datediff(curdate(), max(t.dt))
    end       as recency_days
from customer_info_raw c
left join v_check_level t on t.id_client = c.id_client
group by
    c.id_client, c.total_amount, c.gender, c.age, c.count_city,
    c.response_communcation, c.communication_3month, c.tenure;

alter table abt_customer add primary key (id_client);


-- проверки

-- число клиентов в источнике и в витрине (должно совпасть)
select 'src' as t, count(*) from customer_info_raw
union all
select 'abt', count(*) from abt_customer;

-- клиенты без транзакций
select count(*) from abt_customer where checks_cnt = 0;

-- отрицательных сумм быть не должно
select * from abt_customer
where sum_payment_total < 0 or checks_cnt < 0
limit 20;

-- диапазон дат
select min(dt), max(dt), count(*) from v_tx;

-- дубли по клиенту
select id_client, count(*) c
from customer_info_raw
group by id_client
having c > 1;
