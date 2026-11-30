-- =====================================================================
-- 02_quality_checks.sql — перевірки якості (2.3) і чисті дані (2.4)
-- Проєкт «ЇжаПоруч», блок 2. СУБД: SQLite.
-- Під кожним запитом — фактичний результат і висновок.
-- =====================================================================


-- =====================================================================
-- 2.3.1. Скільки NULL у кожній колонці orders і customers
-- COUNT(*) рахує всі рядки, COUNT(col) — лише непорожні.
-- =====================================================================
SELECT COUNT(*)                            AS total_rows,
       COUNT(*) - COUNT(courier_id)        AS courier_id_nulls,
       COUNT(*) - COUNT(promo_code)        AS promo_code_nulls,
       COUNT(*) - COUNT(cancel_reason)     AS cancel_reason_nulls,
       COUNT(*) - COUNT(prep_time_min)     AS prep_time_nulls,
       COUNT(*) - COUNT(delivery_time_min) AS delivery_time_nulls,
       COUNT(*) - COUNT(customer_rating)   AS rating_nulls,
       SUM(status = 'cancelled')           AS cancelled_orders
FROM orders;
-- Результат:
--   total_rows | courier_id_nulls | promo_code_nulls | cancel_reason_nulls | prep_time_nulls | delivery_time_nulls | rating_nulls | cancelled_orders
--   55078      | 344              | 44091            | 52829               | 2249            | 2249                | 31447        | 2249
-- Висновок: в інших 15 колонках orders пропусків немає. Пропуски в
-- prep_time і delivery_time = кількості скасованих (2 249): це норма.

-- Звідки беруться пропуски: розбивка за статусом.
SELECT status,
       COUNT(*)                            AS orders_cnt,
       COUNT(*) - COUNT(courier_id)        AS courier_id_nulls,
       COUNT(*) - COUNT(delivery_time_min) AS delivery_time_nulls,
       COUNT(*) - COUNT(cancel_reason)     AS cancel_reason_nulls,
       COUNT(*) - COUNT(customer_rating)   AS rating_nulls
FROM orders
GROUP BY status;
-- Результат:
--   status    | orders_cnt | courier_id_nulls | delivery_time_nulls | cancel_reason_nulls | rating_nulls
--   cancelled | 2249       | 344              | 2249                | 0                   | 2249
--   delivered | 52829      | 0                | 0                   | 52829               | 29198
-- Висновок: усі пропуски courier_id, часу і причини логічні: вони є лише
-- там, де мають бути. У скасованих немає жодної оцінки. Без оцінки
-- ≈ 55% доставлених: оцінку ставлять не всі, це норма.

SELECT COUNT(*)                     AS total_rows,
       COUNT(*) - COUNT(signup_date) AS signup_date_nulls,
       COUNT(*) - COUNT(city)        AS city_nulls,
       COUNT(*) - COUNT(age)         AS age_nulls,
       COUNT(*) - COUNT(gender)      AS gender_nulls,
       COUNT(*) - COUNT(acquisition_channel) AS channel_nulls,
       COUNT(*) - COUNT(device_os)   AS device_nulls,
       COUNT(*) - COUNT(loyalty_member) AS loyalty_nulls
FROM customers;
-- Результат:
--   total_rows | signup_date_nulls | city_nulls | age_nulls | gender_nulls | channel_nulls | device_nulls | loyalty_nulls
--   7025       | 0                 | 0          | 382       | 563          | 0             | 0            | 0
-- Висновок: пропуски є лише в age і gender — це помилки збору даних.
-- Рішення: age залишаємо NULL, gender → 'unknown' (у customers_clean).


-- =====================================================================
-- 2.3.2. Дублікати ключів
-- =====================================================================
WITH dup_orders AS (
    SELECT order_id, COUNT(*) AS cnt
    FROM orders
    GROUP BY order_id
    HAVING COUNT(*) > 1
),
dup_customers AS (
    SELECT customer_id, COUNT(*) AS cnt
    FROM customers
    GROUP BY customer_id
    HAVING COUNT(*) > 1
)
SELECT 'orders.order_id' AS key_col,
       COUNT(*)          AS duplicated_keys,
       SUM(cnt - 1)      AS extra_rows,
       MAX(cnt)          AS max_copies
