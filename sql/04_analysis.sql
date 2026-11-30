-- =====================================================================
-- 04_analysis.sql — робочі запити блоку 2 (завдання 2.5–2.19)
-- Проєкт «ЇжаПоруч». СУБД: SQLite. Джерело — VIEW з 02_quality_checks.sql:
--   orders_clean    — 54 899 замовлень без дублікатів і неможливих значень,
--                     з city, order_date, order_month, platform_revenue, is_late
--   customers_clean — 7 000 клієнтів, 5 міст, gender = 'unknown' замість NULL
--   couriers_clean  — vehicle_type = 'unknown' замість NULL
-- Метрики виручки — лише для status = 'delivered' (домовленості завдання).
-- Короткі відповіді на ключові питання — у 03_key_questions.sql.
-- =====================================================================


-- =====================================================================
-- Частина Б. Агрегації (GROUP BY, HAVING)
-- =====================================================================

-- ---------------------------------------------------------------------
-- 2.5. KPI по роках і зростання бізнесу (КП1)
-- active_customers — клієнти з хоча б одним доставленим замовленням.
-- ---------------------------------------------------------------------
WITH yearly AS (
    SELECT order_year                                              AS year,
           COUNT(*)                                                AS orders_all,
           SUM(status = 'delivered')                               AS delivered,
           ROUND(100.0 * AVG(status = 'cancelled'), 2)             AS cancel_pct,
           SUM(CASE WHEN status = 'delivered' THEN total_uah END)  AS gmv,
           ROUND(SUM(CASE WHEN status = 'delivered' THEN total_uah END) * 1.0
                 / SUM(status = 'delivered'), 1)                   AS aov,
           ROUND(SUM(platform_revenue), 0)                         AS platform_revenue,
           COUNT(DISTINCT CASE WHEN status = 'delivered' THEN customer_id END) AS active_customers
    FROM orders_clean
    GROUP BY order_year
)
SELECT *,
       ROUND(100.0 * (delivered * 1.0 / LAG(delivered) OVER (ORDER BY year) - 1), 1)               AS delivered_growth_pct,
       ROUND(100.0 * (gmv / LAG(gmv) OVER (ORDER BY year) - 1), 1)                                  AS gmv_growth_pct,
       ROUND(100.0 * (aov / LAG(aov) OVER (ORDER BY year) - 1), 1)                                  AS aov_growth_pct,
       ROUND(100.0 * (platform_revenue / LAG(platform_revenue) OVER (ORDER BY year) - 1), 1)        AS revenue_growth_pct,
       ROUND(100.0 * (active_customers * 1.0 / LAG(active_customers) OVER (ORDER BY year) - 1), 1)  AS customers_growth_pct
FROM yearly
ORDER BY year;
-- Результат:
--   year | orders_all | delivered | cancel_pct | gmv      | aov   | platform_revenue | active_customers | delivered_growth_pct | gmv_growth_pct | aov_growth_pct | revenue_growth_pct | customers_growth_pct
--   2024 | 21096      | 20172     | 4.38       | 12113085 | 600.5 | 2562813          | 3184             | NULL                 | NULL           | NULL           | NULL               | NULL
--   2025 | 33803      | 32483     | 3.9        | 19480462 | 599.7 | 4124851          | 4497             | 61                   | 60.8           | -0.1           | 61                 | 41.2
-- Висновок: за рік доставлених замовлень +61,0%, GMV +60,8%, дохід сервісу
-- +61,0%, активних клієнтів +41,2%. Середній чек не змінився (600 → 600 грн,
-- −0,1%): зростання дала кількість замовлень, а не дорожчі замовлення.
-- Частка скасувань знизилася з 4,38% до 3,90%.


-- ---------------------------------------------------------------------
-- 2.6. Динаміка по місяцях (КП1)
-- ---------------------------------------------------------------------
SELECT order_month                                             AS month,
       COUNT(*)                                                AS orders_all,
       SUM(status = 'delivered')                               AS delivered,
       ROUND(100.0 * AVG(status = 'cancelled'), 2)             AS cancel_pct,
       SUM(CASE WHEN status = 'delivered' THEN total_uah END)  AS gmv,
       ROUND(SUM(CASE WHEN status = 'delivered' THEN total_uah END) * 1.0
             / SUM(status = 'delivered'), 1)                   AS aov,
       ROUND(SUM(platform_revenue), 0)                         AS platform_revenue,
       COUNT(DISTINCT CASE WHEN status = 'delivered' THEN customer_id END) AS active_customers
FROM orders_clean
GROUP BY order_month
ORDER BY order_month;
-- Результат:
--   month   | orders_all | delivered | cancel_pct | gmv     | aov   | platform_revenue | active_customers
--   2024-01 | 1292       | 1209      | 6.42       | 722870  | 597.9 | 151556           | 614
--   2024-02 | 1351       | 1287      | 4.74       | 762744  | 592.7 | 162280           | 656
--   2024-03 | 1467       | 1408      | 4.02       | 835964  | 593.7 | 173462           | 713
--   2024-04 | 1483       | 1423      | 4.05       | 863612  | 606.9 | 182327           | 753
--   2024-05 | 1555       | 1487      | 4.37       | 908296  | 610.8 | 189321           | 783
--   2024-06 | 1447       | 1379      | 4.7        | 860943  | 624.3 | 181492           | 782
--   2024-07 | 1459       | 1393      | 4.52       | 818714  | 587.7 | 174057           | 820
--   2024-08 | 1649       | 1593      | 3.4        | 964382  | 605.4 | 200233           | 886
--   2024-09 | 1840       | 1766      | 4.02       | 1038735 | 588.2 | 219947           | 931
--   2024-10 | 2266       | 2177      | 3.93       | 1271594 | 584.1 | 272063           | 1107
--   2024-11 | 2415       | 2313      | 4.22       | 1424123 | 615.7 | 300779           | 1134
--   2024-12 | 2872       | 2737      | 4.7        | 1641108 | 599.6 | 355294           | 1213
--   2025-01 | 2819       | 2702      | 4.15       | 1620174 | 599.6 | 347736           | 1302
--   2025-02 | 2556       | 2457      | 3.87       | 1497278 | 609.4 | 321515           | 1220
--   2025-03 | 2728       | 2624      | 3.81       | 1601279 | 610.2 | 341793           | 1284
--   2025-04 | 2439       | 2356      | 3.4        | 1421181 | 603.2 | 306606           | 1208
--   2025-05 | 2546       | 2442      | 4.08       | 1440517 | 589.9 | 310436           | 1248
--   2025-06 | 2323       | 2240      | 3.57       | 1333006 | 595.1 | 265082           | 1281
--   2025-07 | 2283       | 2181      | 4.47       | 1275594 | 584.9 | 254922           | 1241
--   2025-08 | 2576       | 2485      | 3.53       | 1482507 | 596.6 | 291842           | 1345
--   2025-09 | 2756       | 2669      | 3.16       | 1570652 | 588.5 | 338477           | 1410
--   2025-10 | 3198       | 3078      | 3.75       | 1864852 | 605.9 | 399358           | 1523
--   2025-11 | 3512       | 3367      | 4.13       | 2034062 | 604.1 | 437054           | 1597
--   2025-12 | 4067       | 3882      | 4.55       | 2339360 | 602.6 | 510031           | 1702

