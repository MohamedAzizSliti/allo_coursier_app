# Allo Coursier Zaghouan — Platform Overview (Web + Mobile)

> Full picture of the product: what it is, what we use, how both apps work, and how parcels flow end to end.

**Company:** Allo Coursier Zaghouan  
**Address:** Av. de l'Indépendance, 1100 Zaghouan, Tunisie  
**Matricule fiscal:** 1754935/P/A/C/000  
**Email:** allocoursierzaghouan@gmail.com  
**Phone:** +216 25 406 333  

**Codebases:**

| Platform | Folder | Stack |
|----------|--------|--------|
| **Web** | `Desktop/alloCoursier` | Next.js 16 · React 19 · TypeScript · Tailwind · Supabase |
| **Mobile** | `Desktop/allocoursierzaghouan/allo_coursier_app` | Flutter / Dart · Dio REST · FCM · secure storage |

**Live API (mobile):** `https://allo-coursier.vercel.app/api/mobile`  
**Web deploy:** Vercel (same product family as the mobile API host)

---

## 1. What the product is

Allo Coursier is a **last-mile parcel delivery platform** for Zaghouan / Tunisia. It connects:

| Role | French | What they do |
|------|--------|--------------|
| `business_client` | Expéditeur | Create orders, track parcels, see money / ledger |
| `delivery_person` | Livreur | Scan QR, deliver, report Retour / Annuler / Relivrer |
| `agent` | Agent | Ops: orders, circuit, assign drivers, confirm colis |
| `admin` | Administrateur | Full ops + fleet, payments, activity, user admin |

Same business rules on **web and mobile**. Different shells for each device.

---

## 2. Platform split — Web vs Mobile

| Concern | Web (`alloCoursier`) | Mobile (`allo_coursier_app`) |
|---------|----------------------|------------------------------|
| **Primary users** | Expéditeurs on desktop + staff portals | Field use (livreurs, agents) + clients on phone |
| **Auth** | Supabase Auth (email/password) | JWT via mobile REST (`/auth/login`, refresh) |
| **Data** | Supabase PostgreSQL + RLS (+ mock mode) | REST `/api/mobile` on Vercel; places/tarifs also via Supabase |
| **Realtime** | Supabase Realtime subscriptions | Polling / refresh + FCM push |
| **Push** | Optional FCM via web Firebase | Firebase Cloud Messaging + local notifications |
| **QR** | `html5-qrcode` (browser camera) | `qr_code_scanner_plus` (native camera) |
| **PDF** | `@react-pdf/renderer` | `pdf` + `printing` |
| **i18n** | FR-focused UI (spec bilingual) | **Arabic (RTL default) + French** |
| **Access model** | Public landing + secret staff URLs | Single app → role dashboard after login |
| **Maps** | No turn-by-turn maps | No turn-by-turn maps (gouvernorat / ville pickers) |

Both platforms share the same **parcel lifecycle**, **fees**, **roles**, and **COD / payout** logic.

---

## 3. Tech stack

### 3.1 Shared / backend

| Piece | Technology |
|-------|------------|
| Database | Supabase PostgreSQL + RLS |
| Auth (web) | Supabase Auth |
| Auth (mobile) | Mobile JWT API (access + refresh tokens) |
| Places / villes / weekdays | Supabase tables + RPCs (`delivery_weekdays`, etc.) |
| Edge / server logic | Supabase Edge Functions (create-user, notifications, payments…) |
| Hosting | Vercel (web app + `/api/mobile` for Flutter) |
| Push | Firebase Cloud Messaging |

### 3.2 Web app (`allo-coursier-web`)

| Category | Choice |
|----------|--------|
| Framework | Next.js 16 (App Router) |
| UI | React 19, Tailwind CSS 4, shadcn / Base UI, lucide-react |
| Forms | react-hook-form + zod |
| Data | TanStack React Query, Supabase JS + SSR helpers |
| PDF / QR | `@react-pdf/renderer`, `qrcode`, `html5-qrcode` |
| Tests | Vitest, Playwright e2e, Testing Library |
| Themes | next-themes, sonner toasts |

**Layout:**

```
src/app/            routes (landing, /login, admin-portal, livreur-portal)
src/features/       screens per portal (expediteur, admin, livreur)
src/components/     shells, guards, QR, PDFs, shadcn
src/domain/         pricing, scanner rules, stats, permissions
src/data/           repositories: mock adapter + Supabase adapter
supabase/           migrations, RLS, RPCs, Edge Functions
e2e/                Playwright journeys
```

### 3.3 Mobile app (`allo_coursier_app` v1.0.2+3)

| Category | Choice |
|----------|--------|
| Framework | Flutter / Dart SDK ^3.8 |
| HTTP | Dio ^5.7 (`AlloApi` singleton) |
| Session | flutter_secure_storage + JWT refresh |
| Push | firebase_core, firebase_messaging, flutter_local_notifications |
| QR | qr_code_scanner_plus, qr_flutter |
| PDF | pdf, printing |
| i18n | Custom `AppStrings` AR/FR + flutter_localizations |
| UX | permission_handler, url_launcher, fluttertoast, native splash / icons |
| Tests | flutter_test, integration_test |

