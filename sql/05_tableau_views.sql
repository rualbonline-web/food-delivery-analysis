-- =====================================================================
-- 05_tableau_views.sql — джерела даних для Tableau (блок 3, завдання 3.1)
-- Проєкт «ЇжаПоруч». СУБД: SQLite. Потрібні VIEW з 02_quality_checks.sql.
--
-- Tableau Public не підключається до SQLite напряму, тому результат
-- кожного SELECT нижче зберігаємо в CSV (tableau/data/*.csv):
--   sqlite3 -header -csv food_delivery.db "SELECT * FROM tableau_orders;" > tableau/data/orders_clean.csv
-- або в DB Browser: правою кнопкою на VIEW → Export → CSV.
-- =====================================================================


-- ---------------------------------------------------------------------
-- 1. Замовлення. Беремо orders_clean, але БЕЗ готових platform_revenue
-- та is_late: ці поля створюємо в Tableau як розрахункові (3.3), щоб
-- «Допустиме запізнення» могло змінювати Is Late.
-- city, order_date і commission_rate залишаємо в цій таблиці, бо:
--   • city + order_date — ключ зв'язку з weather_daily (два поля);
--   • у Tableau розрахункове поле рівня рядка не може брати поля з двох
--     різних таблиць relationship, тож Platform Revenue потребує
--     commission_rate поруч із subtotal_uah.
-- ---------------------------------------------------------------------
DROP VIEW IF EXISTS tableau_orders;
CREATE VIEW tableau_orders AS
SELECT order_id, customer_id, restaurant_id, courier_id,
       order_datetime, order_date, city,
       platform, payment_method, items_count,
       subtotal_uah, discount_uah, delivery_fee_uah, total_uah, tip_uah,
       promo_code, distance_km, status, cancel_reason,
       prep_time_min, promised_time_min, delivery_time_min,
       customer_rating, commission_rate
FROM orders_clean;

-- ---------------------------------------------------------------------
-- 2. Канали: нові клієнти 2024–2025, їхній дохід і витрати за
-- місто × канал. У Tableau: CAC = SUM(spend) / SUM(new_customers),
-- дохід на нового клієнта = SUM(revenue) / SUM(new_customers).
-- Деталізація до міста дає змогу фільтру за містом працювати й тут.
-- Підсумки за каналами збігаються із запитом 2.12.
-- ---------------------------------------------------------------------
DROP VIEW IF EXISTS tableau_channel_cac;
CREATE VIEW tableau_channel_cac AS
WITH new_customers AS (
    SELECT c.customer_id, c.city, c.acquisition_channel AS channel,
           COUNT(o.order_id)                    AS orders_cnt,
           COALESCE(SUM(o.platform_revenue), 0) AS revenue
    FROM customers_clean c
    LEFT JOIN orders_clean o
           ON o.customer_id = c.customer_id
          AND o.status = 'delivered'
    WHERE c.signup_date >= '2024-01-01'
    GROUP BY c.customer_id, c.city, c.acquisition_channel
),
by_city_channel AS (
    SELECT city, channel,
           COUNT(*)        AS new_customers,
           SUM(orders_cnt) AS orders_new_customers,
           SUM(revenue)    AS revenue_new_customers
    FROM new_customers
    GROUP BY city, channel
),
spend AS (
    SELECT city, channel, SUM(spend_uah) AS spend_2024_25
    FROM marketing_spend
    WHERE month BETWEEN '2024-01-01' AND '2025-12-01'
    GROUP BY city, channel
)
SELECT b.city, b.channel,
       b.new_customers,
       b.orders_new_customers,
       ROUND(b.revenue_new_customers, 2) AS revenue_new_customers,
       COALESCE(s.spend_2024_25, 0)      AS spend_2024_25
FROM by_city_channel b
LEFT JOIN spend s ON s.city = b.city AND s.channel = b.channel;

-- Перевірка: підсумки за каналами мають дорівнювати 2.12.
SELECT channel,
       SUM(new_customers)                                          AS new_customers,
       ROUND(SUM(revenue_new_customers) / SUM(new_customers), 0)   AS revenue_per_new_customer,
       ROUND(SUM(spend_2024_25) / SUM(new_customers), 0)           AS cac
FROM tableau_channel_cac
GROUP BY channel
ORDER BY cac DESC;
-- Результат:
--   channel    | new_customers | revenue_per_new_customer | cac
--   tiktok     | 810           | 365                      | 414
--   google_ads | 1306          | 974                      | 403
--   instagram  | 1271          | 649                      | 366
--   referral   | 733           | 1551                     | 100
--   organic    | 1781          | 1093                     | 0


-- ---------------------------------------------------------------------
-- 3. Експорт: по одному SELECT на CSV.
-- ---------------------------------------------------------------------
SELECT * FROM tableau_orders;
SELECT * FROM customers_clean;
SELECT * FROM restaurants;
SELECT * FROM couriers_clean;
SELECT * FROM cities;
SELECT * FROM weather_daily;
SELECT * FROM marketing_spend;
SELECT * FROM tableau_channel_cac;

SELECT 'orders_clean'    AS file_name, COUNT(*) AS rows_cnt FROM tableau_orders
UNION ALL SELECT 'customers_clean', COUNT(*) FROM customers_clean
UNION ALL SELECT 'restaurants',     COUNT(*) FROM restaurants
UNION ALL SELECT 'couriers_clean',  COUNT(*) FROM couriers_clean
UNION ALL SELECT 'cities',          COUNT(*) FROM cities
UNION ALL SELECT 'weather_daily',   COUNT(*) FROM weather_daily
UNION ALL SELECT 'marketing_spend', COUNT(*) FROM marketing_spend
UNION ALL SELECT 'channel_cac',     COUNT(*) FROM tableau_channel_cac;
-- Результат:
--   file_name       | rows_cnt
--   orders_clean    | 54899
--   customers_clean | 7000
--   restaurants     | 186
--   couriers_clean  | 375
--   cities          | 5
--   weather_daily   | 3798
--   marketing_spend | 480
--   channel_cac     | 25