-- У які місяці замовлень найбільше і найменше — в межах кожного року,
-- бо у 2025 році все більше, ніж у 2024-му (зростання маскує сезонність).
WITH m AS (
    SELECT order_year, order_month, SUM(status = 'delivered') AS delivered
    FROM orders_clean
    GROUP BY order_year, order_month
),
ranked AS (
    SELECT *,
           RANK() OVER (PARTITION BY order_year ORDER BY delivered DESC) AS rank_top,
           RANK() OVER (PARTITION BY order_year ORDER BY delivered ASC)  AS rank_bottom
    FROM m
)
SELECT order_year, order_month, delivered,
       CASE WHEN rank_top <= 3 THEN 'топ-' || rank_top ELSE 'низ-' || rank_bottom END AS position
FROM ranked
WHERE rank_top <= 3 OR rank_bottom <= 3
ORDER BY order_year, delivered DESC;
-- Результат:
--   order_year | order_month | delivered | position
--   2024       | 2024-12     | 2737      | топ-1
--   2024       | 2024-11     | 2313      | топ-2
--   2024       | 2024-10     | 2177      | топ-3
--   2024       | 2024-06     | 1379      | низ-3
--   2024       | 2024-02     | 1287      | низ-2
--   2024       | 2024-01     | 1209      | низ-1
--   2025       | 2025-12     | 3882      | топ-1
--   2025       | 2025-11     | 3367      | топ-2
--   2025       | 2025-10     | 3078      | топ-3
--   2025       | 2025-04     | 2356      | низ-3
--   2025       | 2025-06     | 2240      | низ-2
--   2025       | 2025-07     | 2181      | низ-1
-- Висновок: найбільше замовлень у жовтні–грудні в обох роках (пік — грудень:
-- 2 737 у 2024, 3 882 у 2025). Сезонний спад — улітку: у 2025 році найслабші
-- липень (2 181) і червень (2 240). У 2024 році низ — січень–лютий, бо там
-- сезонність перекриває швидке зростання на старті.


-- ---------------------------------------------------------------------
-- 2.7а. Міста: GMV, дохід сервісу, середній чек, частка ресторанів,
-- замовлень на 1 000 жителів (КП2)
-- population_k — населення в тисячах, тому delivered / population_k =
-- доставлених замовлень на 1 000 жителів (за 2 роки).
-- ---------------------------------------------------------------------
WITH city_orders AS (
    SELECT city,
           SUM(status = 'delivered')                               AS delivered,
           SUM(CASE WHEN status = 'delivered' THEN total_uah END)  AS gmv,
           SUM(platform_revenue)                                   AS revenue
    FROM orders_clean
    GROUP BY city
),
city_restaurants AS (
    SELECT city, COUNT(*) AS restaurants
    FROM restaurants
    GROUP BY city
)
SELECT o.city,
       o.delivered,
       o.gmv,
       ROUND(o.gmv * 1.0 / o.delivered, 1)                          AS aov,
       ROUND(o.revenue, 0)                                          AS platform_revenue,
       ROUND(100.0 * o.revenue / SUM(o.revenue) OVER (), 1)         AS revenue_share_pct,
       ROUND(100.0 * o.revenue / o.gmv, 1)                          AS take_rate_pct,
       r.restaurants,
       ROUND(100.0 * r.restaurants / SUM(r.restaurants) OVER (), 1) AS restaurants_share_pct,
       c.population_k,
       ROUND(o.delivered * 1.0 / c.population_k, 2)                 AS orders_per_1000_residents
FROM city_orders o
JOIN city_restaurants r ON r.city = o.city
JOIN cities c           ON c.city = o.city
ORDER BY platform_revenue DESC;
-- Результат:
--   city    | delivered | gmv      | aov   | platform_revenue | revenue_share_pct | take_rate_pct | restaurants | restaurants_share_pct | population_k | orders_per_1000_residents
--   Kyiv    | 21655     | 12742138 | 588.4 | 2734541          | 40.9              | 21.5          | 70          | 37.6                  | 2950         | 7.34
--   Lviv    | 9725      | 5463625  | 561.8 | 1165077          | 17.4              | 21.3          | 34          | 18.3                  | 720          | 13.51
--   Odesa   | 7947      | 4861244  | 611.7 | 1046849          | 15.7              | 21.5          | 30          | 16.1                  | 1010         | 7.87
--   Kharkiv | 7100      | 4440117  | 625.4 | 892263           | 13.3              | 20.1          | 26          | 14                    | 1400         | 5.07
--   Dnipro  | 6228      | 4086423  | 656.1 | 848935           | 12.7              | 20.8          | 26          | 14                    | 960          | 6.49
-- take_rate_pct — яку частку обороту сервіс залишає собі (дохід / GMV).
-- Висновок: Київ дає 40,9% доходу сервісу, маючи 37,6% ресторанів. Але
-- найглибше проникнення — у Львові: 13,5 доставлених замовлень на 1 000
-- жителів проти 7,3 у Києві та 5,1 у Харкові. Харків і Дніпро — точки
-- зростання. Найвищий середній чек у Дніпрі (656 грн), а take rate у всіх
-- містах ≈ 20–21,5%.

-- ---------------------------------------------------------------------
-- 2.7б. Кухні з понад 1 000 доставлених замовлень (HAVING)
-- ---------------------------------------------------------------------
SELECT r.cuisine,
       SUM(o.status = 'delivered')                                  AS delivered,
       SUM(CASE WHEN o.status = 'delivered' THEN o.total_uah END)   AS gmv,
       ROUND(SUM(CASE WHEN o.status = 'delivered' THEN o.total_uah END) * 1.0
             / SUM(o.status = 'delivered'), 1)                      AS aov,
       ROUND(SUM(o.platform_revenue), 0)                            AS platform_revenue,
       ROUND(SUM(o.platform_revenue) / SUM(o.status = 'delivered'), 1) AS revenue_per_order,
       COUNT(DISTINCT r.restaurant_id)                              AS restaurants
FROM orders_clean o
JOIN restaurants r ON r.restaurant_id = o.restaurant_id
GROUP BY r.cuisine
HAVING SUM(o.status = 'delivered') > 1000
ORDER BY platform_revenue DESC;
-- Результат:
--   cuisine   | delivered | gmv     | aov   | platform_revenue | revenue_per_order | restaurants
--   Pizza     | 11913     | 7259661 | 609.4 | 1503062          | 126.2             | 43
--   Sushi     | 9514      | 7676211 | 806.8 | 1501637          | 157.8             | 33
--   Asian     | 6417      | 3467710 | 540.4 | 780559           | 121.6             | 23
--   Burgers   | 5622      | 3336002 | 593.4 | 708807           | 126.1             | 17
--   Ukrainian | 6256      | 3166635 | 506.2 | 703537           | 112.5             | 20
--   Healthy   | 3356      | 2352002 | 700.8 | 516346           | 153.9             | 13
--   Georgian  | 3916      | 2037270 | 520.2 | 435060           | 111.1             | 15
--   Desserts  | 4186      | 1833826 | 438.1 | 416676           | 99.5              | 15
--   Coffee    | 1475      | 464230  | 314.7 | 121979           | 82.7              | 7
-- Висновок: Pizza і Sushi дають однаковий дохід (≈ 1,50 млн грн кожна), але
-- Sushi — з меншої кількості замовлень: чек 807 грн і 158 грн доходу з
-- замовлення проти 126 у Pizza. Healthy теж прибуткова на замовлення (154 грн).
-- Coffee — найменш цінна кухня (83 грн на замовлення).


