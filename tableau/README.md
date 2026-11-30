# Блок 3. Tableau

Дашборд на Tableau Public: **посилання** ← вставити після публікації

Три дашборди («Огляд бізнесу», «Доставка», «Клієнти і маркетинг») і Story на 7 екранів. Джерело — CSV з `tableau/data/`, згенеровані запитом `sql/05_tableau_views.sql`.

Інструкція нижче покрокова. Біля кожного графіка є контрольні цифри: якщо ваш графік показує те саме, він побудований правильно.

---

## 0. Дані (`tableau/data/`)

| Файл | Рядків | Що це |
|---|---:|---|
| `orders_clean.csv` | 54 899 | Очищені замовлення + `order_date`, `city`, `commission_rate` |
| `customers_clean.csv` | 7 000 | Клієнти без дублікатів, 5 міст |
| `restaurants.csv` | 186 | Ресторани |
| `couriers_clean.csv` | 375 | Кур'єри, `vehicle_type = unknown` замість порожнього |
| `cities.csv` | 5 | Міста з координатами |
| `weather_daily.csv` | 3 798 | Погода |
| `marketing_spend.csv` | 480 | Витрати на маркетинг |
| `channel_cac.csv` | 25 | Місто × канал: нові клієнти 2024–2025, їхній дохід і витрати (= запит 2.12) |

**Чому `city`, `order_date` і `commission_rate` лежать прямо в замовленнях:**
- `city` + `order_date` — ключ зв'язку з погодою (два поля).
- Розрахункове поле рівня рядка в Tableau не може брати поля з двох різних таблиць relationship. Platform Revenue множить `subtotal_uah` на `commission_rate`, тож обидва поля мають бути в одній таблиці.

## 1. Підключення і зв'язки (3.1)

1. Tableau Public → **Connect → Text file** → `orders_clean.csv`. Перетягніть на полотно.
2. Перетягніть поруч інші файли й налаштуйте **relationships** (лінія між таблицями → умова):

```
orders_clean ── customer_id = customer_id ──────────── customers_clean
             ── restaurant_id = restaurant_id ──────── restaurants
             ── courier_id = courier_id ────────────── couriers_clean
             ── city = city  AND  order_date = date ── weather_daily   (Add more fields → друга пара)
             ── city = city ────────────────────────── cities ── city = city ── marketing_spend
```

3. `channel_cac.csv` додайте **окремим джерелом** (Data → New Data Source). На нього спирається лише графік CAC, і так він не змішується із замовленнями.

## 2. Типи полів (3.2)

- `order_datetime` → **Date & Time**; `order_date`, `date`, `signup_date`, `hire_date`, `partner_since`, `launch_date`, `month` → **Date**.
- Усі `*_id` → правою кнопкою → **Convert to Dimension** (якщо Tableau зробив їх мірами). `price_level`, `loyalty_member` → теж Dimension.
- `cities.latitude` → **Geographic Role → Latitude**, `cities.longitude` → **Longitude**.
- **Перевірка:** Number of Records для orders_clean = 54 899.

## 3. Параметри (3.5) — створити першими

| Параметр | Тип | Діапазон | Поточне значення |
|---|---|---|---|
| `Top N` | Integer | 5–20, крок 1 | 10 |
| `Допустиме запізнення` | Integer | 0–15, крок 1 | 0 |

Для обох: правою кнопкою → **Show Parameter**.

## 4. Розрахункові поля (3.3)

Analysis → Create Calculated Field. Формули можна копіювати як є.

### Основні (у джерелі orders_clean)