FROM dup_orders
UNION ALL
SELECT 'customers.customer_id', COUNT(*), SUM(cnt - 1), MAX(cnt)
FROM dup_customers;
-- Результат:
--   key_col               | duplicated_keys | extra_rows | max_copies
--   orders.order_id       | 140             | 140        | 2
--   customers.customer_id | 25              | 25         | 2

-- Це повні дублікати рядка чи різні замовлення з однаковим id?
-- Якщо DISTINCT по всіх колонках дає стільки ж рядків, скільки унікальних
-- ключів, то копії повністю однакові.
SELECT 'orders' AS table_name,
       (SELECT COUNT(*) FROM orders)                         AS all_rows,
       (SELECT COUNT(*) FROM (SELECT DISTINCT * FROM orders)) AS distinct_rows,
       (SELECT COUNT(DISTINCT order_id) FROM orders)          AS distinct_keys
UNION ALL
SELECT 'customers',
       (SELECT COUNT(*) FROM customers),
       (SELECT COUNT(*) FROM (SELECT DISTINCT * FROM customers)),
       (SELECT COUNT(DISTINCT customer_id) FROM customers);
-- Результат:
--   table_name | all_rows | distinct_rows | distinct_keys
--   orders     | 55078    | 54938         | 54938
--   customers  | 7025     | 7000          | 7000
-- Висновок: distinct_rows = distinct_keys, отже всі дублікати — повні
-- копії рядка (подвійне завантаження). Рішення: залишити одну копію.


-- =====================================================================
-- 2.3.3. Діапазони значень: MIN і MAX
-- =====================================================================
SELECT 'order_datetime'    AS column_name, MIN(order_datetime) AS min_value, MAX(order_datetime) AS max_value FROM orders
UNION ALL SELECT 'subtotal_uah',      MIN(subtotal_uah),      MAX(subtotal_uah)      FROM orders
UNION ALL SELECT 'discount_uah',      MIN(discount_uah),      MAX(discount_uah)      FROM orders
UNION ALL SELECT 'delivery_fee_uah',  MIN(delivery_fee_uah),  MAX(delivery_fee_uah)  FROM orders
UNION ALL SELECT 'total_uah',         MIN(total_uah),         MAX(total_uah)         FROM orders
UNION ALL SELECT 'tip_uah',           MIN(tip_uah),           MAX(tip_uah)           FROM orders
UNION ALL SELECT 'items_count',       MIN(items_count),       MAX(items_count)       FROM orders
UNION ALL SELECT 'distance_km',       MIN(distance_km),       MAX(distance_km)       FROM orders
UNION ALL SELECT 'prep_time_min',     MIN(prep_time_min),     MAX(prep_time_min)     FROM orders
UNION ALL SELECT 'promised_time_min', MIN(promised_time_min), MAX(promised_time_min) FROM orders
UNION ALL SELECT 'delivery_time_min', MIN(delivery_time_min), MAX(delivery_time_min) FROM orders
UNION ALL SELECT 'customer_rating',   MIN(customer_rating),   MAX(customer_rating)   FROM orders
UNION ALL SELECT 'customers.age',     MIN(age),               MAX(age)               FROM customers
UNION ALL SELECT 'customers.signup_date', MIN(signup_date),   MAX(signup_date)       FROM customers;
-- Результат:
--   column_name           | min_value           | max_value
--   order_datetime        | 2024-01-01 00:59:40 | 2025-12-31 23:59:41
--   subtotal_uah          | 61                  | 4261
--   discount_uah          | -150                | 381
--   delivery_fee_uah      | 0                   | 100
--   total_uah             | 71                  | 4261
--   tip_uah               | 0                   | 100
--   items_count           | 1                   | 9
--   distance_km           | 0                   | 392.24
--   prep_time_min         | 3                   | 65.8
--   promised_time_min     | 30                  | 80
--   delivery_time_min     | -30                 | 890
--   customer_rating       | 1                   | 5
--   customers.age         | 0                   | 150
--   customers.signup_date | 2023-06-02          | 2025-12-19
-- Висновок: неможливі значення — від'ємна знижка, distance_km = 0 і
-- 392 км, delivery_time_min від −30 до 890 хв, вік 0 і 150.
-- Дати замовлень — рівно 2024–2025, решта діапазонів правдоподібні.

