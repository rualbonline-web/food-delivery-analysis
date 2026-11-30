# Словник даних — «ЇжаПоруч»

Датасет: 9 таблиць, період замовлень 01.01.2024–31.12.2025, усі суми в гривнях. Дані «сирі»: дублікати, пропуски, помилки написання й неможливі значення описані в колонці «Примітки» і в [data_quality.md](data_quality.md).

Колонка «Пропуски» — кількість NULL у сирому файлі.

## Огляд таблиць

| Таблиця | Рядків | Колонок | Що містить | Ключі |
|---|---:|---:|---|---|
| `orders` | 55 078 | 21 | Замовлення: один рядок — одне замовлення. 01.01.2024–31.12.2025. | PK `order_id`; FK `customer_id` → customers, `restaurant_id` → restaurants, `courier_id` → couriers. Міста немає: беремо його через restaurants.city. |
| `customers` | 7 025 | 8 | Клієнти сервісу; реєстрація з 02.06.2023 по 19.12.2025. | PK `customer_id`; `city` — текстове поле, яке після виправлення відповідає cities.city. |
| `restaurants` | 186 | 8 | Ресторани-партнери (186). | PK `restaurant_id`; FK `city` → cities. |
| `couriers` | 375 | 6 | Кур'єри (375). | PK `courier_id`; FK `city` → cities. |
| `cities` | 5 | 6 | Міста, де працює сервіс (5). | PK `city`. |
| `weather_daily` | 3 798 | 5 | Погода по днях у кожному місті, 01.01.2024–31.01.2026. | PK (`city`, `date`) — складений ключ; з orders з'єднується за двома полями: restaurants.city + DATE(order_datetime). |
| `marketing_spend` | 480 | 4 | Витрати на маркетинг: місяць × місто × канал (24 × 5 × 4). | Ключ (`month`, `city`, `channel`); з customers з'єднується за каналом (і містом). |
| `ab_test_sessions` | 32 000 | 9 | Сесії A/B-тесту нового checkout, 15.10–30.11.2025. | PK `session_id`; FK `customer_id` → customers. |
| `new_orders` | 300 | 9 | 300 нових замовлень січня 2026 без фактичного часу доставки — для прогнозу в блоці 5. | PK `order_id`; FK як в orders. |

## Зв'язки

- customers 1 — N orders (`customer_id`)
- restaurants 1 — N orders (`restaurant_id`)
- couriers 1 — N orders (`courier_id`; у скасованих може бути NULL)
- cities 1 — N restaurants / couriers / marketing_spend / weather_daily (`city`)
- weather_daily 1 — N orders за **двома полями**: (`restaurants.city`, `DATE(order_datetime)`) = (`city`, `date`)
- customers 1 — N ab_test_sessions (`customer_id`)
- marketing_spend ↔ customers — агрегатний зв'язок за `channel` (і `city`), а не за ключем рядка

## orders

Замовлення: один рядок — одне замовлення. 01.01.2024–31.12.2025. PK `order_id`; FK `customer_id` → customers, `restaurant_id` → restaurants, `courier_id` → couriers. Міста немає: беремо його через restaurants.city.