| Поле | Формула |
|---|---|
| `GMV` | `IF [status] = "delivered" THEN [total_uah] END` |
| `Platform Revenue` | `IF [status] = "delivered" THEN [subtotal_uah] * [commission_rate] + [delivery_fee_uah] - [discount_uah] END` |
| `Delivered Orders` | `COUNTD(IF [status] = "delivered" THEN [order_id] END)` |
| `AOV` | `SUM([GMV]) / [Delivered Orders]` |
| `Cancel Rate` | `SUM(IF [status] = "cancelled" THEN 1 ELSE 0 END) / COUNT([order_id])` |
| `Is Late` | `IF [status] = "delivered" THEN (IF [delivery_time_min] > [promised_time_min] + [Допустиме запізнення] THEN 1 ELSE 0 END) END` |
| `Late Share` | `AVG([Is Late])` |
| `Late Minutes` | `IF [status] = "delivered" THEN [delivery_time_min] - [promised_time_min] END` |
| `Lateness Group` | `IF [Late Minutes] <= 0 THEN "1. вчасно" ELSEIF [Late Minutes] <= 10 THEN "2. до 10 хв" ELSEIF [Late Minutes] <= 20 THEN "3. 10–20 хв" ELSEIF [Late Minutes] > 20 THEN "4. понад 20 хв" END` |
| `Distance Group` | `IF [distance_km] < 2 THEN "0–2 км" ELSEIF [distance_km] < 4 THEN "2–4 км" ELSEIF [distance_km] < 6 THEN "4–6 км" ELSE "6+ км" END` |
| `Order Hour` | `DATEPART('hour', [order_datetime])` |
| `Promo` | `IFNULL([promo_code], "без промокоду")` |
| `Discounts` | `IF [status] = "delivered" THEN [discount_uah] END` |
| `Restaurant` *(у таблиці restaurants)* | `[restaurant_name] + " (" + [city] + ")"` |

> ⚠ **Is Late відрізняється від підказки в завданні.** Без перевірки `status` скасовані замовлення (у них немає часу доставки) потрапляють у гілку ELSE = 0 і рахуються «вчасними». Тоді Late Share = 27,7% замість правильних 28,9%. Хороший момент для захисту.
>
> ⚠ **Restaurant = назва + місто.** 32 назви повторюються в різних містах (Lucky Pizzeria — у трьох). Якщо групувати лише за назвою, Tableau злив би різні ресторани в один.

### KPI «2025 і зміна до 2024» (для плиток 3.6)

| Поле | Формула |
|---|---|
| `Orders 2025` / `Orders 2024` | `COUNTD(IF YEAR([order_datetime]) = 2025 AND [status] = "delivered" THEN [order_id] END)` (для 2024 — замінити рік) |
| `GMV 2025` / `GMV 2024` | `SUM(IF YEAR([order_datetime]) = 2025 THEN [GMV] END)` |
| `AOV 2025` / `AOV 2024` | `[GMV 2025] / [Orders 2025]` |
| `Revenue 2025` / `Revenue 2024` | `SUM(IF YEAR([order_datetime]) = 2025 THEN [Platform Revenue] END)` |
| `Cancel Rate 2025` / `2024` | `SUM(IF YEAR([order_datetime]) = 2025 AND [status] = "cancelled" THEN 1 ELSE 0 END) / SUM(IF YEAR([order_datetime]) = 2025 THEN 1 ELSE 0 END)` |
| `Orders YoY` (так само GMV, AOV, Revenue) | `[Orders 2025] / [Orders 2024] - 1` |
| `Cancel Rate Δ` | `[Cancel Rate 2025] - [Cancel Rate 2024]` |
| `Orders YoY Sign` (так само для інших) | `IF [Orders YoY] >= 0 THEN "краще" ELSE "гірше" END` |
| `Cancel Δ Sign` | `IF [Cancel Rate Δ] <= 0 THEN "краще" ELSE "гірше" END` (для скасувань зниження — це добре) |

Формат для зміни: Format → Numbers → Custom: `▲ +0.0%;▼ -0.0%`.

### LOD-вирази (3.4)