-- Скільки рядків порушують кожне правило (на сирих даних, з дублікатами).
SELECT 'distance_km = 0'           AS rule_name, COUNT(*) AS rows_cnt FROM orders WHERE distance_km = 0
UNION ALL SELECT 'distance_km > 50',         COUNT(*) FROM orders WHERE distance_km > 50
UNION ALL SELECT 'delivery_time_min < 0',    COUNT(*) FROM orders WHERE delivery_time_min < 0
UNION ALL SELECT 'delivery_time_min > 300',  COUNT(*) FROM orders WHERE delivery_time_min > 300
UNION ALL SELECT 'discount_uah < 0',         COUNT(*) FROM orders WHERE discount_uah < 0
UNION ALL SELECT 'age < 16 або > 90',        COUNT(*) FROM customers WHERE age < 16 OR age > 90;
-- Результат:
--   rule_name               | rows_cnt
--   distance_km = 0         | 12
--   distance_km > 50        | 8
--   delivery_time_min < 0   | 4
--   delivery_time_min > 300 | 15
--   discount_uah < 0        | 6
--   age < 16 або > 90       | 6


-- =====================================================================
-- 2.3.4. Унікальні значення payment_method і customers.city
-- =====================================================================
SELECT payment_method, COUNT(*) AS orders_cnt
FROM orders
GROUP BY payment_method
ORDER BY orders_cnt DESC;
-- Результат:
--   payment_method | orders_cnt
--   card           | 24715
--   google_pay     | 11431
--   apple_pay      | 10238
--   cash           | 8094
--   CARD           | 101
--   card           | 86
--   Card           | 80
--   apple_pay      | 45
--   Apple_pay      | 45
--   GOOGLE_PAY     | 40
--   APPLE_PAY      | 37
--   google_pay     | 35
--   Google_pay     | 34
--   Cash           | 33
--   CASH           | 33
--   cash           | 31
-- Висновок: 16 варіантів → 4 після LOWER(TRIM(payment_method)).

SELECT city, COUNT(*) AS customers_cnt
FROM customers
GROUP BY city
ORDER BY customers_cnt DESC;
-- Результат:
--   city    | customers_cnt
--   Kyiv    | 2797
--   Lviv    | 1225
--   Odesa   | 1045
--   Kharkiv | 894
--   Dnipro  | 852
--   KYIV    | 27
--   Odessa  | 25
--   odesa   | 19
--    Kyiv   | 19
--   dnipro  | 17
--   kyiv    | 16
--   Lviv    | 15
--   kharkiv | 13
--   Lvov    | 13
--   Kiev    | 13
--   Kharkov | 13
--   lviv    | 12
--   Dnepr   | 10
-- Висновок: 18 варіантів (стара назва, регістр, пробіли) → 5 міст через CASE.


-- =====================================================================
-- 2.3.5. Замовлення, для яких не знайшлася погода
-- Місто замовлення = місто ресторану; погода — за (місто, дата).
-- =====================================================================
SELECT r.city,
       DATE(o.order_datetime) AS order_date,
       COUNT(*)               AS orders_without_weather
FROM orders o
JOIN restaurants r        ON r.restaurant_id = o.restaurant_id
LEFT JOIN weather_daily w ON w.city = r.city
                         AND w.date = DATE(o.order_datetime)
WHERE w.date IS NULL
GROUP BY r.city, DATE(o.order_datetime)
ORDER BY order_date;
-- Результат:
--   city    | order_date | orders_without_weather
--   Dnipro  | 2025-01-06 | 7
--   Kharkiv | 2025-01-09 | 9
--   Kharkiv | 2025-01-30 | 10
--   Lviv    | 2025-03-21 | 21
--   Lviv    | 2025-03-23 | 17
--   Dnipro  | 2025-05-31 | 10
--   Lviv    | 2025-06-25 | 13
--   Lviv    | 2025-07-04 | 13
--   Kharkiv | 2025-08-05 | 11
--   Dnipro  | 2025-09-14 | 15
--   Odesa   | 2025-11-30 | 23
--   Kharkiv | 2025-12-18 | 14
-- Висновок: у weather_daily бракує 12 днів «місто × дата» у 2025 році,
-- через це 163 замовлення без погоди (і в сирих, і в очищених даних).
-- Рішення: LEFT JOIN і condition = 'unknown', замовлення не видаляємо (2.9).


