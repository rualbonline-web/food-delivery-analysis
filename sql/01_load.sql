-- =====================================================================
-- 01_load.sql — створення таблиць і завантаження 9 CSV у SQLite
-- Проєкт «ЇжаПоруч», блок 2, завдання 2.1
--
-- Як запустити (з кореня репозиторію):
--   sqlite3 food_delivery.db < sql/01_load.sql
-- У DB Browser for SQLite / DBeaver / sqliteonline: виконати CREATE TABLE,
-- потім File → Import → CSV у вже створені таблиці (перший рядок — заголовки),
-- потім блок UPDATE … NULLIF і перевірки нижче.
--
-- Типи в SQLite. Окремого типу DATE немає: дати зберігаються як текст
-- ISO-8601 ('2024-01-01', '2024-01-01 10:22:54'), і з ним працюють
-- функції date(), strftime(), julianday(). Тип DATE / TIMESTAMP у CREATE
-- TABLE лишаю як документацію: так видно, що колонка — дата.
--
-- Ключі. PRIMARY KEY для orders і customers не оголошено: у сирих даних
-- є повні дублікати (140 і 25 рядків), і імпорт упав би. Дублікати
-- прибираємо в 02_quality_checks.sql. FOREIGN KEY теж не оголошено:
-- у SQLite вони за замовчуванням не перевіряються, а порожній courier_id
-- у скасованих замовленнях зламав би імпорт у DB Browser (там перевірка
-- ввімкнена). Зв'язки — на ER-діаграмі (docs/er_diagram.png), цілісність
-- перевіряємо запитами в 02.
-- =====================================================================

DROP TABLE IF EXISTS orders;
DROP TABLE IF EXISTS customers;
DROP TABLE IF EXISTS restaurants;
DROP TABLE IF EXISTS couriers;
DROP TABLE IF EXISTS cities;
DROP TABLE IF EXISTS weather_daily;
DROP TABLE IF EXISTS marketing_spend;
DROP TABLE IF EXISTS ab_test_sessions;
DROP TABLE IF EXISTS new_orders;

CREATE TABLE cities (
    city            TEXT PRIMARY KEY,
    region          TEXT,
    latitude        REAL,
    longitude       REAL,
    population_k    INTEGER,          -- населення, тис.
    launch_date     DATE
);

CREATE TABLE restaurants (
    restaurant_id     TEXT PRIMARY KEY,
    restaurant_name   TEXT,
    city              TEXT,           -- FK → cities.city
    cuisine           TEXT,
    price_level       INTEGER,        -- 1–3
    avg_prep_time_min REAL,           -- заявлений середній час приготування
    commission_rate   REAL,           -- частка від subtotal_uah
    partner_since     DATE
);

CREATE TABLE couriers (
    courier_id      TEXT PRIMARY KEY,
    city            TEXT,             -- FK → cities.city
    vehicle_type    TEXT,             -- bike / scooter / car
    employment_type TEXT,             -- full-time / part-time
    hire_date       DATE,
    courier_age     INTEGER
);

CREATE TABLE customers (
    customer_id         TEXT,         -- логічний PK (у сирих даних 25 дублікатів)
    signup_date         DATE,
    city                TEXT,         -- різне написання, виправляємо в 02
    age                 INTEGER,
    gender              TEXT,
    acquisition_channel TEXT,
    device_os           TEXT,
    loyalty_member      INTEGER       -- 1 / 0
);

CREATE TABLE orders (
    order_id          TEXT,           -- логічний PK (у сирих даних 140 дублікатів)
    customer_id       TEXT,           -- FK → customers
    restaurant_id     TEXT,           -- FK → restaurants
    courier_id        TEXT,           -- FK → couriers (NULL у частини скасованих)
    order_datetime    TIMESTAMP,
    platform          TEXT,
    payment_method    TEXT,
    items_count       INTEGER,
    subtotal_uah      REAL,
    discount_uah      REAL,
    delivery_fee_uah  REAL,
    total_uah         REAL,
    tip_uah           INTEGER,
    promo_code        TEXT,
    distance_km       REAL,
    status            TEXT,           -- delivered / cancelled
    cancel_reason     TEXT,
    prep_time_min     REAL,
    promised_time_min REAL,
    delivery_time_min REAL,
    customer_rating   REAL            -- 1–5, ставлять не всі
);

CREATE TABLE weather_daily (
    date             DATE,
    city             TEXT,
    condition        TEXT,            -- clear / cloudy / rain / snow
    temp_c           REAL,
    precipitation_mm REAL,
    PRIMARY KEY (city, date)          -- складений ключ
);

CREATE TABLE marketing_spend (
    month     DATE,                   -- перший день місяця
    city      TEXT,
    channel   TEXT,
    spend_uah REAL,
    PRIMARY KEY (month, city, channel)
);