| Поле | Формула | Навіщо |
|---|---|---|
| `First Order Date` | `{ FIXED [customer_id] : MIN([order_datetime]) }` | дата першого замовлення клієнта |
| `New vs Returning` | `IF [order_datetime] = [First Order Date] THEN "Нове (перше)" ELSE "Повторне" END` | |
| `Orders per Customer` | `{ FIXED [customer_id] : COUNTD(IF [status] = "delivered" THEN [order_id] END) }` | скільки доставлених замовлень у клієнта за весь час |
| `Orders per Customer Group` | `IF [Orders per Customer] = 0 THEN "0" ELSEIF [Orders per Customer] = 1 THEN "1" ELSEIF [Orders per Customer] = 2 THEN "2" ELSEIF [Orders per Customer] <= 5 THEN "3–5" ELSEIF [Orders per Customer] <= 10 THEN "6–10" ELSE "11+" END` | кошики гістограми |
| `City GMV Share` *(додатково)* | `SUM([GMV]) / MIN({ FIXED : SUM([GMV]) })` | частка міста в загальному GMV |

**Як пояснити LOD на захисті.** FIXED рахується на рівні вказаного виміру незалежно від того, що лежить на аркуші, і **ігнорує звичайні фільтри** (крім контекстних).
- **New vs Returning.** Саме це й потрібно: навіть якщо на дашборді вибрано лише 2025 рік, перше замовлення клієнта з 2024-го не «зникне», і клієнт буде правильно позначений як постійний.
- **City GMV Share.** Тут це пастка: з фільтром періоду знаменник залишається GMV за весь час. Тому `MIN()` навколо LOD обов'язковий (не можна ділити агрегат на неагрегат). Якщо частка має реагувати на фільтр періоду, використовуйте `SUM([GMV]) / TOTAL(SUM([GMV]))`.
- **Обмеження даних.** Історія замовлень починається з 01.2024, тому в січні 2024 «нових» штучно багато (51%): частина цих клієнтів замовляла й раніше.

### У джерелі channel_cac

| Поле | Формула |
|---|---|
| `CAC` | `SUM([spend_2024_25]) / SUM([new_customers])` |
| `Revenue per New Customer` | `SUM([revenue_new_customers]) / SUM([new_customers])` |
| `Revenue to CAC` | `[Revenue per New Customer] / [CAC]` |

---

## 5. Палітра й оформлення (3.10) — однакові для всіх дашбордів

| Роль | Колір |
|---|---|
| Основний (2025, стовпчики, лінії) | `#1F4E79` |
| Допоміжний (2024, CAC) | `#9DC3E6` |
| Запізнення, проблеми (теплова карта, карта) | вбудована послідовна палітра **Orange** |
| KPI: краще / гірше | `#2E7D32` / `#C62828` |
| Неактивне, «unknown» | `#BFBFBF` |

- Розмір кожного дашборду: **Fixed 1366 × 768** (Dashboard → Size).
- Осі підписані з одиницями: «GMV, грн», «Час доставки, хв», «Частка запізнень, %».
- Заголовок кожного аркуша — висновок. Варіанти нижче, цифри в них перевірено.
- Tooltips — людською мовою, наприклад: «У <Order Hour>:00 у <WEEKDAY> запізнюється <Late Share> замовлень (<CNT> доставок)».

---

## 6. Дашборд «Огляд бізнесу» (3.6, КП1–2)