**Layout:**

```
lib/
├── config/       api_config, supabase_config, office_contact
├── domain/       fees, payout, schedule, handover, access
├── models/       commande, user, vehicle, parcel_status, tarif…
├── screens/      auth, onboarding, business_client, agent, livreur, scan
├── services/     API clients, session, FCM, transitions
├── widgets/      shared UI
├── l10n/         LocaleController + strings
└── theme/        brand beige theme
```

---

## 4. Architecture (both platforms)

```mermaid
flowchart TB
  subgraph clients [Clients]
    Web[Next.js Web]
    Mobile[Flutter Mobile]
  end

  subgraph backends [Backends]
    Vercel[Vercel Web + /api/mobile]
    SB[(Supabase PostgreSQL)]
    Auth[Supabase Auth]
    FCM[Firebase FCM]
    Edge[Supabase Edge Functions]
  end

  Web -->|SSR / client| Auth
  Web -->|queries + RLS| SB
  Web --> Edge
  Mobile -->|JWT REST| Vercel
  Mobile -->|places / tarifs reads| SB
  Mobile --> FCM
  Web -.->|optional push| FCM
  Vercel --> SB
  Edge --> SB
  Edge --> FCM
```

---

## 5. Access & entry flows

### 5.1 Web — URLs

**Public**

| URL | Page |
|-----|------|
| `/` | Marketing landing |
| `/login` | Expéditeur login only |

**Secret (not linked on landing — shared privately)**

| URL | Who |
|-----|-----|
| `/admin-portal/login` | Admin + Agent |
| `/livreur-portal/login` | Livreur |

Wrong role on a portal → access denied → redirect to the correct dashboard.

### 5.2 Mobile — first launch

```
Language welcome (AR / FR)
  → Onboarding (3 slides: colis, livraison, wallet)
    → Login (any role, same screen)
      → Change password if temporary password
        → Role dashboard
```

Forgot password on mobile = **contact the office** (email / phone), not a self-service API reset.

### 5.3 Role → shell

| Role | Web | Mobile |
|------|-----|--------|
| Expéditeur | `/dashboard/*` | `ClientDashboard` |
| Admin / Agent | `/admin-portal/*` | `AgentDashboard` |
| Livreur | `/livreur-portal/*` | `LivreurDashboard` |

---

## 6. Parcel lifecycle (shared)

Canonical statuses (API + UI):

```
En cours  →  En dépôt  →  En route  →  Livré
                 ↑            │
                 │       Retour / Annuler / Relivrer*
                 └────────────┘
```

\* **Relivrer** only if the parcel already had a **Retour** (`had_retour`).

| Status | Also accepted (API aliases) |
|--------|-----------------------------|
| En cours | `CREATED` |
| En dépôt | `IN_DEPOT` |
| En route | `IN_ROUTE` |
| Livré / Livrer | `DELIVERED` |
| Relivrer | `REDELIVER` |
| Retour | `RETURN` |
| Annulé / Annuler | `REJECTED` |

Board filters also include **Payé**.  
Display id format: **`HT{id}`**.

### Who changes status

| Transition | Typical actor |
|------------|----------------|
| Create order | Expéditeur (or staff on behalf of client) |
| En cours → En dépôt | Agent / Admin (confirm colis) |
| En dépôt → En route | Agent / Admin (assign driver / vehicle / date) |
| En route → Livré / Retour / Annuler / Relivrer | Livreur (QR) or staff scan |
| Retour / Annuler → En dépôt | Ops re-intake |
| Edit / cancel own order | Expéditeur only while **En cours** or **En dépôt** |

---

## 7. End-to-end product flows

### 7.1 Expéditeur (web + mobile)

1. Log in (web: `/login` · mobile: login screen)  
2. See home stats + **weekly delivery plan** by gouvernorat  
3. **Create order** — destination (gouvernorat / ville), weight, fee, delivery date  
4. Track list + details by status  
5. View **transactions / ledger** and available balance  
6. Request **withdrawal** / follow payouts  
7. Receive **notifications** on status changes  

### 7.2 Agent / Admin (web + mobile)

1. Dashboard KPIs  
2. **Delivery circuit** — pick vehicle + date, list parcels for the run  
3. Generate / print **PDF** circuit + bon de livraison  
4. Order board — filter by status, gouvernorat, vehicle, dates  
5. Confirm colis, assign livreur / vehicle  
6. Manage users (create / ban by permission)  
7. Vehicles (CRUD + assign driver) — **admin** heavier on web drawer  
8. **Payments / handover** confirm — mostly **admin**  
9. QR scan (floating action)  
10. Reference data (tarifs / places)  
11. Activity feed — **admin**  

### 7.3 Livreur (web + mobile)

