# TripLedger — Complete Architecture & 7-Phase Development Plan

**App Name:** TripLedger  
**Android Package / Application ID:** `com.tripledger.travelmanager`  
**Platform:** Android (Production-ready, Google Play Store ready)  
**Framework:** Flutter & Dart (Material Design 3)  
**Architecture:** Offline-First Clean Architecture + Feature-Based Modular Structure

---

## 1. Visual Design System & Branding

- **Design Inspiration:** Modern FinTech (Revolut / Wise / Jupiter) + Premium Travel Planners + Material Design 3
- **Color Palette:**
  - **Primary:** Deep Indigo / Royal Blue (`#1E3A8A` / `#2B4EFF`)
  - **Secondary:** Vibrant Purple (`#7C3AED`)
  - **Accent:** Turquoise / Teal (`#0D9488` / `#14B8A6`)
  - **Success:** Emerald Green (`#10B981`)
  - **Warning:** Amber (`#F59E0B`)
  - **Expense / Danger:** Coral Red (`#F43F5E`)
  - **Light Surface / Background:** Soft Off-white (`#F6F8FC`), Card Pure White (`#FFFFFF`)
  - **Dark Surface / Background:** Deep Navy (`#0B1120`), Card Charcoal (`#111827`), Elevated (`#1E293B`)
- **UI Standards:**
  - Multi-stop gradient hero cards, rounded 16–24px radii, subtle elevation/border contrast
  - Consistent 4/8/12/16/24 spacing grid
  - Responsive layouts supporting compact phones, large phones, and tablets
  - Custom animated empty states, smooth page/tab transitions, interactive charts
  - Full Light Mode & Dark Mode parity

---

## 2. Technology Stack

| Layer | Choice | Purpose |
|---|---|---|
| UI Framework | Flutter (Material 3) | Cross-device responsive Android UI |
| State Management | `flutter_riverpod` | Reactive, testable, compile-safe DI & state |
| Local Database | `drift` + `sqlite3_flutter_libs` | Type-safe SQLite, reactive streams, ACID transactions, migrations |
| Navigation | `go_router` | Deep-linkable routes, StatefulShellRoute bottom nav, back-button safety |
| Charts | `fl_chart` | Interactive Pie, Donut, Bar, Line charts |
| Currency & L10n | `intl` + `flutter_localizations` | INR default, multi-currency formatting, EN / BN / HI |
| Exports & Docs | `pdf`, `printing`, `excel`, `csv`, `share_plus` | Financial PDF statements, Excel/CSV exports |
| Media & Files | `image_picker`, `file_picker`, `path_provider` | Camera, Gallery, PDF receipts, local backup |
| Security | `local_auth`, `flutter_secure_storage` | App Lock (PIN/Biometric), secure local preferences |
| Cloud/Auth/OCR (Future-Ready) | Clean Interfaces (`AuthGateway`, `CloudSyncEngine`, `OcrReceiptParser`) | Offline-first now; drop-in Firebase/ML Kit integration when `google-services.json` is added |

---

## 3. Clean Feature-Based Folder Structure

```text
lib/
├── main.dart
├── app.dart
├── core/
│   ├── constants/          # App strings, currency codes, default categories
│   ├── database/           # Drift database, tables, DAOs, migrations, seeders
│   ├── l10n/               # EN / BN / HI localization delegates & dictionaries
│   ├── router/             # GoRouter configuration & navigation shell
│   ├── services/           # Currency converter, CloudSyncEngine, AuthGateway, OCR stub, Entitlements
│   ├── theme/              # Light/Dark M3 ThemeData, colors, typography, gradients
│   ├── utils/              # Formatters, validators, math calculators
│   └── widgets/            # PremiumCard, GradientHeroCard, EmptyState, AnimatedCounter, AppScaffold
└── features/
    ├── dashboard/          # Home financial overview, metrics, recent transactions, dashboard charts
    ├── trips/              # Trip CRUD, multi-destination, cover image, status workflow, Trip Details tabs
    ├── expenses/           # Expense CRUD, payment methods, search/filter, duplicate prevention
    ├── categories/         # Default nested categories + custom category builder
    ├── transport/          # Private vehicles, Fuel calculator & refills, Toll & Annual Pass, Public/Mixed transport
    ├── budgets/            # Trip & category budgets, 80%/100% alerts, daily & per-person limits
    ├── group_split/        # Travellers, Equal/Individual/Custom/Percentage split, Settlement solver
    ├── itinerary/          # Day-wise timeline, activities, estimated vs actual cost, completion tracking
    ├── analytics/          # Interactive Pie, Bar, Line, Donut, Fuel, Accommodation, Trip comparison charts
    ├── reports/            # Professional PDF financial statement, Excel, CSV, shareable text summary
    ├── receipts/           # Receipt gallery, camera/gallery/PDF attachment, OCR-ready metadata
    └── profile/            # User profile, currency, language, theme, backup/restore, app lock, premium gate
```

