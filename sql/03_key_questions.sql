-- =====================================================================
-- 03_key_questions.sql — по одному фінальному запиту на ключові питання 1–7
-- Проєкт «ЇжаПоруч». СУБД: SQLite. Джерело — VIEW з 02_quality_checks.sql.
-- Над запитом — питання, під запитом — результат і відповідь з цифрою.
-- Результати збережено в sql/results/kp*.csv (для презентації).
-- Детальні розрізи — у 04_analysis.sql (номери завдань у дужках).
-- =====================================================================


-- КП1. Як змінювалися замовлення, виручка і середній чек у 2024–2025
-- роках? Чи є сезонність?
WITH by_month AS (
    SELECT strftime('%m', order_datetime) AS month_num,
           SUM(order_year = 2024 AND status = 'delivered') AS delivered_2024,
           SUM(order_year = 2025 AND status = 'delivered') AS delivered_2025,
           SUM(CASE WHEN order_year = 2024 AND status = 'delivered' THEN total_uah END) AS gmv_2024,
           SUM(CASE WHEN order_year = 2025 AND status = 'delivered' THEN total_uah END) AS gmv_2025
    FROM orders_clean
    GROUP BY month_num
    UNION ALL
    SELECT 'Рік',
           SUM(order_year = 2024 AND status = 'delivered'),
           SUM(order_year = 2025 AND status = 'delivered'),
           SUM(CASE WHEN order_year = 2024 AND status = 'delivered' THEN total_uah END),
           SUM(CASE WHEN order_year = 2025 AND status = 'delivered' THEN total_uah END)
    FROM orders_clean
)
SELECT month_num,
       delivered_2024, delivered_2025,
       gmv_2024, gmv_2025,
       ROUND(100.0 * (gmv_2025 / gmv_2024 - 1), 1)   AS gmv_yoy_pct,
       ROUND(gmv_2024 / delivered_2024, 0)           AS aov_2024,
       ROUND(gmv_2025 / delivered_2025, 0)           AS aov_2025
FROM by_month
ORDER BY month_num;
-- Результат:
--   month_num | delivered_2024 | delivered_2025 | gmv_2024 | gmv_2025 | gmv_yoy_pct | aov_2024 | aov_2025
--   01        | 1209           | 2702           | 722870   | 1620174  | 124.1       | 598      | 600
--   02        | 1287           | 2457           | 762744   | 1497278  | 96.3        | 593      | 609
--   03        | 1408           | 2624           | 835964   | 1601279  | 91.5        | 594      | 610
--   04        | 1423           | 2356           | 863612   | 1421181  | 64.6        | 607      | 603
--   05        | 1487           | 2442           | 908296   | 1440517  | 58.6        | 611      | 590
--   06        | 1379           | 2240           | 860943   | 1333006  | 54.8        | 624      | 595
--   07        | 1393           | 2181           | 818714   | 1275594  | 55.8        | 588      | 585
--   08        | 1593           | 2485           | 964382   | 1482507  | 53.7        | 605      | 597
--   09        | 1766           | 2669           | 1038735  | 1570652  | 51.2        | 588      | 588
--   10        | 2177           | 3078           | 1271594  | 1864852  | 46.7        | 584      | 606
--   11        | 2313           | 3367           | 1424123  | 2034062  | 42.8        | 616      | 604
--   12        | 2737           | 3882           | 1641108  | 2339360  | 42.5        | 600      | 603
--   Рік       | 20172          | 32483          | 12113085 | 19480462 | 60.8        | 600      | 600
-- Відповідь: за 2025 рік доставлених замовлень і GMV стало на 61% більше
-- (GMV 12,1 → 19,5 млн грн) за незмінного середнього чека ≈ 600 грн. Є
-- сезонність: пік у жовтні–грудні (грудень 2025 — 3 882 замовлення), спад
-- улітку; темп зростання сповільнюється (+124% у січні → +42,5% у грудні).
-- (2.5, 2.6, 2.17, 2.18)


-- КП2. Які міста, кухні та ресторани приносять сервісу найбільше грошей?
WITH city_revenue AS (
    SELECT city,
           SUM(CASE WHEN status = 'delivered' THEN total_uah END) AS gmv,
           SUM(platform_revenue)                                  AS revenue
    FROM orders_clean
    GROUP BY city
),
city_restaurants AS (
    SELECT city, COUNT(*) AS restaurants
    FROM restaurants
    GROUP BY city
)
SELECT c.city,
       ROUND(c.revenue, 0)                                          AS platform_revenue,
       ROUND(100.0 * c.revenue / SUM(c.revenue) OVER (), 1)         AS revenue_share_pct,
       ROUND(100.0 * r.restaurants / SUM(r.restaurants) OVER (), 1) AS restaurants_share_pct,
       ROUND(100.0 * c.gmv / SUM(c.gmv) OVER (), 1)                 AS gmv_share_pct