| Колонка | Тип | Опис | Приклад | Пропуски | Примітки |
|---|---|---|---|---:|---|
| `order_id` | TEXT | Ідентифікатор замовлення | `O000001` | — | PK; 140 повних дублікатів рядків |
| `customer_id` | TEXT | Клієнт, який зробив замовлення | `U00961` | — | FK → customers |
| `restaurant_id` | TEXT | Ресторан | `R0018` | — | FK → restaurants; звідси місто замовлення |
| `courier_id` | TEXT | Кур'єр | `C0029` | 344 | FK → couriers; NULL лише у скасованих з причиною courier_not_found — це норма |
| `order_datetime` | TIMESTAMP | Дата і час оформлення | `2024-01-01 00:59:40` | — | для зв'язку з погодою потрібна окрема колонка `order_date` |
| `platform` | TEXT | ios / android / web | `web` | — |  |
| `payment_method` | TEXT | Спосіб оплати: card, google_pay, apple_pay, cash | `card` | — | 16 варіантів написання (регістр, пробіли) → LOWER(TRIM) |
| `items_count` | INTEGER | Кількість позицій у замовленні | `5` | — | 1–9 |
| `subtotal_uah` | REAL | Вартість їжі, грн | `989.0` | — | база для комісії ресторану |
| `discount_uah` | REAL | Знижка за промокодом, грн | `0.0` | — | 6 від'ємних значень — помилка знаку → ABS |
| `delivery_fee_uah` | REAL | Плата за доставку, грн | `0.0` | — | 0, якщо subtotal ≥ 700 грн, клієнт у програмі лояльності або FREEDEL; інакше 40–100 грн з кроком 5, зростає з відстанню |
| `total_uah` | REAL | Скільки заплатив клієнт = subtotal − discount + delivery_fee | `989.0` | — | після ABS(discount) формула сходиться в усіх рядках |
| `tip_uah` | INTEGER | Чайові кур'єру, грн | `0` | — | не входять у total; медіана 0 |
| `promo_code` | TEXT | WELCOME20 (−20% на перше замовлення), FRIDAY15 (п'ятниця −15%), FREEDEL (безкоштовна доставка), SUMMER10 (літо 2025 −10%) | `FREEDEL` | 44091 | NULL = без промокоду (норма). У FREEDEL discount = 0, знижка «схована» в delivery_fee = 0 |
| `distance_km` | REAL | Відстань від ресторану до клієнта, км | `2.61` | — | 12 рядків = 0 км, 8 рядків 124–392 км — неможливі |
| `status` | TEXT | delivered / cancelled | `delivered` | — | 2 249 скасованих (4,1%) |
| `cancel_reason` | TEXT | Причина скасування: customer_changed_mind, long_wait, courier_not_found, restaurant_closed | `restaurant_closed` | 52829 | NULL у доставлених — норма |
| `prep_time_min` | REAL | Фактичний час приготування, хв | `24.1` | 2249 | NULL у скасованих; ⚠ відомий лише після замовлення → не можна брати в модель |
| `promised_time_min` | REAL | Час, який застосунок пообіцяв клієнту, хв | `40.0` | — | 30–80 з кроком 5; залежить лише від відстані |
| `delivery_time_min` | REAL | Фактичний час від замовлення до доставки, хв | `39.0` | 2249 | NULL у скасованих; 4 від'ємні і 15 понад 300 хв (до 890) — неможливі |
| `customer_rating` | REAL | Оцінка клієнта 1–5 | `4.0` | 31447 | ≈ 55% доставлених без оцінки — норма; середню рахуємо лише по наявних |

## customers

Клієнти сервісу; реєстрація з 02.06.2023 по 19.12.2025. PK `customer_id`; `city` — текстове поле, яке після виправлення відповідає cities.city.

| Колонка | Тип | Опис | Приклад | Пропуски | Примітки |
|---|---|---|---|---:|---|
| `customer_id` | TEXT | Ідентифікатор клієнта | `U00001` | — | PK; 25 повних дублікатів |
| `signup_date` | DATE | Дата реєстрації | `2023-06-02` | — | для CAC: нові клієнти 2024–2025 |
| `city` | TEXT | Місто клієнта | `Odesa` | — | 18 варіантів написання (Kiev, Odessa, Kharkov, Dnepr, Lvov, пробіли, регістр) → 5 міст |
| `age` | REAL | Вік | `23.0` | 382 | пропуски; 6 неможливих (0, 2, 7, 99, 120, 150) → NULL |
| `gender` | TEXT | F / M | `F` | 563 | пропуски → unknown |
| `acquisition_channel` | TEXT | Канал залучення: organic, google_ads, instagram, tiktok, referral | `organic` | — | organic не має витрат |
| `device_os` | TEXT | Основний пристрій: iOS / Android / Web | `Android` | — |  |
| `loyalty_member` | INTEGER | 1 — у програмі лояльності (безкоштовна доставка) | `0` | — |  |

## restaurants

Ресторани-партнери (186). PK `restaurant_id`; FK `city` → cities.

| Колонка | Тип | Опис | Приклад | Пропуски | Примітки |
|---|---|---|---|---:|---|
| `restaurant_id` | TEXT | Ідентифікатор ресторану | `R0001` | — | PK |
| `restaurant_name` | TEXT | Назва | `Fresh Sweets` | — |  |
| `city` | TEXT | Місто ресторану = місто замовлення | `Kyiv` | — | FK → cities |
| `cuisine` | TEXT | Кухня: Pizza, Sushi, Asian, Ukrainian, Burgers, Desserts, Georgian, Healthy, Coffee | `Desserts` | — | 9 кухонь |
| `price_level` | INTEGER | Ціновий рівень 1–3 | `1` | — |  |
| `avg_prep_time_min` | REAL | Заявлений середній час приготування, хв | `4.8` | — | відомий заздалегідь → можна в модель (на відміну від prep_time_min) |
| `commission_rate` | REAL | Частка від subtotal_uah, яку ресторан платить сервісу | `0.18` | — | 0,15–0,25 |
| `partner_since` | DATE | Початок співпраці | `2023-12-22` | — | замовлень до цієї дати немає |

## couriers

Кур'єри (375). PK `courier_id`; FK `city` → cities.

| Колонка | Тип | Опис | Приклад | Пропуски | Примітки |
|---|---|---|---|---:|---|
| `courier_id` | TEXT | Ідентифікатор кур'єра | `C0001` | — | PK |
| `city` | TEXT | Місто роботи | `Kyiv` | — | завжди збігається з містом ресторану замовлення |
| `vehicle_type` | TEXT | bike / scooter / car | `bike` | 4 | 4 кур'єри без типу (578 замовлень) → unknown |
| `employment_type` | TEXT | full-time / part-time | `full-time` | — |  |
| `hire_date` | DATE | Дата найму | `2023-10-29` | — | досвід = дата замовлення − hire_date |
| `courier_age` | INTEGER | Вік кур'єра | `37` | — | 18–55 |

## cities

Міста, де працює сервіс (5). PK `city`.

| Колонка | Тип | Опис | Приклад | Пропуски | Примітки |
|---|---|---|---|---:|---|
| `city` | TEXT | Назва міста | `Kyiv` | — | PK |
| `region` | TEXT | Область | `Kyiv` | — |  |
| `latitude` | REAL | Широта | `50.4501` | — | роль Latitude у Tableau |
| `longitude` | REAL | Довгота | `30.5234` | — | роль Longitude у Tableau |
| `population_k` | INTEGER | Населення, тис. | `2950` | — | для «замовлень на 1 000 жителів» |
| `launch_date` | DATE | Дата запуску сервісу в місті | `2022-03-01` | — | від 03.2022 (Kyiv) до 09.2023 (Dnipro) |

## weather_daily

Погода по днях у кожному місті, 01.01.2024–31.01.2026. PK (`city`, `date`) — складений ключ; з orders з'єднується за двома полями: restaurants.city + DATE(order_datetime).

| Колонка | Тип | Опис | Приклад | Пропуски | Примітки |
|---|---|---|---|---:|---|
| `date` | DATE | Дата | `2024-01-01` | — |  |
| `city` | TEXT | Місто | `Kyiv` | — | FK → cities |
| `condition` | TEXT | clear / cloudy / rain / snow | `clear` | — |  |
| `temp_c` | REAL | Середня температура, °C | `-12.4` | — |  |
| `precipitation_mm` | REAL | Опади, мм | `0.0` | — |  |

## marketing_spend

Витрати на маркетинг: місяць × місто × канал (24 × 5 × 4). Ключ (`month`, `city`, `channel`); з customers з'єднується за каналом (і містом).

| Колонка | Тип | Опис | Приклад | Пропуски | Примітки |
|---|---|---|---|---:|---|
| `month` | DATE | Перший день місяця | `2024-01-01` | — |  |
| `city` | TEXT | Місто | `Kyiv` | — | FK → cities |
| `channel` | TEXT | google_ads, instagram, tiktok, referral | `google_ads` | — | organic тут немає — у нього немає витрат |
| `spend_uah` | REAL | Витрати, грн (для referral — бонуси за запрошення) | `4910.0` | — | 1 рядок = 0 (Kharkiv, referral, 02.2024) — правдоподібно, залишаємо |

## ab_test_sessions

Сесії A/B-тесту нового checkout, 15.10–30.11.2025. PK `session_id`; FK `customer_id` → customers.

| Колонка | Тип | Опис | Приклад | Пропуски | Примітки |
|---|---|---|---|---:|---|
| `session_id` | TEXT | Ідентифікатор сесії | `S000001` | — | PK |
| `customer_id` | TEXT | Клієнт | `U05179` | — | FK → customers |
| `session_datetime` | TIMESTAMP | Дата і час сесії | `2025-10-15 00:00:39` | — |  |
| `test_group` | TEXT | control (старий checkout) / treatment (новий «в один клік») | `treatment` | — |  |
| `device_os` | TEXT | iOS / Android / Web | `Android` | — | для сегментного аналізу |
| `city` | TEXT | Місто | `Kyiv` | — |  |
| `checkout_time_sec` | REAL | Секунд на екрані оформлення | `39.0` | — | сильно скошений розподіл → медіана, Манна–Уїтні |
| `converted` | INTEGER | 1 — сесія закінчилася замовленням | `0` | — |  |
| `order_value_uah` | REAL | Сума замовлення, грн | `316.0` | 28218 | лише для converted = 1, інакше NULL — норма |

## new_orders

300 нових замовлень січня 2026 без фактичного часу доставки — для прогнозу в блоці 5. PK `order_id`; FK як в orders.

| Колонка | Тип | Опис | Приклад | Пропуски | Примітки |
|---|---|---|---|---:|---|
| `order_id` | TEXT | Ідентифікатор нового замовлення | `N00178` | — | PK |
| `customer_id` | TEXT | Клієнт | `U02659` | — | FK → customers |
| `restaurant_id` | TEXT | Ресторан | `R0048` | — | FK → restaurants |
| `courier_id` | TEXT | Кур'єр | `C0080` | — | FK → couriers |
| `order_datetime` | TIMESTAMP | Дата і час | `2026-01-05 10:16:00` | — | 05.01–18.01.2026 |
| `platform` | TEXT | ios / android / web | `android` | — |  |
| `items_count` | INTEGER | Кількість позицій | `4` | — |  |
| `distance_km` | REAL | Відстань, км | `2.38` | — |  |
| `promised_time_min` | REAL | Обіцяний час, хв | `40.0` | — | порівнюємо з прогнозом моделі |