-- =====================================================================
-- Частина В. З'єднання (JOIN)
-- =====================================================================

-- ---------------------------------------------------------------------
-- 2.8. Пастка дублів після JOIN
-- ---------------------------------------------------------------------
SELECT '1. orders_clean'                    AS step, COUNT(*) AS rows_cnt FROM orders_clean
UNION ALL
SELECT '2. orders_clean JOIN customers (сира)', COUNT(*)
FROM orders_clean o
JOIN customers c ON c.customer_id = o.customer_id
UNION ALL
SELECT '3. orders_clean JOIN customers_clean', COUNT(*)
FROM orders_clean o
JOIN customers_clean c ON c.customer_id = o.customer_id;
-- Результат:
--   step                                  | rows_cnt
--   1. orders_clean                       | 54899
--   2. orders_clean JOIN customers (сира) | 55094
--   3. orders_clean JOIN customers_clean  | 54899
-- Висновок: з сирою customers рядків стало більше на 195, бо в ній
-- 25 клієнтів записані двічі, і кожне їхнє замовлення JOIN повторює двічі.
-- GMV при цьому завищився б на 114 458 грн. З customers_clean кількість не
-- змінилася: 54 899 = 54 899. Перевірка: COUNT(*) до і після JOIN.

-- Наскільки це спотворило б метрику: GMV з сирою і з чистою таблицею.
SELECT 'JOIN customers (сира)' AS variant,
       SUM(o.total_uah)        AS gmv
FROM orders_clean o
JOIN customers c ON c.customer_id = o.customer_id
WHERE o.status = 'delivered'
UNION ALL
SELECT 'JOIN customers_clean', SUM(o.total_uah)
FROM orders_clean o
JOIN customers_clean c ON c.customer_id = o.customer_id
WHERE o.status = 'delivered';
-- Результат:
--   variant               | gmv
--   JOIN customers (сира) | 31708005
--   JOIN customers_clean  | 31593547


-- ---------------------------------------------------------------------
-- 2.9. INNER чи LEFT JOIN з погодою
-- ---------------------------------------------------------------------
SELECT 'INNER JOIN' AS join_type,
       COUNT(*)     AS orders_cnt,
       SUM(CASE WHEN o.status = 'delivered' THEN o.total_uah END) AS gmv
FROM orders_clean o
JOIN weather_daily w ON w.city = o.city AND w.date = o.order_date
UNION ALL
SELECT 'LEFT JOIN', COUNT(*),
       SUM(CASE WHEN o.status = 'delivered' THEN o.total_uah END)
FROM orders_clean o
LEFT JOIN weather_daily w ON w.city = o.city AND w.date = o.order_date;
-- Результат:
--   join_type  | orders_cnt | gmv
--   INNER JOIN | 54736      | 31502141
--   LEFT JOIN  | 54899      | 31593547
-- Висновок: INNER JOIN «згубив» 163 замовлення (54 899 → 54 736) і 91 406 грн
-- GMV, бо для 12 днів «місто × дата» немає погоди. Для GMV правильний
-- LEFT JOIN: замовлення відбулися незалежно від того, чи записали погоду.
-- INNER JOIN доречний лише там, де аналізуємо саме вплив погоди (2.10.1).


-- ---------------------------------------------------------------------
-- 2.10. Що сповільнює доставку (КП3). Лише доставлені замовлення.
-- 2.10.1. Погода × тип транспорту: середній час і частка запізнень.
-- Таблицю 4 × 3 будую умовною агрегацією (CASE всередині AVG).
-- Замовлення без погоди (unknown) і кур'єрів без транспорту не входять.
-- ---------------------------------------------------------------------
SELECT w.condition,
       COUNT(*)                                                            AS delivered,
       ROUND(AVG(CASE WHEN k.vehicle_type = 'bike'    THEN o.delivery_time_min END), 1) AS time_bike,
       ROUND(AVG(CASE WHEN k.vehicle_type = 'scooter' THEN o.delivery_time_min END), 1) AS time_scooter,
       ROUND(AVG(CASE WHEN k.vehicle_type = 'car'     THEN o.delivery_time_min END), 1) AS time_car,
       ROUND(100.0 * AVG(CASE WHEN k.vehicle_type = 'bike'    THEN o.is_late END), 1)   AS late_pct_bike,
       ROUND(100.0 * AVG(CASE WHEN k.vehicle_type = 'scooter' THEN o.is_late END), 1)   AS late_pct_scooter,
       ROUND(100.0 * AVG(CASE WHEN k.vehicle_type = 'car'     THEN o.is_late END), 1)   AS late_pct_car
FROM orders_clean o
JOIN weather_daily w   ON w.city = o.city AND w.date = o.order_date
JOIN couriers_clean k  ON k.courier_id = o.courier_id
WHERE o.status = 'delivered'
  AND k.vehicle_type <> 'unknown'
GROUP BY w.condition
ORDER BY CASE w.condition WHEN 'clear' THEN 1 WHEN 'cloudy' THEN 2 WHEN 'rain' THEN 3 ELSE 4 END;
-- Результат:
--   condition | delivered | time_bike | time_scooter | time_car | late_pct_bike | late_pct_scooter | late_pct_car
--   clear     | 24844     | 39.3      | 34.1         | 35.6     | 34.9          | 16.3             | 21.2
--   cloudy    | 13819     | 39.2      | 34.2         | 35.4     | 34.1          | 17.1             | 21.5
--   rain      | 8902      | 44.1      | 35.8         | 36.5     | 56            | 22.1             | 24.7
--   snow      | 4386      | 48.7      | 38.3         | 38.8     | 71.8          | 30.5             | 35
-- Висновок: проблема — велосипеди. Навіть у ясну погоду велокур'єр
-- запізнюється в 34,9% замовлень (скутер — 16,3%, авто — 21,2%). У дощ —
-- 56%, у сніг — 71,8%, і доставка триває 48,7 хв проти 38–39 на скутері чи
-- авто. Скутер — найшвидший транспорт за будь-якої погоди.

-- ---------------------------------------------------------------------
-- 2.10.2. За годиною замовлення
-- ---------------------------------------------------------------------
SELECT CAST(strftime('%H', order_datetime) AS INTEGER) AS hour,
       COUNT(*)                                  AS delivered,
       ROUND(AVG(delivery_time_min), 1)          AS avg_time_min,
       ROUND(AVG(promised_time_min), 1)          AS avg_promised_min,
       ROUND(100.0 * AVG(is_late), 1)            AS late_pct