FROM city_revenue c
JOIN city_restaurants r ON r.city = c.city
ORDER BY platform_revenue DESC;
-- Результат:
--   city    | platform_revenue | revenue_share_pct | restaurants_share_pct | gmv_share_pct
--   Kyiv    | 2734541          | 40.9              | 37.6                  | 40.3
--   Lviv    | 1165077          | 17.4              | 18.3                  | 17.3
--   Odesa   | 1046849          | 15.7              | 16.1                  | 15.4
--   Kharkiv | 892263           | 13.3              | 14                    | 14.1
--   Dnipro  | 848935           | 12.7              | 14                    | 12.9
-- Відповідь: Київ дає 40,9% доходу сервісу, хоча там лише 37,6% ресторанів.
-- Серед кухонь лідирують Pizza і Sushi (≈ 1,50 млн грн доходу кожна), але
-- Sushi заробляє 158 грн із замовлення проти 126 у Pizza. Окремі ресторани
-- некритичні: 80% обороту дають 103 ресторани з 186. (2.7, 2.16, 2.18)


-- КП3. Що впливає на час доставки і частку запізнень: відстань, погода,
-- година, транспорт кур'єра?
-- Порівнюю «найгіршу» і «звичайну» групу для кожного фактора.
WITH d AS (
    SELECT o.*, w.condition, k.vehicle_type,
           CAST(strftime('%H', o.order_datetime) AS INTEGER)  AS hour,
           julianday(o.order_date) - julianday(k.hire_date)   AS experience_days
    FROM orders_clean o
    LEFT JOIN weather_daily w ON w.city = o.city AND w.date = o.order_date
    JOIN couriers_clean k     ON k.courier_id = o.courier_id
    WHERE o.status = 'delivered'
)
SELECT 'транспорт × погода' AS factor, 'bike у снігу' AS segment,
       COUNT(*) AS delivered, ROUND(AVG(delivery_time_min), 1) AS avg_time_min,
       ROUND(100.0 * AVG(is_late), 1) AS late_pct
FROM d WHERE vehicle_type = 'bike' AND condition = 'snow'
UNION ALL
SELECT 'транспорт × погода', 'scooter / car у ясну погоду', COUNT(*),
       ROUND(AVG(delivery_time_min), 1), ROUND(100.0 * AVG(is_late), 1)
FROM d WHERE vehicle_type IN ('scooter', 'car') AND condition = 'clear'
UNION ALL
SELECT 'година', 'пік: 12–13, 18–20', COUNT(*),
       ROUND(AVG(delivery_time_min), 1), ROUND(100.0 * AVG(is_late), 1)
FROM d WHERE hour IN (12, 13, 18, 19, 20)
UNION ALL
SELECT 'година', 'інші години', COUNT(*),
       ROUND(AVG(delivery_time_min), 1), ROUND(100.0 * AVG(is_late), 1)
FROM d WHERE hour NOT IN (12, 13, 18, 19, 20)
UNION ALL
SELECT 'досвід кур''єра', 'до 60 днів', COUNT(*),
       ROUND(AVG(delivery_time_min), 1), ROUND(100.0 * AVG(is_late), 1)
FROM d WHERE experience_days < 60
UNION ALL
SELECT 'досвід кур''єра', 'понад 180 днів', COUNT(*),
       ROUND(AVG(delivery_time_min), 1), ROUND(100.0 * AVG(is_late), 1)
FROM d WHERE experience_days > 180
UNION ALL
SELECT 'відстань', '6+ км', COUNT(*),
       ROUND(AVG(delivery_time_min), 1), ROUND(100.0 * AVG(is_late), 1)
FROM d WHERE distance_km >= 6
UNION ALL
SELECT 'відстань', 'до 6 км', COUNT(*),
       ROUND(AVG(delivery_time_min), 1), ROUND(100.0 * AVG(is_late), 1)
FROM d WHERE distance_km < 6;
-- Результат:
--   factor             | segment                     | delivered | avg_time_min | late_pct
--   транспорт × погода | bike у снігу                | 1747      | 48.7         | 71.8
--   транспорт × погода | scooter / car у ясну погоду | 14888     | 34.7         | 18.1
--   година             | пік: 12–13, 18–20           | 25556     | 40.3         | 38.7
--   година             | інші години                 | 27099     | 34.9         | 19.6
--   досвід кур'єра     | до 60 днів                  | 5366      | 41.6         | 45.7
--   досвід кур'єра     | понад 180 днів              | 35876     | 36.6         | 25.3
--   відстань           | 6+ км                       | 4401      | 53.8         | 36.1
--   відстань           | до 6 км                     | 48254     | 36           | 28.2
-- Відповідь: найсильніше на запізнення впливають транспорт і погода
-- (велокур'єр у снігу запізнюється в 71,8% замовлень), година пік
-- (38,7% проти 19,6% в інші години) і досвід кур'єра (45,7% у новачків
-- проти 25,3%). Відстань подовжує доставку, але обіцянка її вже враховує:
-- 36,1% запізнень на 6+ км проти 28,2% ближче. (2.10)