-- =====================================================================
-- 2.3.6. total_uah ≠ subtotal − discount + delivery_fee
-- ROUND — щоб не ловити похибку дробових чисел.
-- =====================================================================
SELECT order_id, subtotal_uah, discount_uah, delivery_fee_uah, total_uah,
       ROUND(subtotal_uah - discount_uah + delivery_fee_uah - total_uah, 2)      AS diff_raw,
       ROUND(subtotal_uah - ABS(discount_uah) + delivery_fee_uah - total_uah, 2) AS diff_with_abs
FROM orders
WHERE ROUND(subtotal_uah - discount_uah + delivery_fee_uah - total_uah, 2) <> 0;
-- Результат:
--   order_id | subtotal_uah | discount_uah | delivery_fee_uah | total_uah | diff_raw | diff_with_abs
--   O004127  | 279          | -56          | 0                | 223       | 112      | 0
--   O007761  | 1248         | -150         | 0                | 1098      | 300      | 0
--   O014312  | 952          | -150         | 0                | 802       | 300      | 0
--   O033050  | 260          | -52          | 45               | 253       | 104      | 0
--   O038341  | 422          | -63          | 45               | 404       | 126      | 0
--   O041481  | 847          | -150         | 0                | 697       | 300      | 0
-- Висновок: суперечливі рівно 6 рядків із від'ємною знижкою. З ABS різниця
-- = 0: total порахований правильно, помилка лише в знаку discount_uah.


-- =====================================================================
-- Додатково: цілісність зв'язків (чи немає «сиріт»)
-- =====================================================================
SELECT 'orders → customers' AS relation, COUNT(*) AS orphan_rows
FROM orders o WHERE NOT EXISTS (SELECT 1 FROM customers c WHERE c.customer_id = o.customer_id)
UNION ALL
SELECT 'orders → restaurants', COUNT(*)
FROM orders o WHERE NOT EXISTS (SELECT 1 FROM restaurants r WHERE r.restaurant_id = o.restaurant_id)
UNION ALL
SELECT 'orders → couriers (courier_id не NULL)', COUNT(*)
FROM orders o WHERE o.courier_id IS NOT NULL
  AND NOT EXISTS (SELECT 1 FROM couriers k WHERE k.courier_id = o.courier_id)
UNION ALL
SELECT 'ab_test_sessions → customers', COUNT(*)
FROM ab_test_sessions a WHERE NOT EXISTS (SELECT 1 FROM customers c WHERE c.customer_id = a.customer_id)
UNION ALL
SELECT 'new_orders → restaurants', COUNT(*)
FROM new_orders n WHERE NOT EXISTS (SELECT 1 FROM restaurants r WHERE r.restaurant_id = n.restaurant_id)
UNION ALL
SELECT 'couriers: vehicle_type IS NULL', COUNT(*)
FROM couriers WHERE vehicle_type IS NULL;
-- Результат:
--   relation                               | orphan_rows
--   orders → customers                     | 0
--   orders → restaurants                   | 0
--   orders → couriers (courier_id не NULL) | 0
--   ab_test_sessions → customers           | 0
--   new_orders → restaurants               | 0
--   couriers: vehicle_type IS NULL         | 4
-- Висновок: «сиріт» немає, усі ключі знаходяться в довідниках.
-- У 4 кур'єрів не вказано транспорт → 'unknown' у couriers_clean.