FROM orders_clean
WHERE status = 'delivered'
GROUP BY hour
ORDER BY hour;
-- Результат:
--   hour | delivered | avg_time_min | avg_promised_min | late_pct
--   0    | 422       | 34.8         | 42.1             | 19
--   1    | 197       | 35.5         | 42.5             | 17.8
--   2    | 105       | 35.5         | 42.6             | 21.9
--   3    | 31        | 34.5         | 41.6             | 16.1
--   4    | 58        | 33           | 42.4             | 10.3
--   5    | 61        | 35.9         | 41.5             | 24.6
--   6    | 185       | 36.3         | 42.1             | 25.9
--   7    | 597       | 35.1         | 42.2             | 18.4
--   8    | 1254      | 35           | 42               | 18.3
--   9    | 1579      | 35.1         | 41.9             | 20.5
--   10   | 2029      | 34.3         | 41.7             | 18
--   11   | 3116      | 35.3         | 42.1             | 20
--   12   | 4953      | 40.5         | 42.1             | 39.3
--   13   | 4737      | 40.2         | 41.7             | 38.8
--   14   | 2973      | 34.7         | 41.8             | 19.8
--   15   | 2157      | 35.2         | 41.9             | 20
--   16   | 2380      | 34.8         | 41.7             | 19.2
--   17   | 3356      | 34.7         | 41.9             | 19
--   18   | 4911      | 40.2         | 41.8             | 38.3
--   19   | 5850      | 40.3         | 41.9             | 38.2
--   20   | 5105      | 40.4         | 41.9             | 39.1
--   21   | 3598      | 34.8         | 41.9             | 19.6
--   22   | 1981      | 34.8         | 41.7             | 20.7
--   23   | 1020      | 35.2         | 42               | 19.6
-- Висновок: у години пік (12–13 і 18–20) доставка триває ≈ 40 хв замість
-- ≈ 35, і запізнюється ≈ 39% замовлень проти ≈ 19% в інші години. Обіцяний
-- час при цьому однаковий цілий день (≈ 42 хв): формула не враховує пік.

-- ---------------------------------------------------------------------
-- 2.10.3. За групами відстані
-- ---------------------------------------------------------------------
SELECT CASE
           WHEN distance_km < 2 THEN '1) 0–2 км'
           WHEN distance_km < 4 THEN '2) 2–4 км'
           WHEN distance_km < 6 THEN '3) 4–6 км'
           ELSE '4) 6+ км'
       END                               AS distance_group,
       COUNT(*)                          AS delivered,
       ROUND(AVG(delivery_time_min), 1)  AS avg_time_min,
       ROUND(AVG(promised_time_min), 1)  AS avg_promised_min,
       ROUND(100.0 * AVG(is_late), 1)    AS late_pct
FROM orders_clean
WHERE status = 'delivered'
GROUP BY distance_group
ORDER BY distance_group;
-- Результат:
--   distance_group | delivered | avg_time_min | avg_promised_min | late_pct
--   1) 0–2 км      | 10909     | 31           | 35               | 28.9
--   2) 2–4 км      | 26900     | 35.7         | 40.4             | 27.3
--   3) 4–6 км      | 10445     | 42.3         | 46.8             | 29.7
--   4) 6+ км       | 4401      | 53.8         | 56.8             | 36.1
-- Висновок: час зростає з відстанню (31 → 54 хв), але обіцянка теж
-- зростає, тому до 6 км частка запізнень майже однакова (27–30%). На 6+ км —
-- 36%: для далеких замовлень формула обіцяє замало.

-- ---------------------------------------------------------------------
-- 2.10.4. За досвідом кур'єра на дату замовлення
-- julianday() — аналог DATE_DIFF у SQLite: різниця дат у днях.
-- ---------------------------------------------------------------------
WITH exp AS (
    SELECT o.delivery_time_min, o.is_late,
           julianday(o.order_date) - julianday(k.hire_date) AS experience_days
    FROM orders_clean o
    JOIN couriers_clean k ON k.courier_id = o.courier_id
    WHERE o.status = 'delivered'
)
SELECT CASE
           WHEN experience_days < 60  THEN '1) до 60 днів'
           WHEN experience_days <= 180 THEN '2) 60–180 днів'
           ELSE '3) понад 180 днів'
       END                               AS experience_group,
       COUNT(*)                          AS delivered,
       ROUND(AVG(delivery_time_min), 1)  AS avg_time_min,
       ROUND(100.0 * AVG(is_late), 1)    AS late_pct
FROM exp
GROUP BY experience_group
ORDER BY experience_group;
-- Результат:
--   experience_group  | delivered | avg_time_min | late_pct
--   1) до 60 днів     | 5366      | 41.6         | 45.7
--   2) 60–180 днів    | 11413     | 38.5         | 32.2
--   3) понад 180 днів | 35876     | 36.6         | 25.3
-- Висновок: новачки (до 60 днів) запізнюються в 45,7% замовлень,
-- досвідчені (понад 180 днів) — у 25,3%. Різниця в часі — 5 хв.


-- ---------------------------------------------------------------------
-- 2.11. Запізнення, оцінки і скасування (КП4)
-- 2.11.1. Середня оцінка: вчасно чи із запізненням
-- ---------------------------------------------------------------------
SELECT CASE WHEN is_late = 1 THEN 'із запізненням' ELSE 'вчасно' END AS delivery,
       COUNT(*)                                    AS delivered,
       COUNT(customer_rating)                      AS rated,
       ROUND(100.0 * COUNT(customer_rating) / COUNT(*), 1) AS rated_pct,
       ROUND(AVG(customer_rating), 2)              AS avg_rating
FROM orders_clean
WHERE status = 'delivered'
GROUP BY delivery;
-- Результат:
--   delivery       | delivered | rated | rated_pct | avg_rating
--   вчасно         | 37456     | 16803 | 44.9      | 4.51
--   із запізненням | 15199     | 6735  | 44.3      | 3.35

-- ---------------------------------------------------------------------
-- 2.11.2. Оцінка за розміром запізнення (late_min = факт − обіцянка)
-- ---------------------------------------------------------------------
SELECT CASE
           WHEN late_min <= 0  THEN '1) вчасно'
           WHEN late_min <= 10 THEN '2) до 10 хв'
           WHEN late_min <= 20 THEN '3) 10–20 хв'
           ELSE '4) понад 20 хв'
       END                                     AS lateness,
       COUNT(*)                                AS delivered,
       COUNT(customer_rating)                  AS rated,
       ROUND(AVG(customer_rating), 2)          AS avg_rating,
       ROUND(100.0 * AVG(CASE WHEN customer_rating IS NOT NULL
                              THEN customer_rating <= 2 END), 1) AS low_rating_pct
FROM orders_clean
WHERE status = 'delivered'
GROUP BY lateness
ORDER BY lateness;
-- Результат:
--   lateness       | delivered | rated | avg_rating | low_rating_pct
--   1) вчасно      | 37456     | 16803 | 4.51       | 0
--   2) до 10 хв    | 11915     | 5315  | 3.45       | 4.6
--   3) 10–20 хв    | 2763      | 1208  | 3.07       | 15.6
--   4) понад 20 хв | 521       | 212   | 2.56       | 43.9
-- low_rating_pct — частка оцінок 1–2 серед тих, хто оцінив.
-- Висновок: оцінка падає з кожною хвилиною запізнення: вчасно — 4,51,
-- до 10 хв — 3,45, 10–20 хв — 3,07, понад 20 хв — 2,56. При запізненні
-- понад 20 хв 43,9% оцінок — 1–2 бали; у доставлених вчасно таких немає.
-- Частка тих, хто ставить оцінку, однакова (≈ 44–45%), отже порівняння чесне.