CREATE TABLE ab_test_sessions (
    session_id        TEXT PRIMARY KEY,
    customer_id       TEXT,
    session_datetime  TIMESTAMP,
    test_group        TEXT,           -- control / treatment
    device_os         TEXT,
    city              TEXT,
    checkout_time_sec REAL,
    converted         INTEGER,        -- 1 / 0
    order_value_uah   REAL            -- лише для converted = 1
);

CREATE TABLE new_orders (
    order_id          TEXT PRIMARY KEY,
    customer_id       TEXT,
    restaurant_id     TEXT,
    courier_id        TEXT,
    order_datetime    TIMESTAMP,
    platform          TEXT,
    items_count       INTEGER,
    distance_km       REAL,
    promised_time_min REAL
);

-- Імпорт (команди консольного клієнта sqlite3, версія 3.32+).
-- Порядок: спершу довідники, потім таблиці, що на них посилаються.
.import --csv --skip 1 data/cities.csv cities
.import --csv --skip 1 data/restaurants.csv restaurants
.import --csv --skip 1 data/couriers.csv couriers
.import --csv --skip 1 data/customers.csv customers
.import --csv --skip 1 data/orders.csv orders
.import --csv --skip 1 data/weather_daily.csv weather_daily
.import --csv --skip 1 data/marketing_spend.csv marketing_spend
.import --csv --skip 1 data/ab_test_sessions.csv ab_test_sessions
.import --csv --skip 1 data/new_orders.csv new_orders

-- Порожні клітинки CSV імпортуються як порожній рядок '', а не NULL.
-- Без цього COUNT(col), AVG(col) і IS NULL рахували б неправильно.
UPDATE orders SET
    courier_id        = NULLIF(courier_id, ''),
    promo_code        = NULLIF(promo_code, ''),
    cancel_reason     = NULLIF(cancel_reason, ''),
    prep_time_min     = NULLIF(prep_time_min, ''),
    delivery_time_min = NULLIF(delivery_time_min, ''),
    customer_rating   = NULLIF(customer_rating, '');
UPDATE customers SET
    age    = NULLIF(age, ''),
    gender = NULLIF(gender, '');
UPDATE couriers SET vehicle_type = NULLIF(vehicle_type, '');
UPDATE ab_test_sessions SET order_value_uah = NULLIF(order_value_uah, '');

-- ---------------------------------------------------------------------
-- Перевірка 1. Кількість рядків має збігатися з аркушем README в Excel.
-- ---------------------------------------------------------------------
SELECT 'orders' AS table_name, COUNT(*) AS rows_loaded, 55078 AS rows_expected FROM orders
UNION ALL SELECT 'customers',        COUNT(*), 7025  FROM customers
UNION ALL SELECT 'restaurants',      COUNT(*), 186   FROM restaurants
UNION ALL SELECT 'couriers',         COUNT(*), 375   FROM couriers
UNION ALL SELECT 'cities',           COUNT(*), 5     FROM cities
UNION ALL SELECT 'weather_daily',    COUNT(*), 3798  FROM weather_daily
UNION ALL SELECT 'marketing_spend',  COUNT(*), 480   FROM marketing_spend
UNION ALL SELECT 'ab_test_sessions', COUNT(*), 32000 FROM ab_test_sessions
UNION ALL SELECT 'new_orders',       COUNT(*), 300   FROM new_orders;
-- Результат:
--   table_name       | rows_loaded | rows_expected
--   orders           | 55078       | 55078
--   customers        | 7025        | 7025
--   restaurants      | 186         | 186
--   couriers         | 375         | 375
--   cities           | 5           | 5
--   weather_daily    | 3798        | 3798
--   marketing_spend  | 480         | 480
--   ab_test_sessions | 32000       | 32000
--   new_orders       | 300         | 300

-- ---------------------------------------------------------------------
-- Перевірка 2. Типи: числа мають зберігатися як integer/real, дати — як
-- text у форматі ISO. typeof() показує фактичний тип значення.
-- ---------------------------------------------------------------------
SELECT typeof(order_datetime)  AS order_datetime,
       typeof(subtotal_uah)    AS subtotal_uah,
       typeof(total_uah)       AS total_uah,
       typeof(distance_km)     AS distance_km,
       typeof(items_count)     AS items_count,
       typeof(courier_id)      AS courier_id,
       typeof(customer_rating) AS customer_rating,
       COUNT(*)                AS rows_cnt
FROM orders
GROUP BY 1, 2, 3, 4, 5, 6, 7
ORDER BY rows_cnt DESC;
-- Результат:
--   order_datetime | subtotal_uah | total_uah | distance_km | items_count | courier_id | customer_rating | rows_cnt
--   text           | real         | real      | real        | integer     | text       | null            | 31103
--   text           | real         | real      | real        | integer     | text       | real            | 23631
--   text           | real         | real      | real        | integer     | null       | null            | 344