-- =====================================================================
-- 2.4. Чисті дані через CTE
-- orders_clean: прибирає дублікати, додає місто і дату, виправляє
-- payment_method і знак знижки, рахує platform_revenue та is_late,
-- відкидає неможливі distance_km і delivery_time_min.
-- =====================================================================
WITH dedup AS (
    SELECT *,
           ROW_NUMBER() OVER (PARTITION BY order_id ORDER BY order_datetime) AS rn
    FROM orders
),
orders_clean AS (
    SELECT d.order_id, d.customer_id, d.restaurant_id, d.courier_id,
           d.order_datetime,
           DATE(d.order_datetime)              AS order_date,
           r.city,
           d.platform,
           LOWER(TRIM(d.payment_method))       AS payment_method,
           d.items_count, d.subtotal_uah,
           ABS(d.discount_uah)                 AS discount_uah,
           d.delivery_fee_uah, d.total_uah, d.tip_uah, d.promo_code,
           d.distance_km, d.status, d.cancel_reason, d.prep_time_min,
           d.promised_time_min, d.delivery_time_min, d.customer_rating,
           r.commission_rate,
           CASE WHEN d.status = 'delivered'
                THEN d.subtotal_uah * r.commission_rate + d.delivery_fee_uah - ABS(d.discount_uah)
           END                                 AS platform_revenue,
           CASE WHEN d.status = 'delivered'
                THEN (d.delivery_time_min > d.promised_time_min)
           END                                 AS is_late
    FROM dedup d
    JOIN restaurants r ON r.restaurant_id = d.restaurant_id
    WHERE d.rn = 1
      AND d.distance_km > 0 AND d.distance_km <= 50
      AND (d.delivery_time_min IS NULL OR d.delivery_time_min BETWEEN 0 AND 300)
)
SELECT (SELECT COUNT(*) FROM orders)                     AS rows_before,
       COUNT(*)                                          AS rows_after,
       (SELECT COUNT(*) FROM orders) - COUNT(*)          AS rows_removed,
       COUNT(DISTINCT order_id)                          AS distinct_order_id,
       COUNT(DISTINCT payment_method)                    AS payment_values,
       SUM(discount_uah < 0)                             AS negative_discounts
FROM orders_clean;
-- Результат:
--   rows_before | rows_after | rows_removed | distinct_order_id | payment_values | negative_discounts
--   55078       | 54899      | 179          | 54899             | 4              | 0
-- Висновок: 55 078 → 54 899 рядків (−179 = 140 дублікатів + 39 неможливих
-- значень, 0,3%). order_id тепер унікальний, способів оплати — 4.
-- Для скасованих delivery_time_min = NULL, тому умова IS NULL OR BETWEEN
-- їх не відкидає.

WITH dedup AS (
    SELECT *,
           ROW_NUMBER() OVER (PARTITION BY customer_id ORDER BY signup_date) AS rn
    FROM customers
),
customers_clean AS (
    SELECT customer_id, signup_date,
           CASE
               WHEN LOWER(TRIM(city)) IN ('kyiv', 'kiev')       THEN 'Kyiv'
               WHEN LOWER(TRIM(city)) IN ('lviv', 'lvov')       THEN 'Lviv'
               WHEN LOWER(TRIM(city)) IN ('odesa', 'odessa')    THEN 'Odesa'
               WHEN LOWER(TRIM(city)) IN ('kharkiv', 'kharkov') THEN 'Kharkiv'
               WHEN LOWER(TRIM(city)) IN ('dnipro', 'dnepr')    THEN 'Dnipro'
           END                                                   AS city,
           CASE WHEN age BETWEEN 16 AND 90 THEN age END          AS age,
           COALESCE(gender, 'unknown')                           AS gender,
           acquisition_channel, device_os, loyalty_member
    FROM dedup
    WHERE rn = 1
)
SELECT (SELECT COUNT(*) FROM customers) AS rows_before,
       COUNT(*)                         AS rows_after,
       COUNT(DISTINCT city)             AS cities,
       SUM(city IS NULL)                AS unmapped_city,
       SUM(age IS NULL)                 AS age_null,
       SUM(gender = 'unknown')          AS gender_unknown
FROM customers_clean;
-- Результат:
--   rows_before | rows_after | cities | unmapped_city | age_null | gender_unknown
--   7025        | 7000       | 5      | 0             | 386      | 560
-- Висновок: 7 025 → 7 000 клієнтів, рівно 5 міст, жодне написання не
-- залишилося без відповідника. age NULL = 380 пропусків + 6 неможливих.