| Аркуш | Як побудувати | Заголовок-висновок | Контроль |
|---|---|---|---|
| **KPI ×5** (Orders, GMV, AOV, Revenue, Cancel Rate) | Окремий аркуш на кожну плитку. Marks = Text. На Text: `[GMV 2025]` і `[GMV YoY]`; на Color: `[GMV YoY Sign]` (краще → зелений, гірше → червоний). У Edit Label задайте значенню фіксований темний колір, а рядку зміни залиште Automatic: так кольоровою буде лише зміна. Підпис: «▲ +60,8% до 2024» | — | Orders 32 483 (▲ +61,0%) · GMV 19 480 462 грн (▲ +60,8%) · AOV 600 грн (▼ −0,1%) · Revenue 4 124 851 грн (▲ +61,0%) · Cancel Rate 3,90% (Δ −0,48 п. п. → зелений) |
| **GMV по місяцях** | Columns: `MONTH(order_date)` (дискретний); Rows: `SUM(GMV)`; Color: `YEAR(order_date)` (2024 — `#9DC3E6`, 2025 — `#1F4E79`); Marks: Line | «У 2025 році GMV вищий щомісяця; пік — грудень, спад — червень–липень» | Груд. 2025 — 2 339 360; груд. 2024 — 1 641 108; лип. 2025 — 1 275 594 |
| **Карта міст** | Подвійний клік на `latitude`, `longitude` (cities); `city` на Detail; Size: `SUM(GMV)`; Color: `Late Share` (Orange); Label: `city` | «Київ дає 40% GMV і має найбільше запізнень (33%)» | Late Share: Kyiv 33,1%, Kharkiv 30,4%, Odesa 27,0%, Lviv 24,9%, Dnipro 20,9% |
| **Топ-N ресторанів** | Rows: `Restaurant`; Columns: `SUM(GMV)`; Filters: `Restaurant` → Top → By field → Top `[Top N]` by `SUM(GMV)`; сортування за спаданням; Label | «Топ-10 очолюють Big Patty (Київ) і Little Maki (Дніпро) — ≈ 0,69 млн грн кожен» | N = 10: Big Patty 688 886; Little Maki 685 884; Royal Roll 577 724; … 10-й — Happy Maki (Kharkiv) 414 114 |
| **Дохід за кухнями** | Rows: `cuisine` (restaurants); Columns: `SUM(Platform Revenue)`; сортування за спаданням | «Pizza і Sushi дають по 1,5 млн грн доходу, Coffee — лише 0,12 млн» | Pizza 1 503 062; Sushi 1 501 637; Asian 780 559; Coffee 121 979 |

**Інтерактивність (3.9):**
- Фільтри `city` (orders_clean) і `order_date` (Range of Dates): на кожному фільтрі **Apply to Worksheets → All Using This Data Source**.
- **Dashboard → Actions → Add Action → Filter:** джерело — Карта міст, дія Select, цілі — решта аркушів. Клік на місто фільтрує KPI, лінію, топ-N і кухні.

> Плитки порівнюють 2025 і 2024 роки всередині вибраного періоду. Якщо вибрати лише місяці 2025 року, зміна буде порожньою: з чим порівнювати, немає. Для захисту це нормальна поведінка.

## 7. Дашборд «Доставка» (3.7, КП3–4)

| Аркуш | Як побудувати | Заголовок-висновок | Контроль |
|---|---|---|---|
| **Теплова карта година × день** | Columns: `WEEKDAY(order_datetime)`; Rows: `Order Hour` (дискретний); Color: `Late Share` (Orange); Marks: Square; Filter: `Order Hour` ≥ 8 | «Запізнення залежать від години, а не від дня: о 12–13 і 18–20 — ≈ 39%, в інші години — ≈ 19%» | За днями тижня різниця мала: 27,9–29,6% |
| **Погода × транспорт** | Rows: `condition` (weather_daily); Columns: `vehicle_type`; Color і Text: `AVG(delivery_time_min)`; Filters: `status` = delivered, `condition` без Null, `vehicle_type` без unknown; Marks: Square (highlight table) | «У сніг велокур'єр їде 48,7 хв — на 10 хв довше за скутер» | snow: bike 48,7 / car 38,8 / scooter 38,3; clear: 39,3 / 35,6 / 34,1 |
| **Оцінка за запізненням** | Columns: `Lateness Group`; Rows: `AVG(customer_rating)`; Filter: Lateness Group без Null; Label | «Запізнення понад 20 хв знижує оцінку з 4,5 до 2,6» | 4,51 · 3,45 · 3,07 · 2,56 |
| **Boxplot відстань** | Columns: `Distance Group`; Rows: `AVG(delivery_time_min)`; Detail: `order_id`; Filter: `status` = delivered; Marks: Circle (прозорість 20%); Analytics → **Box Plot** | «Медіана доставки — 31 хв до 2 км і 52 хв на 6+ км» | Медіана 31 / 35 / 42 / 52 хв; Q1–Q3 для 6+ км: 44–62 |
| **Сценарій запізнення** | Marks: Text, на Text — `Late Share`, великий шрифт; поруч — Parameter Control «Допустиме запізнення» | «Якщо запізненням вважати > 5 хв, частка падає вдвічі: 28,9% → 14,5%» | X = 0 → 28,9%; 5 → 14,5%; 10 → 6,2%; 15 → 2,6% |