---

## 4. Database Architecture (SQLite via Drift)

All entities use **UUID v4 string primary keys**, `createdAt`, `updatedAt`, `deletedAt` (soft delete for future sync), `syncStatus` (`localOnly` / `pending` / `synced`), and `userId` (data isolation ready).

### Core Entities (17 Tables)
1. `users` — Profile, display name, photo path, default currency, preferred language, theme mode, app lock flag
2. `trips` — Name, start location, primary destination, multiple destinations (JSON), departure/return dates, traveller count, trip type, description, cover image, planned budget, currency, status, isGroupTrip
3. `trip_members` — Traveller name, contact/avatar, contribution, role, linked userId
4. `vehicles` — Name, type (Car/SUV/Bike/Scooter/Other), reg number, fuel type, mileage, tank capacity, start/end odometer, isDefault
5. `transport_entries` — Mode (Private/Public), category (Train/Bus/Auto/Metro/Flight/etc.), from/to, travel date, ticket count, passenger count, per-person fare, total fare, booking charges, payment method, booking ID, linked vehicleId, linked expenseId
6. `fuel_entries` — Trip/vehicle link, date, location, station, quantity (L), price/L, total amount, odometer reading, payment method, receipt attachment, linked expenseId
7. `annual_toll_passes` — Pass name, purchase cost, valid from/to, notes
8. `annual_pass_allocations` — Pass ID, Trip ID, allocated amount
9. `toll_entries` — Trip/vehicle link, plaza name, amount, dateTime, payment mode (FASTag/Cash), passType (Regular/Annual Pass), isEligibleForPass, linked annualPassId, receipt, linked expenseId
10. `expense_categories` — Parent group (Transport/Accommodation/Food/Sightseeing/Shopping/Other), name, icon key, color hex, isCustom, isDefault
11. `expenses` — Trip ID, title/name, categoryId, amount, originalAmount, originalCurrency, exchangeRate, dateTime, location, paidByMemberId, paymentMethod, description, notes, splitType, sourceModule (`manual`/`fuel`/`toll`/`transport`), sourceRecordId
12. `expense_splits` — Expense ID, memberId, shareAmount, sharePercentage
13. `budgets` — Trip ID, categoryId (null = overall trip budget), plannedAmount, dailyLimit, alertAt80, alertAt100
14. `daily_itineraries` — Trip ID, dayNumber, date, time, title, location, description, estimatedCost, actualCost, notes, isCompleted
15. `settlements` — Trip ID, fromMemberId, toMemberId, amount, settledAt, paymentMethod, notes
16. `attachments` — Owner type (`expense`/`fuel`/`toll`/`transport`), owner ID, file path, file type (`image`/`pdf`), ocrExtractedJson
17. `currency_rates` — Base currency, target currency, rate, isManual, updatedAt

---

## 5. Navigation Structure

- **Bottom Navigation (5 Destinations via `StatefulShellRoute`):**
  1. **Home** (`/home`) — Financial Dashboard + Quick Actions
  2. **My Trips** (`/trips`) — Trip list, status filters, search, create trip
  3. **Add Expense (+)** (Center Elevated Gradient FAB) — Opens Quick Add Expense sheet/screen bound to active/selected trip
  4. **Analytics** (`/analytics`) — Interactive cross-trip & per-trip financial charts
  5. **Profile** (`/profile`) — Settings, Currency, Localization, Backup/Restore, Security, Premium readiness