-- ---------------------------------------------------------------------
-- 2.11.3. Частка скасувань за погодою і топ причин скасування
-- ---------------------------------------------------------------------
SELECT COALESCE(w.condition, 'unknown')          AS condition,
       COUNT(*)                                  AS orders_all,
       SUM(o.status = 'cancelled')               AS cancelled,
       ROUND(100.0 * AVG(o.status = 'cancelled'), 2) AS cancel_pct,
       -- частки причин серед скасованих (для доставлених CASE дає NULL, і AVG їх пропускає)
       ROUND(100.0 * AVG(CASE WHEN o.status = 'cancelled' THEN o.cancel_reason = 'long_wait' END), 1)         AS long_wait_share_pct,
       ROUND(100.0 * AVG(CASE WHEN o.status = 'cancelled' THEN o.cancel_reason = 'courier_not_found' END), 1) AS courier_not_found_share_pct
FROM orders_clean o
LEFT JOIN weather_daily w ON w.city = o.city AND w.date = o.order_date
GROUP BY COALESCE(w.condition, 'unknown')
ORDER BY cancel_pct DESC;
-- Результат:
--   condition | orders_all | cancelled | cancel_pct | long_wait_share_pct | courier_not_found_share_pct
--   snow      | 4754       | 309       | 6.5        | 24.9                | 20.1
--   unknown   | 163        | 7         | 4.29       | 57.1                | 0
--   rain      | 9379       | 379       | 4.04       | 27.7                | 14
--   clear     | 26140      | 1036      | 3.96       | 31                  | 15.1
--   cloudy    | 14463      | 513       | 3.55       | 28.5                | 14.2

SELECT cancel_reason,
       COUNT(*)                                             AS cancelled,
       ROUND(100.0 * COUNT(*) / SUM(COUNT(*)) OVER (), 1)   AS share_pct
FROM orders_clean
WHERE status = 'cancelled'
GROUP BY cancel_reason
ORDER BY cancelled DESC;
-- Результат:
--   cancel_reason         | cancelled | share_pct
--   customer_changed_mind | 918       | 40.9
--   long_wait             | 653       | 29.1
--   courier_not_found     | 344       | 15.3
--   restaurant_closed     | 329       | 14.7
-- Висновок: у сніг скасовують 6,5% замовлень проти 3,5–4,0% в іншу
-- погоду, і там частіше не знаходиться кур'єр (20% скасувань проти 14–15%).
-- Головна причина скасувань загалом — клієнт передумав (41%), далі — довге
-- очікування (29%). Для 163 замовлень без погоди (unknown) вибірка замала.


-- ---------------------------------------------------------------------
-- 2.12. Канали залучення і CAC (КП5)
-- Крок 1 (CTE per_customer): метрики кожного клієнта, включно з тими,
--   хто нічого не замовив (LEFT JOIN, інакше «цінність» завищиться).
-- Крок 2 (CTE channel_value): середні по каналу.
-- Крок 3 (CTE cac): витрати 2024–2025 / нові клієнти 2024–2025.
-- Для чесного порівняння з CAC дохід на клієнта беру для тієї самої
-- когорти — клієнтів, що зареєструвалися в 2024–2025.
-- ---------------------------------------------------------------------
WITH per_customer AS (
    SELECT c.customer_id, c.acquisition_channel, c.signup_date,
           COUNT(o.order_id)                AS orders_cnt,
           COALESCE(SUM(o.total_uah), 0)    AS gmv,
           COALESCE(SUM(o.platform_revenue), 0) AS revenue
    FROM customers_clean c
    LEFT JOIN orders_clean o
           ON o.customer_id = c.customer_id
          AND o.status = 'delivered'
    GROUP BY c.customer_id, c.acquisition_channel, c.signup_date
),
channel_value AS (
    SELECT acquisition_channel                                   AS channel,
           COUNT(*)                                              AS customers,
           ROUND(AVG(orders_cnt), 2)                             AS orders_per_customer,
           ROUND(AVG(gmv), 0)                                    AS gmv_per_customer,
           ROUND(AVG(revenue), 0)                                AS revenue_per_customer,
           SUM(signup_date >= '2024-01-01')                      AS new_customers_2024_25,
           AVG(CASE WHEN signup_date >= '2024-01-01' THEN revenue END) AS revenue_per_new_customer
    FROM per_customer
    GROUP BY acquisition_channel
),
cac AS (
    SELECT channel, SUM(spend_uah) AS spend_2024_25
    FROM marketing_spend
    WHERE month BETWEEN '2024-01-01' AND '2025-12-01'
    GROUP BY channel
)
SELECT v.channel,
       v.customers,
       v.orders_per_customer,
       v.gmv_per_customer,
       v.revenue_per_customer,
       v.new_customers_2024_25,
       ROUND(v.revenue_per_new_customer, 0)                          AS revenue_per_new_customer,
       COALESCE(c.spend_2024_25, 0)                                  AS spend_2024_25,
       ROUND(COALESCE(c.spend_2024_25, 0) * 1.0 / v.new_customers_2024_25, 0) AS cac,
       ROUND(v.revenue_per_new_customer
             / NULLIF(c.spend_2024_25 * 1.0 / v.new_customers_2024_25, 0), 1) AS revenue_to_cac
FROM channel_value v
LEFT JOIN cac c ON c.channel = v.channel
ORDER BY revenue_to_cac;
-- Результат:
--   channel    | customers | orders_per_customer | gmv_per_customer | revenue_per_customer | new_customers_2024_25 | revenue_per_new_customer | spend_2024_25 | cac | revenue_to_cac
--   organic    | 2108      | 9.13                | 5471             | 1178                 | 1781                  | 1093                     | 0             | 0   | NULL
--   tiktok     | 969       | 2.9                 | 1732             | 348                  | 810                   | 365                      | 335150        | 414 | 0.9
--   instagram  | 1519      | 5.32                | 3207             | 666                  | 1271                  | 649                      | 464930        | 366 | 1.8
--   google_ads | 1529      | 7.48                | 4499             | 958                  | 1306                  | 974                      | 526250        | 403 | 2.4
--   referral   | 875       | 12.67               | 7581             | 1590                 | 733                   | 1551                     | 73300         | 100 | 15.5
-- revenue_to_cac — у скільки разів дохід сервісу від нового клієнта
-- перевищує вартість його залучення (organic — без витрат, тому NULL).
-- Висновок: TikTok не окупається: новий клієнт приносить 365 грн доходу
-- сервісу, а коштує 414 грн (0,9). Instagram окупається у 1,8 раза, Google
-- Ads — у 2,4. Referral — найкращий канал: CAC 100 грн, 12,7 замовлення на
-- клієнта, окупність 15,5. Обмеження: дохід — лише за наявний період, не
-- повний LTV; клієнти, що прийшли наприкінці 2025, ще не встигли замовити.


-- ---------------------------------------------------------------------
-- 2.13. Промокоди (КП6). Лише доставлені замовлення.
-- У FREEDEL знижка не в discount_uah, а в delivery_fee_uah = 0.
-- ---------------------------------------------------------------------
SELECT COALESCE(promo_code, 'no_promo')     AS promo,
       COUNT(*)                             AS delivered,
       ROUND(AVG(subtotal_uah), 1)          AS avg_subtotal,
       ROUND(AVG(total_uah), 1)             AS aov,
       SUM(discount_uah)                    AS discounts_sum,
       ROUND(AVG(delivery_fee_uah), 1)      AS avg_delivery_fee,
       ROUND(SUM(platform_revenue), 0)      AS platform_revenue,
       ROUND(AVG(platform_revenue), 1)      AS revenue_per_order