**Чому фільтр годин ≥ 8.** Уночі замовлень одиниці. Наприклад, «67% запізнень» о 3-й ночі в четвер — це 2 замовлення з 3. Такі клітинки кричать кольором, але нічого не означають.

**Інтерактивність:** фільтри `city` і `order_date` (All Using This Data Source); дія **Highlight** з аркуша «Погода × транспорт» за `vehicle_type`.

## 8. Дашборд «Клієнти і маркетинг» (3.8, КП5–6)

| Аркуш | Як побудувати | Заголовок-висновок | Контроль |
|---|---|---|---|
| **Канали: дохід vs CAC** (джерело channel_cac) | Rows: `channel`; Columns: `Measure Values`; Filter Measure Names: лише `Revenue per New Customer` і `CAC`; Color: `Measure Names` (дохід — `#1F4E79`, CAC — `#9DC3E6`); Label | «TikTok не окупається: новий клієнт приносить 365 грн, а коштує 414» | referral 1 551 / 100; google_ads 974 / 403; instagram 649 / 366; tiktok 365 / 414; organic 1 093 / 0 |
| **Нові і повторні замовлення** | Columns: `MONTH(order_date)` (неперервний); Rows: `CNTD(order_id)`; Color: `New vs Returning`; Marks: Bar; правою кнопкою на мірі → Quick Table Calculation → **Percent of Total** → Compute Using → `New vs Returning` | «Частка повторних замовлень зросла з 78% до 94% за два роки» | Лют. 2024 — 78,0%; груд. 2024 — 91,4%; груд. 2025 — 94,1% повторних |
| **Гістограма замовлень на клієнта** | Columns: `Orders per Customer Group` (порядок вручну: 0, 1, 2, 3–5, 6–10, 11+); Rows: `CNTD(customer_id)`; Label | «27% клієнтів замовили лише раз, а 24% — понад 10 разів» | 0 → 73; 1 → 1 705; 2 → 667; 3–5 → 1 292; 6–10 → 1 048; 11+ → 1 506 (усього 6 291) |
| **Промокоди** | Rows: `Promo`; Columns: `[Delivered Orders]`, `[AOV]`, `SUM([Discounts])` (три осі поруч); Label | «Знижки коштували сервісу 659 тис. грн, а чек з промокодом нижчий: 520 грн з WELCOME20 проти 610 без промокоду» | без промокоду 42 175 / 610 / 0; WELCOME20 3 472 / 520 / 355 840; FREEDEL 3 298 / 593 / 0; FRIDAY15 2 352 / 553 / 220 039; SUMMER10 1 358 / 578 / 83 518 |

**Інтерактивність:**
- Фільтри `city` і `order_date` (All Using This Data Source).
- Щоб фільтр міста працював і для графіка CAC: Data → **Edit Blend Relationships** → orders_clean ↔ channel_cac за `city`, і фільтр міста → Apply to Worksheets → **All Using Related Data Sources**. Фільтр періоду графік CAC не змінює, бо CAC порахований за 2024–2025 загалом; додайте про це підпис.
- Дія **Highlight** на гістограмі за `Orders per Customer Group`.

> Підказка про AOV із промокодом. AOV рахується з `total_uah`, тобто з того, що заплатив клієнт після знижки. Тому з промокодом він нижчий. Сума їжі (`subtotal_uah`) при цьому майже однакова: 586 грн без промокоду, 597–624 з промокодами. Додайте `AVG(subtotal_uah)` у tooltip.