1. Must be linked to a **vehicle**  
2. See day stats + assigned parcels  
3. Open **QR scanner** (or manual code entry on mobile)  
4. Lookup parcel → choose outcome: Livrer / Retour / Annuler (/ Relivrer)  
5. Notifications  

---

## 8. Business rules (shared domain)

| Rule | Detail |
|------|--------|
| Delivery fee | ~**8 DT** standard zone · ~**9 DT** remote · **+1 DT/kg** if weight **> 10 kg** |
| Weekly plan | Delivery days by gouvernorat (Supabase RPC + offline fallback on mobile) |
| COD handover | Collected product amounts + delivery fees; cancel fee ≈ **50%** of frais |
| Expéditeur payout | Net credit ≈ `prix colis − frais de livraison` |
| Geography | Tunisia gouvernorats → villes → secteurs (pickers, not GPS navigation) |
| Languages | Product bilingual **FR / AR**; mobile ships full RTL Arabic |

Domain code lives in:

- Web: `src/domain/`  
- Mobile: `lib/domain/` (`delivery_fee.dart`, `colis_payout.dart`, `handover.dart`, `delivery_schedule.dart`, `circuit_sheet.dart`, `account_access.dart`, …)

---

## 9. Features checklist

### Shared (both platforms)

- [x] Four roles with RBAC  
- [x] Full parcel state machine  
- [x] Create / track / filter orders  
- [x] QR scan + status outcomes  
- [x] Delivery circuit + PDF  
- [x] Vehicles & livreur assignment  
- [x] COD / payments / balances  
- [x] Notifications inbox  
- [x] Brand beige + logo theme  
- [x] Tarifs & place référentiel  

### Web-specific

- [x] Public marketing landing page  
- [x] Secret admin & livreur portal URLs  
- [x] Supabase Auth + RLS  
- [x] Mock data mode for demo (`NEXT_PUBLIC_DATA_SOURCE=mock`)  
- [x] Realtime-friendly Supabase subscriptions  
- [x] Playwright e2e + Vitest coverage  

### Mobile-specific

- [x] First-run language + onboarding  
- [x] Full Arabic RTL + French toggle  
- [x] Secure JWT session + background `/auth/me` validation  
- [x] FCM push registration (`POST /push-tokens`)  
- [x] Native camera QR + print/share PDF  
- [x] Offline-friendly token / user card cache  
- [x] Android + iOS production targets  

---

## 10. Permissions snapshot

| Action | Admin | Agent | Expéditeur | Livreur |
|--------|:-----:|:-----:|:----------:|:-------:|
| Create drivers | ✓ | — | — | — |
| Create agents / clients | ✓ | ✓ (limited) | — | — |
| Fleet CRUD | ✓ | use / limited | — | — |
| Confirm payments / handover | ✓ | — | — | — |
| Create own orders | ✓ staff | ✓ staff | ✓ | — |
| Edit/cancel own (early status) | — | — | ✓ | — |
| Confirm colis → dépôt | ✓ | ✓ | — | — |
| Claim / deliver via QR | ✓ | ✓ | — | ✓ |
| Mark parcel paid | ✓ | — | — | — |

Exact gates: web `src/domain` permissions · mobile `lib/domain/account_access.dart` + `parcel_transition_service.dart`.

---

## 11. API / data surfaces (mobile REST examples)

Under `/api/mobile` (Flutter):

- `/auth/login`, `/auth/refresh`, `/auth/me`
- `/users`, `/commandes`, `/commandes/:id/*`
- `/colis-du-jour`, `/scanner/lookup`
- `/vehicles`, `/circuits/bon`
- `/payments/*`, `/transactions`
- `/notifications`, `/push-tokens`
- `/dashboard`, `/activity`, `/tarifs`

Web talks to the **same business data** primarily through **Supabase** (and Edge Functions), with repository adapters so mock vs live can swap.

---

## 12. How to talk about it (LinkedIn / pitch)

**One-liner:**

> Allo Coursier Zaghouan is a bilingual **web + mobile** delivery platform: merchants create parcels on the web or app, agents run circuits and PDFs, drivers scan QR in the field, and COD / payouts stay tracked end to end.

**Platforms:**

- **Web** — landing page, client portal, secret admin & livreur portals (Next.js + Supabase)  
- **Mobile** — Flutter app for Android/iOS with AR/FR, FCM, native QR, and JWT mobile API  

**Contact:** allocoursierzaghouan@gmail.com · +216 25 406 333  

---

## 13. Related docs

| Doc | Where |
|-----|--------|
| Web README | `alloCoursier/README.md` |
| Web full screen spec | `alloCoursier/WEB_APP_SPECIFICATION.md` (also copied under mobile) |
| Mobile push setup | `allo_coursier_app/docs/PUSH_SETUP.md` |
| Mobile API gaps | `allo_coursier_app/docs/API_GAPS.md` |
| This overview | `allo_coursier_app/PLATFORM_OVERVIEW.md` |

---

*Last updated from static analysis of the Flutter mobile app and the Next.js web app. Keep this file in sync when roles, statuses, or backends change.*