-- =====================================================================
-- VIEW замість копіювання CTE
-- Завдання 2.4 пропонує копіювати CTE на початок кожного запиту. Щоб не
-- дублювати 40 рядків у кожному з ~30 запитів, зберігаю ту саму логіку
-- як VIEW: це «збережений CTE», який база підставляє під час запиту.
-- Усі наступні файли читають orders_clean і customers_clean.
-- Ці ж VIEW — джерело для Tableau (блок 3).
-- =====================================================================
DROP VIEW IF EXISTS orders_clean;
CREATE VIEW orders_clean AS
WITH dedup AS (
    SELECT *,
           ROW_NUMBER() OVER (PARTITION BY order_id ORDER BY order_datetime) AS rn
    FROM orders
)
SELECT d.order_id, d.customer_id, d.restaurant_id, d.courier_id,
       d.order_datetime,
       DATE(d.order_datetime)                AS order_date,
       strftime('%Y-%m', d.order_datetime)   AS order_month,
       CAST(strftime('%Y', d.order_datetime) AS INTEGER) AS order_year,
       r.city,
       d.platform,
       LOWER(TRIM(d.payment_method))         AS payment_method,
       d.items_count, d.subtotal_uah,
       ABS(d.discount_uah)                   AS discount_uah,
       d.delivery_fee_uah, d.total_uah, d.tip_uah, d.promo_code,
       d.distance_km, d.status, d.cancel_reason, d.prep_time_min,
       d.promised_time_min, d.delivery_time_min, d.customer_rating,
       r.commission_rate,
       CASE WHEN d.status = 'delivered'
            THEN d.subtotal_uah * r.commission_rate + d.delivery_fee_uah - ABS(d.discount_uah)
       END                                   AS platform_revenue,
       CASE WHEN d.status = 'delivered'
            THEN (d.delivery_time_min > d.promised_time_min)
       END                                   AS is_late,
       CASE WHEN d.status = 'delivered'
            THEN d.delivery_time_min - d.promised_time_min
       END                                   AS late_min
FROM dedup d
JOIN restaurants r ON r.restaurant_id = d.restaurant_id
WHERE d.rn = 1
  AND d.distance_km > 0 AND d.distance_km <= 50
  AND (d.delivery_time_min IS NULL OR d.delivery_time_min BETWEEN 0 AND 300);

DROP VIEW IF EXISTS customers_clean;
CREATE VIEW customers_clean AS
WITH dedup AS (
    SELECT *,
           ROW_NUMBER() OVER (PARTITION BY customer_id ORDER BY signup_date) AS rn
    FROM customers
)
SELECT customer_id, signup_date,
       CASE
           WHEN LOWER(TRIM(city)) IN ('kyiv', 'kiev')       THEN 'Kyiv'
           WHEN LOWER(TRIM(city)) IN ('lviv', 'lvov')       THEN 'Lviv'
           WHEN LOWER(TRIM(city)) IN ('odesa', 'odessa')    THEN 'Odesa'
           WHEN LOWER(TRIM(city)) IN ('kharkiv', 'kharkov') THEN 'Kharkiv'
           WHEN LOWER(TRIM(city)) IN ('dnipro', 'dnepr')    THEN 'Dnipro'
       END                                                   AS city,
       CASE WHEN age BETWEEN 16 AND 90 THEN age END          AS age,
       COALESCE(gender, 'unknown')                           AS gender,
       acquisition_channel, device_os, loyalty_member
FROM dedup
WHERE rn = 1;

DROP VIEW IF EXISTS couriers_clean;
CREATE VIEW couriers_clean AS
SELECT courier_id, city,
       COALESCE(vehicle_type, 'unknown') AS vehicle_type,
       employment_type, hire_date, courier_age
FROM couriers;

SELECT 'orders_clean'    AS view_name, COUNT(*) AS rows_cnt FROM orders_clean
UNION ALL SELECT 'customers_clean', COUNT(*) FROM customers_clean
UNION ALL SELECT 'couriers_clean',  COUNT(*) FROM couriers_clean;
-- Результат:
--   view_name       | rows_cnt
--   orders_clean    | 54899
--   customers_clean | 7000
--   couriers_clean  | 375