## 9. Story (3.11)

Story → New Story, розмір як у дашбордів. Кожна точка — один дашборд або аркуш; caption — відповідь.

| # | Що показати | Caption |
|---|---|---|
| 1 | Огляд бізнесу (KPI + лінія) | КП1. 2025: +61% замовлень і GMV при незмінному чеку 600 грн; пік — у грудні |
| 2 | Огляд бізнесу (карта + кухні; клік на Київ) | КП2. Київ дає 41% доходу; Pizza і Sushi — по 1,5 млн грн |
| 3 | Доставка (теплова карта + погода × транспорт) | КП3. Запізнення — у години пік (39%) і у велокур'єрів у сніг (72%) |
| 4 | Доставка (оцінка + сценарій) | КП4. Запізнення понад 20 хв — оцінка 2,6 замість 4,5 |
| 5 | Клієнти і маркетинг (канали) | КП5. TikTok не окупається (0,9), referral — у 15 разів |
| 6 | Клієнти і маркетинг (промокоди) | КП6. Промокоди не збільшують чек, але коштують 659 тис. грн |
| 7 | Рекомендації (дашборд лише з Text-об'єктом) | Що робити бізнесу (текст — нижче) |

**Текст для екрана 7 (уточнимо після Python):**
1. **Чесна обіцянка в години пік.** Додавати 5–8 хв до обіцяного часу о 12–13 і 18–20. Сценарій показує, що з допуском 5 хв частка запізнень падає з 29% до 15%.
2. **Транспорт за погодою.** У сніг і дощ віддавати пріоритет скутерам і авто, а для велокур'єрів збільшувати обіцяний час.
3. **Наставник для новачків.** Кур'єри зі стажем до 60 днів запізнюються в 46% випадків, досвідчені — у 25%.
4. **Маркетинг.** Скоротити або переналаштувати TikTok (0,9) і перенести бюджет у referral (15,5) та Google Ads (2,4).
5. **Промокоди.** WELCOME20 і FRIDAY15 перевірити A/B-тестом: зараз вони знижують дохід з замовлення в 3 рази, а повторних замовлень після них не більше.

## 10. Публікація (3.12)

1. File → **Save to Tableau Public As…** → назва «ЇжаПоруч — аналітика доставки».
2. Відкрийте посилання в режимі інкогніто: дашборд має відкриватися без входу.
3. **Share → Copy Link** — у README (цей і головний); **Share → Embed Code** — збережіть для презентації.
4. Скриншоти кожного дашборду і Story в `tableau/screenshots/` (план Б, якщо не буде інтернету).
5. Файл `tableau/dashboard.twbx` для репозиторію: на сторінці роботи в профілі Tableau Public увімкніть «Allow others to download» і завантажте .twbx (кнопка Download). Якщо не вийде, у README вистачить посилання.

## 11. Питання, до яких варто підготуватися

- **Чому лінійний графік для GMV?** Час — неперервна вісь, а дві лінії (2024 і 2025) одразу показують і зростання, і однакову форму сезонності.
- **Чому теплова карта для година × день?** Це дві дискретні осі з 16 × 7 клітинок. Колір швидше показує, де «гаряче», ніж 112 стовпчиків.
- **Як працює LOD у New vs Returning?** Див. розділ 4. FIXED знаходить перше замовлення клієнта за всю історію, тому фільтр періоду не робить «старих» клієнтів «новими».
- **Чому Is Late з перевіркою статусу?** Інакше скасовані замовлення занижують частку запізнень з 28,9% до 27,7%.
- **Чому CAC з SQL, а не розрахований у Tableau?** Витрати лежать на рівні місто × канал × місяць, а клієнти — на рівні клієнта. У SQL я звела їх до спільної деталізації (місто × канал) і перевірила, що підсумки збігаються із запитом 2.12.