- **Trip Details Screen (`/trips/:tripId`) — 7 Functional Tabs:**
  1. `Overview` (KPIs, remaining budget, quick actions, recent trip expenses)
  2. `Expenses` (Filterable list, search, category chips, add/edit/delete)
  3. `Transport` (Private Vehicle + Fuel Calculator + Tolls + Public/Mixed Transport legs)
  4. `Budget` (Trip & category progress bars, 80%/100% alerts, daily & per-person limits)
  5. `Itinerary` (Day-wise schedule, estimated vs actual cost, completion toggles)
  6. `Travellers` (Members, split rules, auto-settlement matrix, mark settled)
  7. `Reports` (PDF Statement, Excel, CSV, Shareable summary)

---

## 6. 7-Phase Development Plan & Verification Gates

- **Phase 1: Foundation, Branding, Theme, Navigation, Database & Home Dashboard**
  - Flutter project setup (`com.tripledger.travelmanager`, TripLedger branding, icon/splash base)
  - Material 3 Light/Dark Theme, color system, reusable cards & empty states
  - Full Drift SQLite schema + migrations + default categories & INR currency seeding
  - 5-tab Navigation Shell + placeholder-free routing
  - Live Home Dashboard connected to real SQLite streams (Total/Active/Completed trips, Total/Monthly/Avg expenses, Upcoming trips, Recent transactions, Monthly Spending Bar Chart, Category Donut/Pie Chart, Quick Create Trip CTA)
- **Phase 2: Trip Management, Expense Management & Custom Categories**
  - Full Trip CRUD (all types, statuses, multi-destination chips, cover photo picker, individual vs group trip)
  - Full Expense CRUD (nested categories, payment methods, multi-currency conversion with manual rate fallback, validation, edit/delete)
  - Custom Category Management + Trip Details `Overview` & `Expenses` tabs
- **Phase 3: Complete Transport Management System**
  - Private Vehicle profiles, odometer tracking, all vehicle expenses
  - Fuel Calculator (`Fuel Required = Distance / Mileage`, `Fuel Cost = Fuel Required × Price`), multi-refill tracking
  - Toll Management (FASTag/Cash, Annual Pass purchase & multi-trip allocation, explicit eligible/non-eligible tracking — never auto-free)
  - Public/Local Transport (19+ categories, ticket/passenger fare math, booking charges, booking ID)
  - Mixed Transport multi-leg timeline summing into Total Transport Cost
- **Phase 4: Budget Management, Group Expense Splitting & Itinerary**
  - Trip & Category Budgets, 80% warning & 100% overrun alerts, daily & per-person limits
  - Group Travellers, Equal / Individual / Custom / Percentage splits, Minimum-transfer Settlement Solver & Settlement History
  - Day-wise Itinerary builder with time, location, estimated vs actual cost, completion status
- **Phase 5: Interactive Analytics, Reports/Export & Receipt Manager**
  - All 10 interactive charts (click slice/bar to drill into expenses)
  - Professional PDF Financial Statement, Excel `.xlsx`, CSV, and Shareable Summary
  - Receipt & Document Manager (Camera, Gallery, PDF attachment, multi-receipt preview, OCR parser interface)
- **Phase 6: Profile, Localization (EN/BN/HI), Backup/Restore, App Lock & Premium Architecture**
  - Full English, Bengali, and Hindi UI translations
  - Offline JSON/ZIP Backup & Restore + data isolation & duplicate-transaction guards
  - Optional App Lock (PIN/Biometric), Budget Notification alerts, Free vs Premium feature entitlement architecture (zero fake buttons)
- **Phase 7: Full QA, Unit/Widget/DB Testing, Optimization & Android Release APK + AAB**
  - Automated unit tests (calculators, split solver, DB migrations), widget tests
  - Android Manifest permissions, signing config (no hardcoded secrets), Release APK & Play Store AAB build & verification
