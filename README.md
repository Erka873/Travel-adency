# ✈️ Travel Agency Management System

> **CASE 14 — Туристік агенттік** · Халықаралық туризм және турпакеттер сату компаниясы  
> Database project for an international travel agency: tour packages, bookings, guides, visas & insurance, payments, reviews and analytics.

![PostgreSQL](https://img.shields.io/badge/PostgreSQL-14%2B-336791?logo=postgresql&logoColor=white)
![PL/pgSQL](https://img.shields.io/badge/PL%2FpgSQL-business%20logic-orange)
![License](https://img.shields.io/badge/license-MIT-green)

## 📌 О проекте

Полноценная реляционная БД на **PostgreSQL** с бизнес-логикой на **PL/pgSQL**. Реализует все требования кейса:

| Требование кейса | Реализация |
|---|---|
| **15 обязательных сущностей** (clients, countries, destinations, tour_packages, hotels, flights, guides, tours, bookings, booking_participants, payments, insurance, transport, reviews, discounts) | [`db/01_schema.sql`](db/01_schema.sql) — все 15 таблиц с PK/FK, `CHECK`, `UNIQUE`, индексами |
| **Турпакет құрастыру** — составление турпакета | `create_tour_package()`, `create_tour()` |
| **Қонақүй мен ұшуды брондау** — бронирование отеля и перелёта | `book_tour()`, `record_payment()`, `cancel_booking()` |
| **Гид тағайындау** — назначение гида | `assign_guide()` + `EXCLUDE`-ограничение (гид не может вести два пересекающихся тура) |
| **Визалық сақтандыруды бекіту** — подтверждение визы и страховки | `set_visa_status()`, `buy_insurance()`, view `v_travel_readiness` |
| **Ең сұранысқа ие елдер мен бағыттар** | `v_top_countries`, `v_top_destinations` |
| **Рентабельді турлар** | `v_tour_profitability`, `v_package_profitability` |
| **Клиенттердің маусымдық белсенділігі** | `v_client_season_activity`, `v_client_favorite_season`, `v_client_activity`, `v_season_demand`, `v_monthly_bookings` |

## 🗺️ ER-диаграмма

```mermaid
erDiagram
    countries ||--o{ destinations : has
    destinations ||--o{ hotels : has
    destinations ||--o{ transport : has
    destinations ||--o{ tour_packages : "is target of"
    hotels ||--o{ tour_packages : "hosts"
    transport ||--o{ tour_packages : "used in"
    tour_packages ||--o{ tours : "scheduled as"
    guides ||--o{ tours : leads
    flights ||--o{ tours : "outbound / return"
    clients ||--o{ bookings : makes
    tours ||--o{ bookings : "booked in"
    discounts ||--o{ bookings : "applied to"
    bookings ||--|{ booking_participants : includes
    bookings ||--o{ payments : "paid by"
    booking_participants ||--o{ insurance : "covered by"
    clients ||--o{ reviews : writes
    tours ||--o{ reviews : "reviewed in"

    countries { int country_id PK
        string name
        char iso_code
        bool visa_required }
    destinations { int destination_id PK
        int country_id FK
        string name }
    hotels { int hotel_id PK
        int destination_id FK
        int stars
        numeric price_per_night }
    transport { int transport_id PK
        int destination_id FK
        enum type
        numeric price_per_person }
    tour_packages { int package_id PK
        int destination_id FK
        int hotel_id FK
        int transport_id FK
        int duration_days
        numeric base_price
        numeric cost_per_person }
    flights { int flight_id PK
        string flight_number
        timestamp departure_at
        numeric price
        int seats_available }
    guides { int guide_id PK
        string full_name
        text_array languages
        numeric daily_rate }
    tours { int tour_id PK
        int package_id FK
        int guide_id FK
        date start_date
        date end_date
        enum status
        int seats_available }
    clients { int client_id PK
        string email
        string passport_number }
    discounts { int discount_id PK
        string code
        numeric percent }
    bookings { int booking_id PK
        int client_id FK
        int tour_id FK
        int discount_id FK
        enum status
        numeric total_amount }
    booking_participants { int participant_id PK
        int booking_id FK
        string passport_number
        enum visa_status }
    payments { int payment_id PK
        int booking_id FK
        numeric amount
        enum method
        enum status }
    insurance { int insurance_id PK
        int participant_id FK
        string policy_number
        numeric coverage_amount
        enum status }
    reviews { int review_id PK
        int client_id FK
        int tour_id FK
        int rating }
```

## 🚀 Быстрый старт

### Вариант A — Docker (проще всего)

```bash
git clone https://github.com/<your-username>/travel-agency-db.git
cd travel-agency-db
docker compose up -d                       # создаёт БД и выполняет db/01..04 автоматически

# отчёты
docker compose exec db psql -U postgres -d travel_agency -f /queries/analytics.sql
# демо бизнес-функций (всё откатывается ROLLBACK-ом)
docker compose exec db psql -U postgres -d travel_agency -f /queries/demo_business_functions.sql
```

### Вариант B — локальный PostgreSQL

```bash
createdb travel_agency
psql -d travel_agency -f db/01_schema.sql
psql -d travel_agency -f db/02_functions.sql
psql -d travel_agency -f db/03_views.sql
psql -d travel_agency -f db/04_seed.sql
psql -d travel_agency -f queries/analytics.sql
```

## 📁 Структура

```
travel-agency-db/
├── db/
│   ├── 01_schema.sql      # типы, 15 таблиц, ограничения, индексы
│   ├── 02_functions.sql   # бизнес-функции и триггер
│   ├── 03_views.sql       # аналитические представления
│   └── 04_seed.sql        # тестовые данные (через те же бизнес-функции)
├── queries/
│   ├── analytics.sql              # готовые аналитические отчёты
│   └── demo_business_functions.sql# сквозной сценарий (с ROLLBACK)
├── docker-compose.yml
├── LICENSE
└── README.md
```

## ⚙️ Бизнес-функции

| Функция | Что делает |
|---|---|
| `create_tour_package(name, destination, hotel, transport, days, price, max_pax, ...)` | Собирает турпакет; проверяет, что отель и транспорт относятся к направлению; считает себестоимость |
| `create_tour(package, start_date, guide?, out_flight?, ret_flight?)` | Создаёт конкретный выезд с датами и количеством мест |
| `assign_guide(tour, guide)` | Назначает гида; пересечение по датам блокируется на уровне БД |
| `book_tour(client, tour, participants jsonb, discount_code?)` | Бронирует тур: проверяет места тура и рейсов, применяет скидку, считает сумму, создаёт участников (статус визы `pending`, если страна требует визу) |
| `record_payment(booking, amount?, method)` | Принимает оплату (в т.ч. частями); при полной оплате бронь → `confirmed` |
| `buy_insurance(participant, provider, coverage)` | Оформляет страховку на весь период тура, добавляет её цену к брони |
| `set_visa_status(participant, status)` | Обновляет статус визы |
| `cancel_booking(booking)` | Возвращает места, отменяет страховки; возврат 100%, если до тура ≥ 14 дней |
| `complete_finished_tours()` | Закрывает прошедшие туры и брони (запускать по cron) |

**Триггер** `reviews_check_completed`: отзыв может оставить только клиент с завершённой бронью на этот тур.

**Формула цены:** `(base_price + перелёты + транспорт) × участники × (1 − скидка%)` + страховка.

## 📊 Аналитика

```sql
SELECT * FROM v_top_countries;          -- рейтинг стран по числу броней и выручке
SELECT * FROM v_top_destinations;       -- рейтинг направлений
SELECT * FROM v_tour_profitability ORDER BY profit DESC;   -- прибыль и маржа по турам
SELECT * FROM v_client_activity;        -- поездки, траты, любимый сезон, сегмент (new/loyal/VIP)
SELECT * FROM v_season_demand;          -- спрос по сезонам
```

Прибыль тура = полученные платежи − (себестоимость пакета + перелёты + транспорт) × участники − гонорар гида − страховые премии.

## 🧪 Тестовые данные

6 стран · 8 направлений · 8 отелей · 5 гидов · 10 клиентов · 8 турпакетов · 13 туров (2025–2027) · 26 рейсов · 25 броней (одна отменена), платежи, страховки, визы и отзывы.

## 📝 Лицензия

MIT — см. [LICENSE](LICENSE). Не забудьте заменить `<YOUR NAME>` в файле LICENSE.