-- КП4. Як запізнення і погода пов'язані з оцінками клієнтів і
-- скасуваннями?
SELECT 'запізнення' AS dimension,
       CASE WHEN late_min <= 0  THEN '1) вчасно'
            WHEN late_min <= 10 THEN '2) до 10 хв'
            WHEN late_min <= 20 THEN '3) 10–20 хв'
            ELSE '4) понад 20 хв' END        AS segment,
       COUNT(*)                              AS orders_cnt,
       ROUND(AVG(customer_rating), 2)        AS avg_rating,
       NULL                                  AS cancel_pct
FROM orders_clean
WHERE status = 'delivered'
GROUP BY segment
UNION ALL
SELECT 'погода',
       COALESCE(w.condition, 'unknown'),
       COUNT(*),
       ROUND(AVG(o.customer_rating), 2),
       ROUND(100.0 * AVG(o.status = 'cancelled'), 2)
FROM orders_clean o
LEFT JOIN weather_daily w ON w.city = o.city AND w.date = o.order_date
GROUP BY COALESCE(w.condition, 'unknown')
ORDER BY dimension, segment;
-- Результат:
--   dimension  | segment        | orders_cnt | avg_rating | cancel_pct
--   запізнення | 1) вчасно      | 37456      | 4.51       | NULL
--   запізнення | 2) до 10 хв    | 11915      | 3.45       | NULL
--   запізнення | 3) 10–20 хв    | 2763       | 3.07       | NULL
--   запізнення | 4) понад 20 хв | 521        | 2.56       | NULL
--   погода     | clear          | 26140      | 4.24       | 3.96
--   погода     | cloudy         | 14463      | 4.25       | 3.55
--   погода     | rain           | 9379       | 4.08       | 4.04
--   погода     | snow           | 4754       | 3.78       | 6.5
--   погода     | unknown        | 163        | 4.33       | 4.29
-- Відповідь: оцінка падає з 4,51 (вчасно) до 2,56 при запізненні понад
-- 20 хв. Погода діє через запізнення: у сніг оцінка найнижча (3,78 проти
-- 4,24 у ясну погоду), а скасувань 6,5% проти 3,5–4,0%. (2.11)


-- КП5. Які канали залучення приводять найцінніших клієнтів і скільки
-- коштує один клієнт?
WITH per_customer AS (
    SELECT c.customer_id, c.acquisition_channel, c.signup_date,
           COUNT(o.order_id)                     AS orders_cnt,
           COALESCE(SUM(o.platform_revenue), 0)  AS revenue
    FROM customers_clean c
    LEFT JOIN orders_clean o ON o.customer_id = c.customer_id AND o.status = 'delivered'
    GROUP BY c.customer_id, c.acquisition_channel, c.signup_date
),
channel_value AS (
    SELECT acquisition_channel AS channel,
           ROUND(AVG(orders_cnt), 1)                                   AS orders_per_customer,
           SUM(signup_date >= '2024-01-01')                            AS new_customers_2024_25,
           AVG(CASE WHEN signup_date >= '2024-01-01' THEN revenue END) AS revenue_per_new_customer
    FROM per_customer
    GROUP BY acquisition_channel
),
cac AS (
    SELECT channel, SUM(spend_uah) AS spend
    FROM marketing_spend
    WHERE month BETWEEN '2024-01-01' AND '2025-12-01'
    GROUP BY channel
)
SELECT v.channel,
       v.orders_per_customer,
       ROUND(v.revenue_per_new_customer, 0)                       AS revenue_per_new_customer,
       ROUND(COALESCE(c.spend, 0) / v.new_customers_2024_25, 0)   AS cac,
       ROUND(v.revenue_per_new_customer / NULLIF(c.spend / v.new_customers_2024_25, 0), 1) AS revenue_to_cac