FROM orders_clean
WHERE status = 'delivered'
GROUP BY promo
ORDER BY delivered DESC;
-- Результат:
--   promo     | delivered | avg_subtotal | aov   | discounts_sum | avg_delivery_fee | platform_revenue | revenue_per_order
--   no_promo  | 42175     | 586.3        | 610.4 | 0             | 24.2             | 5916695          | 140.3
--   WELCOME20 | 3472      | 597.4        | 520.4 | 355840        | 25.6             | 143266           | 41.3
--   FREEDEL   | 3298      | 593.2        | 593.2 | 0             | 0                | 388135           | 117.7
--   FRIDAY15  | 2352      | 623.7        | 552.7 | 220039        | 22.5             | 123887           | 52.7
--   SUMMER10  | 1358      | 614.9        | 577.7 | 83518         | 24.3             | 115680           | 85.2
-- Висновок: промокоди не збільшують чек суттєво: середній subtotal
-- 586 грн без промокоду, 597 з WELCOME20 і 624 з FRIDAY15 (+6%). Натомість
-- дохід сервісу з замовлення падає: 140 грн без промокоду, 41 з WELCOME20,
-- 53 з FRIDAY15, бо знижку оплачує сервіс. У FREEDEL знижки «не видно»
-- (discounts_sum = 0), але дохід нижчий на ≈ 23 грн через нульову доставку.

-- Чи замовляють ще раз ті, хто прийшов з WELCOME20? Порівнюю з клієнтами,
-- чиє перше доставлене замовлення було без промокоду.
WITH numbered AS (
    SELECT customer_id, promo_code,
           ROW_NUMBER() OVER (PARTITION BY customer_id ORDER BY order_datetime) AS order_number,
           COUNT(*)     OVER (PARTITION BY customer_id)                         AS total_orders
    FROM orders_clean
    WHERE status = 'delivered'
),
first_orders AS (
    SELECT customer_id,
           CASE WHEN promo_code = 'WELCOME20' THEN 'перше з WELCOME20'
                WHEN promo_code IS NULL      THEN 'перше без промокоду'
                ELSE 'перше з іншим промокодом' END AS first_order_type,
           total_orders
    FROM numbered
    WHERE order_number = 1
)
SELECT first_order_type,
       COUNT(*)                                      AS customers,
       SUM(total_orders >= 2)                        AS repeat_customers,
       ROUND(100.0 * AVG(total_orders >= 2), 1)      AS repeat_pct,
       ROUND(AVG(total_orders), 2)                   AS avg_orders
FROM first_orders
GROUP BY first_order_type
ORDER BY customers DESC;
-- Результат:
--   first_order_type         | customers | repeat_customers | repeat_pct | avg_orders
--   перше з WELCOME20        | 3462      | 2464             | 71.2       | 7.92
--   перше без промокоду      | 2381      | 1769             | 74.3       | 9.35
--   перше з іншим промокодом | 375       | 280              | 74.7       | 7.99
-- Висновок: WELCOME20 не покращує утримання: ще раз замовили 71,2%
-- клієнтів, які прийшли з ним, і 74,3% тих, чиє перше замовлення було без
-- промокоду. Але без нього цих клієнтів могло б і не бути взагалі. Це
-- кореляція, а не експеримент (див. Python 4.16).


-- ---------------------------------------------------------------------
-- 2.14. A/B-тест нового checkout (КП7)
-- Медіани в SQLite немає: беру середнє з одного або двох центральних
-- значень після ROW_NUMBER (n непарне → одне значення, парне → два).
-- ---------------------------------------------------------------------
WITH ranked AS (
    SELECT test_group, checkout_time_sec,
           ROW_NUMBER() OVER (PARTITION BY test_group ORDER BY checkout_time_sec) AS rn,
           COUNT(*)     OVER (PARTITION BY test_group)                            AS n
    FROM ab_test_sessions
),
medians AS (
    SELECT test_group, AVG(checkout_time_sec) AS median_checkout_sec
    FROM ranked
    WHERE rn IN ((n + 1) / 2, (n + 2) / 2)
    GROUP BY test_group
)
SELECT a.test_group,
       COUNT(*)                                          AS sessions,
       ROUND(100.0 * COUNT(*) / SUM(COUNT(*)) OVER (), 1) AS sessions_share_pct,
       SUM(a.converted)                                  AS conversions,
       ROUND(100.0 * AVG(a.converted), 2)                AS conversion_pct,
       ROUND(AVG(a.order_value_uah), 1)                  AS avg_order_value,
       ROUND(AVG(a.checkout_time_sec), 1)                AS avg_checkout_sec,
       m.median_checkout_sec
FROM ab_test_sessions a
JOIN medians m ON m.test_group = a.test_group
GROUP BY a.test_group, m.median_checkout_sec
ORDER BY a.test_group;
-- Результат:
--   test_group | sessions | sessions_share_pct | conversions | conversion_pct | avg_order_value | avg_checkout_sec | median_checkout_sec
--   control    | 15802    | 49.4               | 1770        | 11.2           | 576.8           | 96.3             | 83
--   treatment  | 16198    | 50.6               | 2012        | 12.42          | 569.3           | 80.9             | 70
-- Висновок: групи майже рівні (49,4% / 50,6%). Конверсія зросла з 11,20%
-- до 12,42% (+1,22 п. п., відносно +10,9%), медіана часу на checkout
-- скоротилася з 83 до 70 с. Середній чек майже не змінився (577 → 569 грн).
-- Чи це не випадковість — перевіряємо χ²-тестом у Python (4.5).

SELECT device_os,
       SUM(test_group = 'control')                                          AS sessions_control,
       SUM(test_group = 'treatment')                                        AS sessions_treatment,
       ROUND(100.0 * AVG(CASE WHEN test_group = 'control'   THEN converted END), 2) AS conv_control_pct,
       ROUND(100.0 * AVG(CASE WHEN test_group = 'treatment' THEN converted END), 2) AS conv_treatment_pct,
       ROUND(100.0 * (AVG(CASE WHEN test_group = 'treatment' THEN converted END)
                    - AVG(CASE WHEN test_group = 'control'   THEN converted END)), 2) AS uplift_pp
FROM ab_test_sessions
GROUP BY device_os
ORDER BY uplift_pp DESC;
-- Результат:
--   device_os | sessions_control | sessions_treatment | conv_control_pct | conv_treatment_pct | uplift_pp
--   iOS       | 6622             | 6736               | 11.45            | 13.46              | 2.02
--   Web       | 2138             | 2195               | 9.12             | 10.39              | 1.27
--   Android   | 7042             | 7267               | 11.6             | 12.07              | 0.47
-- Висновок: ефект найбільший на iOS (+2,0 п. п.), на Web +1,3,
-- на Android лише +0,5. Значущість по сегментах перевіримо з поправкою
-- Бонферроні (Python 4.8).


-- =====================================================================
-- Частина Г. Віконні функції
-- =====================================================================