-- =====================================================================
-- Підсумок для README: проблема → скільки рядків → рішення
-- =====================================================================
SELECT 'orders: повні дублікати' AS problem,
       (SELECT COUNT(*) FROM orders) - (SELECT COUNT(*) FROM (SELECT DISTINCT * FROM orders)) AS rows_cnt,
       'видалено (ROW_NUMBER, rn = 1)' AS decision
UNION ALL SELECT 'orders: payment_method у різному регістрі/з пробілами',
       (SELECT COUNT(*) FROM orders WHERE payment_method <> LOWER(TRIM(payment_method))),
       'LOWER(TRIM()) → 4 значення'
UNION ALL SELECT 'orders: від''ємна знижка (і через неї total не сходиться)',
       (SELECT COUNT(*) FROM orders WHERE discount_uah < 0), 'ABS(discount_uah)'
UNION ALL SELECT 'orders: distance_km = 0 або > 50',
       (SELECT COUNT(*) FROM orders WHERE distance_km = 0 OR distance_km > 50), 'видалено'
UNION ALL SELECT 'orders: delivery_time_min < 0 або > 300',
       (SELECT COUNT(*) FROM orders WHERE delivery_time_min < 0 OR delivery_time_min > 300), 'видалено'
UNION ALL SELECT 'orders: немає погоди за (місто, дата)',
       (SELECT COUNT(*) FROM orders_clean o LEFT JOIN weather_daily w
            ON w.city = o.city AND w.date = o.order_date WHERE w.date IS NULL),
       'LEFT JOIN, condition = unknown'
UNION ALL SELECT 'customers: повні дублікати',
       (SELECT COUNT(*) FROM customers) - (SELECT COUNT(*) FROM (SELECT DISTINCT * FROM customers)),
       'видалено (ROW_NUMBER, rn = 1)'
UNION ALL SELECT 'customers: місто написане інакше, ніж у cities',
       (SELECT COUNT(*) FROM customers WHERE city NOT IN (SELECT city FROM cities)), 'CASE → 5 міст'
UNION ALL SELECT 'customers: age NULL',
       (SELECT COUNT(*) FROM customers WHERE age IS NULL), 'залишено NULL'
UNION ALL SELECT 'customers: age < 16 або > 90',
       (SELECT COUNT(*) FROM customers WHERE age < 16 OR age > 90), '→ NULL'
UNION ALL SELECT 'customers: gender NULL',
       (SELECT COUNT(*) FROM customers WHERE gender IS NULL), '→ unknown'
UNION ALL SELECT 'couriers: vehicle_type NULL',
       (SELECT COUNT(*) FROM couriers WHERE vehicle_type IS NULL), '→ unknown';
-- Результат:
--   problem                                                  | rows_cnt | decision
--   orders: повні дублікати                                  | 140      | видалено (ROW_NUMBER, rn = 1)
--   orders: payment_method у різному регістрі/з пробілами    | 600      | LOWER(TRIM()) → 4 значення
--   orders: від'ємна знижка (і через неї total не сходиться) | 6        | ABS(discount_uah)
--   orders: distance_km = 0 або > 50                         | 20       | видалено
--   orders: delivery_time_min < 0 або > 300                  | 19       | видалено
--   orders: немає погоди за (місто, дата)                    | 163      | LEFT JOIN, condition = unknown
--   customers: повні дублікати                               | 25       | видалено (ROW_NUMBER, rn = 1)
--   customers: місто написане інакше, ніж у cities           | 212      | CASE → 5 міст
--   customers: age NULL                                      | 382      | залишено NULL
--   customers: age < 16 або > 90                             | 6        | → NULL
--   customers: gender NULL                                   | 563      | → unknown
--   couriers: vehicle_type NULL                              | 4        | → unknown
-- Кількості тут — на сирих таблицях (з дублікатами), а для погоди — на
-- orders_clean. Норма, яку не чіпаємо: NULL у courier_id, часі, причині,
-- промокоді й оцінці (див. 2.3.1).