FROM channel_value v
LEFT JOIN cac c ON c.channel = v.channel
ORDER BY revenue_to_cac DESC;
-- Результат:
--   channel    | orders_per_customer | revenue_per_new_customer | cac | revenue_to_cac
--   referral   | 12.7                | 1551                     | 100 | 15.5
--   google_ads | 7.5                 | 974                      | 403 | 2.4
--   instagram  | 5.3                 | 649                      | 366 | 1.8
--   tiktok     | 2.9                 | 365                      | 414 | 0.9
--   organic    | 9.1                 | 1093                     | 0   | NULL
-- Відповідь: найцінніші клієнти — з referral (12,7 замовлення на клієнта,
-- CAC 100 грн, дохід у 15,5 раза більший за CAC). TikTok не окупається:
-- клієнт коштує 414 грн, а приносить 365 грн доходу (0,9). (2.12, 2.19)


-- КП6. Чи працюють промокоди: чи збільшують вони чек і повторні
-- замовлення?
WITH firsts AS (
    SELECT customer_id, promo_code,
           ROW_NUMBER() OVER (PARTITION BY customer_id ORDER BY order_datetime) AS order_number,
           COUNT(*)     OVER (PARTITION BY customer_id)                         AS total_orders
    FROM orders_clean
    WHERE status = 'delivered'
),
repeat_by_first_promo AS (
    SELECT COALESCE(promo_code, 'no_promo')        AS promo,
           ROUND(100.0 * AVG(total_orders >= 2), 1) AS repeat_after_first_pct
    FROM firsts
    WHERE order_number = 1
    GROUP BY COALESCE(promo_code, 'no_promo')
)
SELECT COALESCE(o.promo_code, 'no_promo')  AS promo,
       COUNT(*)                            AS delivered,
       ROUND(AVG(o.subtotal_uah), 0)       AS avg_subtotal,
       ROUND(AVG(o.platform_revenue), 0)   AS revenue_per_order,
       r.repeat_after_first_pct
FROM orders_clean o
LEFT JOIN repeat_by_first_promo r ON r.promo = COALESCE(o.promo_code, 'no_promo')
WHERE o.status = 'delivered'
GROUP BY COALESCE(o.promo_code, 'no_promo'), r.repeat_after_first_pct
ORDER BY delivered DESC;
-- Результат:
--   promo     | delivered | avg_subtotal | revenue_per_order | repeat_after_first_pct
--   no_promo  | 42175     | 586          | 140               | 74.3
--   WELCOME20 | 3472      | 597          | 41                | 71.2
--   FREEDEL   | 3298      | 593          | 118               | 79
--   FRIDAY15  | 2352      | 624          | 53                | 68.9
--   SUMMER10  | 1358      | 615          | 85                | 72.4
-- repeat_after_first_pct — частка клієнтів, які замовили ще раз, якщо
-- їхнє перше замовлення було з цим промокодом.
-- Відповідь: промокоди майже не збільшують чек (subtotal 586 грн без
-- промокоду, 597 з WELCOME20, 624 з FRIDAY15), зате знижують дохід
-- сервісу з замовлення з 140 до 41–85 грн. WELCOME20 не покращує
-- утримання: ще раз замовляють 71% проти 74% без промокоду. (2.13, 2.15)


-- КП7. Чи варто запускати новий checkout для всіх користувачів (A/B-тест)?
WITH g AS (
    SELECT test_group,
           COUNT(*)                AS sessions,
           AVG(converted)          AS conv,
           AVG(order_value_uah)    AS aov
    FROM ab_test_sessions
    GROUP BY test_group
)
SELECT t.sessions                                   AS sessions_treatment,
       c.sessions                                   AS sessions_control,
       ROUND(100.0 * c.conv, 2)                     AS conv_control_pct,
       ROUND(100.0 * t.conv, 2)                     AS conv_treatment_pct,
       ROUND(100.0 * (t.conv - c.conv), 2)          AS uplift_pp,
       ROUND(100.0 * (t.conv / c.conv - 1), 1)      AS uplift_rel_pct,
       ROUND(c.aov, 0)                              AS aov_control,
       ROUND(t.aov, 0)                              AS aov_treatment,
       ROUND((t.conv - c.conv) * (t.sessions + c.sessions), 0) AS extra_orders_per_test_period
FROM g t
JOIN g c ON t.test_group = 'treatment' AND c.test_group = 'control';
-- Результат:
--   sessions_treatment | sessions_control | conv_control_pct | conv_treatment_pct | uplift_pp | uplift_rel_pct | aov_control | aov_treatment | extra_orders_per_test_period
--   16198              | 15802            | 11.2             | 12.42              | 1.22      | 10.9           | 577         | 569           | 390
-- Відповідь: новий checkout підвищує конверсію з 11,20% до 12,42%
-- (+1,22 п. п., +10,9%) без падіння чека; за обсягу сесій тесту це
-- ≈ 390 додаткових замовлень. Ефект найбільший на iOS (+2,0 п. п.), на
-- Android — +0,5. Рішення про запуск — після перевірки значущості в
-- Python (χ², Бонферроні для платформ). (2.14)