-- ---------------------------------------------------------------------
-- 2.15. ROW_NUMBER: номер замовлення в історії клієнта
-- Нумерую лише доставлені замовлення.
-- ---------------------------------------------------------------------
WITH numbered AS (
    SELECT o.*,
           ROW_NUMBER() OVER (PARTITION BY customer_id ORDER BY order_datetime) AS order_number
    FROM orders_clean o
    WHERE status = 'delivered'
)
SELECT CASE WHEN order_number = 1 THEN '1) перше'
            WHEN order_number <= 5 THEN '2) 2–5-те'
            ELSE '3) 6-те і далі' END              AS order_in_history,
       COUNT(*)                                    AS delivered,
       ROUND(AVG(total_uah), 1)                    AS aov,
       ROUND(100.0 * AVG(promo_code IS NOT NULL), 1) AS promo_pct,
       ROUND(100.0 * AVG(COALESCE(promo_code, '') = 'WELCOME20'), 1) AS welcome20_pct,
       ROUND(AVG(platform_revenue), 1)             AS revenue_per_order
FROM numbered
GROUP BY order_in_history
ORDER BY order_in_history;
-- Результат:
--   order_in_history | delivered | aov   | promo_pct | welcome20_pct | revenue_per_order
--   1) перше         | 6218      | 557.9 | 61.7      | 55.7          | 83.4
--   2) 2–5-те        | 14572     | 607.4 | 13.7      | 0.1           | 134.5
--   3) 6-те і далі   | 31865     | 604.9 | 14.6      | 0             | 132.1
-- COALESCE потрібен, бо порівняння з NULL дає NULL, і AVG рахував би частку
-- лише серед замовлень з промокодом.
-- Висновок: перше замовлення дешевше (558 грн проти ≈ 605) і в 62% випадків
-- з промокодом (56% усіх перших замовлень — з WELCOME20). Тому дохід сервісу з першого
-- замовлення — 83 грн проти ≈ 133 з наступних. З другого замовлення
-- користування промокодами стабільне: ≈ 14%.


-- ---------------------------------------------------------------------
-- 2.16. RANK: топ-3 ресторани за GMV у кожному місті, 2025 рік
-- ---------------------------------------------------------------------
WITH rest_gmv AS (
    SELECT o.city, r.restaurant_name, r.cuisine,
           SUM(o.total_uah) AS gmv,
           COUNT(*)         AS delivered
    FROM orders_clean o
    JOIN restaurants r ON r.restaurant_id = o.restaurant_id
    WHERE o.status = 'delivered' AND o.order_year = 2025
    GROUP BY o.city, r.restaurant_id, r.restaurant_name, r.cuisine
),
ranked AS (
    SELECT *,
           RANK() OVER (PARTITION BY city ORDER BY gmv DESC)    AS rnk,
           ROUND(100.0 * gmv / SUM(gmv) OVER (PARTITION BY city), 1) AS city_gmv_share_pct
    FROM rest_gmv
)
SELECT city, rnk, restaurant_name, cuisine, gmv, delivered, city_gmv_share_pct
FROM ranked
WHERE rnk <= 3
ORDER BY city, rnk;
-- Результат:
--   city    | rnk | restaurant_name | cuisine   | gmv    | delivered | city_gmv_share_pct
--   Dnipro  | 1   | Little Maki     | Sushi     | 426252 | 420       | 17.2
--   Dnipro  | 2   | Lucky Salad     | Healthy   | 322855 | 373       | 13.1
--   Dnipro  | 3   | Little Roll     | Sushi     | 214584 | 203       | 8.7
--   Kharkiv | 1   | Happy Maki      | Sushi     | 256482 | 329       | 9.3
--   Kharkiv | 2   | Golden Pizza    | Pizza     | 241396 | 474       | 8.8
--   Kharkiv | 3   | Royal Sushi     | Sushi     | 193475 | 182       | 7
--   Kyiv    | 1   | Big Patty       | Burgers   | 424583 | 747       | 5.3
--   Kyiv    | 2   | Green Noodle    | Asian     | 359852 | 501       | 4.5
--   Kyiv    | 3   | Royal Roll      | Sushi     | 349580 | 335       | 4.4
--   Lviv    | 1   | Fresh Patty     | Burgers   | 277945 | 496       | 8.3
--   Lviv    | 2   | Golden Khata    | Ukrainian | 236620 | 484       | 7.1
--   Lviv    | 3   | Golden Pizzeria | Pizza     | 184495 | 367       | 5.5
--   Odesa   | 1   | Lucky Pizzeria  | Pizza     | 262171 | 334       | 8.9
--   Odesa   | 2   | Urban Slice     | Pizza     | 198345 | 323       | 6.7
--   Odesa   | 3   | Sunny Donut     | Desserts  | 183643 | 325       | 6.2
-- Висновок: у Дніпрі лідер концентрує 17,2% GMV міста (Little Maki), а в
-- Києві навіть №1 дає лише 5,3%: що більше ринок, то менша залежність від
-- окремого ресторану. У топ-3 найчастіше суші та піца.


-- ---------------------------------------------------------------------
-- 2.17. LAG: зміна GMV до попереднього місяця і до того самого місяця
-- минулого року (для KPI на дашборді)
-- ---------------------------------------------------------------------
WITH monthly AS (
    SELECT order_month AS month,
           SUM(total_uah) AS gmv
    FROM orders_clean
    WHERE status = 'delivered'
    GROUP BY order_month
)
SELECT month,
       gmv,
       LAG(gmv) OVER (ORDER BY month)                                   AS gmv_prev_month,
       ROUND(100.0 * (gmv / LAG(gmv) OVER (ORDER BY month) - 1), 1)     AS mom_pct,
       LAG(gmv, 12) OVER (ORDER BY month)                               AS gmv_same_month_ly,
       ROUND(100.0 * (gmv / LAG(gmv, 12) OVER (ORDER BY month) - 1), 1) AS yoy_pct
FROM monthly
ORDER BY month;
-- Результат:
--   month   | gmv     | gmv_prev_month | mom_pct | gmv_same_month_ly | yoy_pct
--   2024-01 | 722870  | NULL           | NULL    | NULL              | NULL
--   2024-02 | 762744  | 722870         | 5.5     | NULL              | NULL
--   2024-03 | 835964  | 762744         | 9.6     | NULL              | NULL
--   2024-04 | 863612  | 835964         | 3.3     | NULL              | NULL
--   2024-05 | 908296  | 863612         | 5.2     | NULL              | NULL
--   2024-06 | 860943  | 908296         | -5.2    | NULL              | NULL
--   2024-07 | 818714  | 860943         | -4.9    | NULL              | NULL
--   2024-08 | 964382  | 818714         | 17.8    | NULL              | NULL
--   2024-09 | 1038735 | 964382         | 7.7     | NULL              | NULL
--   2024-10 | 1271594 | 1038735        | 22.4    | NULL              | NULL
--   2024-11 | 1424123 | 1271594        | 12      | NULL              | NULL
--   2024-12 | 1641108 | 1424123        | 15.2    | NULL              | NULL
--   2025-01 | 1620174 | 1641108        | -1.3    | 722870            | 124.1
--   2025-02 | 1497278 | 1620174        | -7.6    | 762744            | 96.3
--   2025-03 | 1601279 | 1497278        | 6.9     | 835964            | 91.5
--   2025-04 | 1421181 | 1601279        | -11.2   | 863612            | 64.6
--   2025-05 | 1440517 | 1421181        | 1.4     | 908296            | 58.6
--   2025-06 | 1333006 | 1440517        | -7.5    | 860943            | 54.8
--   2025-07 | 1275594 | 1333006        | -4.3    | 818714            | 55.8
--   2025-08 | 1482507 | 1275594        | 16.2    | 964382            | 53.7
--   2025-09 | 1570652 | 1482507        | 5.9     | 1038735           | 51.2
--   2025-10 | 1864852 | 1570652        | 18.7    | 1271594           | 46.7
--   2025-11 | 2034062 | 1864852        | 9.1     | 1424123           | 42.8
--   2025-12 | 2339360 | 2034062        | 15      | 1641108           | 42.5
-- Висновок: кожен місяць 2025 року більший за той самий місяць 2024-го,
-- але темп YoY сповільнюється: +124% у січні, +55% улітку, +42,5% у грудні.
-- Найбільше місячне падіння — квітень 2025 (−11,2% до березня).


-- ---------------------------------------------------------------------
-- 2.18.1. Накопичений GMV з початку року (running total)
-- ---------------------------------------------------------------------
WITH monthly AS (
    SELECT order_year AS year, order_month AS month, SUM(total_uah) AS gmv
    FROM orders_clean
    WHERE status = 'delivered'
    GROUP BY order_year, order_month
)
SELECT year, month, gmv,
       SUM(gmv) OVER (PARTITION BY year ORDER BY month) AS gmv_ytd
FROM monthly
ORDER BY month;
-- Результат:
--   year | month   | gmv     | gmv_ytd
--   2024 | 2024-01 | 722870  | 722870
--   2024 | 2024-02 | 762744  | 1485614
--   2024 | 2024-03 | 835964  | 2321578
--   2024 | 2024-04 | 863612  | 3185190
--   2024 | 2024-05 | 908296  | 4093486
--   2024 | 2024-06 | 860943  | 4954429
--   2024 | 2024-07 | 818714  | 5773143
--   2024 | 2024-08 | 964382  | 6737525
--   2024 | 2024-09 | 1038735 | 7776260
--   2024 | 2024-10 | 1271594 | 9047854
--   2024 | 2024-11 | 1424123 | 10471977
--   2024 | 2024-12 | 1641108 | 12113085
--   2025 | 2025-01 | 1620174 | 1620174
--   2025 | 2025-02 | 1497278 | 3117452
--   2025 | 2025-03 | 1601279 | 4718731
--   2025 | 2025-04 | 1421181 | 6139912
--   2025 | 2025-05 | 1440517 | 7580429
--   2025 | 2025-06 | 1333006 | 8913435
--   2025 | 2025-07 | 1275594 | 10189029
--   2025 | 2025-08 | 1482507 | 11671536
--   2025 | 2025-09 | 1570652 | 13242188
--   2025 | 2025-10 | 1864852 | 15107040
--   2025 | 2025-11 | 2034062 | 17141102
--   2025 | 2025-12 | 2339360 | 19480462

-- ---------------------------------------------------------------------
-- 2.18.2. Парето: скільки ресторанів дають 80% обороту
-- cum_share_before — накопичена частка ДО цього ресторану. Ресторан
-- входить у «80%», якщо до нього накопичилося менше 80%.
-- ---------------------------------------------------------------------
WITH rest_gmv AS (
    SELECT restaurant_id, SUM(total_uah) AS gmv
    FROM orders_clean
    WHERE status = 'delivered'
    GROUP BY restaurant_id
),
cumulative AS (
    SELECT restaurant_id, gmv,
           SUM(gmv) OVER (ORDER BY gmv DESC, restaurant_id
                          ROWS BETWEEN UNBOUNDED PRECEDING AND CURRENT ROW) * 1.0
             / SUM(gmv) OVER ()                                             AS cum_share,
           ROW_NUMBER() OVER (ORDER BY gmv DESC, restaurant_id)             AS rank_by_gmv
    FROM rest_gmv
)
SELECT COUNT(*)                                                       AS restaurants_total,
       SUM(cum_share - gmv * 1.0 / (SELECT SUM(gmv) FROM rest_gmv) < 0.8) AS restaurants_for_80pct,
       ROUND(100.0 * SUM(cum_share - gmv * 1.0 / (SELECT SUM(gmv) FROM rest_gmv) < 0.8)
             / COUNT(*), 1)                                           AS restaurants_for_80pct_share,
       ROUND(100.0 * MAX(CASE WHEN rank_by_gmv <= 20 THEN cum_share END), 1) AS top20_gmv_share_pct
FROM cumulative;
-- Результат:
--   restaurants_total | restaurants_for_80pct | restaurants_for_80pct_share | top20_gmv_share_pct
--   186               | 103                   | 55.4                        | 28.3
-- Висновок: правило Парето тут не працює: 80% обороту дають 103 ресторани
-- з 186 (55%), а топ-20 — лише 28%. Оборот розподілений рівномірно, тому
-- втрата одного партнера не критична для сервісу.


-- ---------------------------------------------------------------------
-- 2.19. LEAD: скільки днів минає до наступного замовлення
-- ---------------------------------------------------------------------
WITH next_orders AS (
    SELECT o.customer_id, o.order_datetime,
           LEAD(o.order_datetime) OVER (PARTITION BY o.customer_id ORDER BY o.order_datetime) AS next_order_datetime
    FROM orders_clean o
    WHERE o.status = 'delivered'
)
SELECT c.acquisition_channel,
       COUNT(*)                                                             AS intervals,
       ROUND(AVG(julianday(n.next_order_datetime) - julianday(n.order_datetime)), 1) AS avg_days_to_next
FROM next_orders n
JOIN customers_clean c ON c.customer_id = n.customer_id
WHERE n.next_order_datetime IS NOT NULL
GROUP BY c.acquisition_channel
ORDER BY avg_days_to_next;
-- Результат:
--   acquisition_channel | intervals | avg_days_to_next
--   referral            | 10265     | 16.9
--   organic             | 17308     | 20.1
--   google_ads          | 10084     | 20.6
--   instagram           | 6752      | 23.8
--   tiktok              | 2028      | 27.8

WITH next_orders AS (
    SELECT o.customer_id, o.order_datetime,
           LEAD(o.order_datetime) OVER (PARTITION BY o.customer_id ORDER BY o.order_datetime) AS next_order_datetime
    FROM orders_clean o
    WHERE o.status = 'delivered'
)
SELECT c.loyalty_member,
       COUNT(DISTINCT n.customer_id)                                        AS customers,
       COUNT(*)                                                             AS intervals,
       ROUND(AVG(julianday(n.next_order_datetime) - julianday(n.order_datetime)), 1) AS avg_days_to_next
FROM next_orders n
JOIN customers_clean c ON c.customer_id = n.customer_id
WHERE n.next_order_datetime IS NOT NULL
GROUP BY c.loyalty_member
ORDER BY c.loyalty_member DESC;
-- Результат:
--   loyalty_member | customers | intervals | avg_days_to_next
--   1              | 1088      | 13238     | 17.6
--   0              | 3425      | 33199     | 21.5
-- Висновок: клієнти з referral повертаються найшвидше (кожні 16,9 дня),
-- з TikTok — найповільніше (27,8 дня). Учасники програми лояльності
-- замовляють кожні 17,6 дня, решта — кожні 21,5. Це кореляція: лояльні
-- клієнти могли й до вступу замовляти частіше.
