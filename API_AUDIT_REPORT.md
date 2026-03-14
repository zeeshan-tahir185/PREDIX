# API & Flutter Audit Report

**Date:** 2026-02-11  
**Scope:** Backend routes (`server/src/routes`), Flutter services calling `ApiService` (same base URL `/api/v1`).  
**No code changes** — inventory and mismatch report only.

---

## 1. Backend API inventory (what exists)

Base URL: `/api/v1`. All responses use `success(res, data)` → `{ success: true, data: <data> }` or `error(res, msg, status)` → `{ success: false, message }`.

| Method | Path | Auth | Implemented |
|--------|------|------|-------------|
| POST | `/auth/send-code` | No | ✅ auth.js |
| POST | `/auth/verify` | No | ✅ auth.js |
| POST | `/auth/session` | No (token in body/header) | ✅ auth.js |
| POST | `/auth/logout` | Yes | ✅ auth.js |
| DELETE | `/auth/account` | Yes | ✅ auth.js |
| GET | `/referrals/validate` | No | ✅ referrals.js |
| POST | `/referrals/apply` | Yes | ✅ referrals.js |
| GET | `/referrals/status` | Yes | ✅ referrals.js |
| GET | `/referrals/` | Yes | ✅ referrals.js |
| GET | `/wallet/status` | Yes | ✅ wallet.js |
| GET | `/wallet/address` | Yes | ✅ wallet.js |
| GET | `/wallet/reveal-key` | Yes | ✅ wallet.js |
| POST | `/wallet/generate` | Yes | ✅ wallet.js |
| POST | `/wallet/check-authorization` | Yes | ✅ wallet.js |
| POST | `/wallet/sync-balance` | Yes | ✅ wallet.js |
| GET | `/trades/balance` | Yes | ✅ trades.js |
| GET | `/health` | No | ✅ index.js |

**Not implemented on backend:** There is **no** `/api/v1/users` router. Files present under `server/src/routes/` are only: `auth.js`, `referrals.js`, `wallet.js`, `trades.js`. So all of the following return **404**:

- GET `/users/profile`
- PUT `/users/profile`
- GET `/users/public`
- GET `/users/positions`
- GET `/users/balance`
- GET `/users/public/positions`
- GET `/users/following`
- POST `/users/0/follow` / POST `/users/:id/follow`
- DELETE `/users/:userId/follow`
- GET `/markets` (and all `/markets/*`)
- GET `/feed/trending`, GET `/config/feed`, GET `/feed/polymarket`, GET `/feed`
- GET `/notifications/settings`, PUT `/notifications/settings`
- POST `/trades/orders`

---

## 2. Flutter services & endpoints they call

| Dart file | Endpoint(s) | Backend exists? |
|-----------|-------------|-----------------|
| **auth_service.dart** | POST `/auth/send-code`, POST `/auth/verify`, POST `/auth/logout`, DELETE `/auth/account` | ✅ All |
| **referral_service.dart** | GET `/referrals/validate`, POST `/referrals/apply`, GET `/referrals/status` | ✅ All |
| **wallet_service.dart** | GET `/wallet/status`, GET `/wallet/address`, GET `/wallet/reveal-key`, POST `/wallet/check-authorization`, POST `/wallet/sync-balance`, POST `/wallet/withdraw`, GET `/wallet/transactions`, POST `/wallet/generate` | ✅ Except `/wallet/withdraw`, `/wallet/transactions` (no route) |
| **trade_service.dart** | POST `/trades/orders`, GET `/trades/balance` | ✅ balance only; POST `/trades/orders` → 404 |
| **user_service.dart** | GET `/users/profile`, GET `/users/public`, PUT `/users/profile`, GET `/users/positions`, GET `/users/balance`, GET `/users/public/positions` | ❌ All 404 (no users route) |
| **social_service.dart** | GET `/users/following`, POST `/users/0/follow`, POST `/users/:id/follow`, DELETE `/users/:userId/follow` | ❌ All 404 |
| **markets_service.dart** | GET `/markets`, GET `/markets/:id`, GET `/markets/search`, GET `/markets/:id/activity`, GET `/markets/tags`, GET `/markets/tags/slug/:slug`, GET `/markets/events`, GET `/markets/teams` | ❌ All 404 |
| **feed_service.dart** | GET `/feed/trending`, GET `/config/feed`, GET `/feed/polymarket`, GET `/feed` | ❌ All 404 |
| **notification_service.dart** | GET `/notifications/settings`, PUT `/notifications/settings` | ❌ All 404 |

---

## 3. What needs to be returned (expected response shapes)

App parses `response.data` (i.e. the `data` field of `{ success, data }`). So below, “Return shape” is the **value of `data`** the app expects.

### 3.1 Auth

- **POST /auth/verify**  
  - **Return shape:** `{ user, token }`  
  - **user:** object parseable by `UserModel.fromJson`: `id`, `email`, `name`, `username`, `handle`, `avatarUrl`, `avatarPath`, `bio`, `balance`, `profit`, `trades`, `followers`, `following`, `chartData`, `createdAt`.  
  - **token:** string (Bearer).  
  - **Backend:** Returns exactly this via `userToJson(profile)` + accessToken. ✅

- **POST /auth/session**  
  - Same as verify: `{ user, token }`. ✅

### 3.2 Profile / Users (all currently 404)

- **GET /users/profile**  
  - **Return shape:** `{ user }`  
  - **user:** same `UserModel` shape as above.  
  - **Used by:** Profile tab; if this fails or returns wrong shape, `userProfile` stays null → infinite loading spinner.

- **PUT /users/profile**  
  - **Expected:** Response with updated user (e.g. `{ user }`).  
  - **App:** Sends multipart (name, username, bio, optional avatar file).

- **GET /users/positions**  
  - **Query:** `type` (open | closed), `timeFilter` (e.g. All).  
  - **Return shape:** `{ positions: [ ... ] }`  
  - **Each position:** `id`, `title`, `price`, `value`, `shares`, `change`, `isProfit`, `iconPath`, `marketId`, `polymarketId` (so `Position.fromJson(p)` works).  
  - **Used by:** Profile tab (open + closed positions). If missing → 404, positions fail silently; profile can still be stuck if GET profile also 404s.

- **GET /users/balance**  
  - **Return shape:** `{ balance, currency }` (e.g. `balance` number, `currency: 'USDC'`).  
  - **Used by:** UserService.getBalance() (e.g. home fallback).  
  - **Note:** BalanceNotifier uses **TradeService** → GET `/trades/balance`, which **does** exist and returns the same shape. ✅

### 3.3 Wallet

- **GET /wallet/status**  
  - **Return shape:** `hasWallet`, `walletAddress`, `walletActivated`, `walletActivatedAt`, `balance`, `lastBalanceSync`, `currency`.  
  - **Backend:** ✅ Matches.

- **GET /wallet/address**  
  - **Return shape:** `address`, `currency`, `network`, `minimumDeposit`, `qrCode`.  
  - **Backend:** ✅ Matches.

- **GET /wallet/reveal-key**  
  - **Return shape:** `privateKey`, `walletAddress`, `warning`.  
  - **Backend:** ✅ Matches.

- **POST /wallet/withdraw**, **GET /wallet/transactions**  
  - **Backend:** No routes → 404 if app calls them.

### 3.4 Trades

- **GET /trades/balance**  
  - **Return shape:** `{ balance, currency }`.  
  - **Backend:** ✅ Matches.

- **POST /trades/orders**  
  - **Expected:** `{ order }` (Order model).  
  - **Backend:** No route → 404.

### 3.5 Referrals

- **GET /referrals/validate**, **POST /referrals/apply**, **GET /referrals/status**, **GET /referrals/**  
  - **Backend:** Implemented; app expects success + data. ✅

---

## 4. Why the profile tab can “insta full always load”

- **Only way to leave loading:** `viewModel.userProfile != null`.  
- **Only way to set userProfile:** `loadProfile()` succeeds → `_userService.getProfile()` → **GET /users/profile** returns `data.user` and `UserModel.fromJson(data['user'])` doesn’t throw.
- **Current state:** There is **no** `/api/v1/users` route, so GET `/users/profile` → **404** → `getProfile()` throws → `_userProfile` never set → spinner forever.
- **Additional:** GET `/users/positions?type=open` and `?type=closed` also 404; positions fail (caught, empty lists). They don’t fix the spinner; only a successful profile response does.

So “what needs to be returned” for the profile tab to work: **GET /users/profile** must return `{ user: <UserModel-shaped object> }` (and optionally **GET /users/positions** returning `{ positions: [ Position-like objects ] }` for open/closed).

---

## 5. Summary table: endpoint vs backend vs app expectation

| App endpoint | Backend | Return shape expected | Status |
|--------------|---------|------------------------|--------|
| POST /auth/send-code | ✅ | (none / message) | OK |
| POST /auth/verify | ✅ | { user, token } | OK |
| POST /auth/session | ✅ | { user, token } | OK |
| POST /auth/logout | ✅ | {} | OK |
| DELETE /auth/account | ✅ | {} | OK |
| GET /referrals/* | ✅ | various | OK |
| GET /wallet/status | ✅ | status object | OK |
| GET /wallet/address | ✅ | address object | OK |
| GET /wallet/reveal-key | ✅ | privateKey object | OK |
| POST /wallet/generate | ✅ | walletAddress, message | OK |
| POST /wallet/check-authorization | ✅ | walletAddress, isAuthorized, checkedAt | OK |
| POST /wallet/sync-balance | ✅ | balance, syncedAt | OK |
| GET /trades/balance | ✅ | { balance, currency } | OK |
| GET /users/profile | ❌ 404 | { user } | **Missing – breaks profile tab** |
| GET /users/positions | ❌ 404 | { positions } | **Missing** |
| GET /users/balance | ❌ 404 | { balance, currency } | Missing (balance also via /trades/balance) |
| PUT /users/profile | ❌ 404 | updated user | Missing |
| GET /users/public, /users/public/positions | ❌ 404 | user / positions | Missing |
| GET/POST/DELETE /users/.../follow | ❌ 404 | various | Missing |
| GET /wallet/withdraw, /wallet/transactions | ❌ 404 | - | Missing |
| POST /trades/orders | ❌ 404 | { order } | Missing |
| GET /markets/*, /feed/*, /config/feed, /notifications/* | ❌ 404 | various | Missing |

---

## 6. Recommendations (no code edits, for planning)

1. **Profile tab:** Implement **GET /api/v1/users/profile** (and optionally **GET /api/v1/users/positions**) so the profile screen gets a valid `user` and can leave the loading state. Return shapes above.
2. **Users:** Add a **users** router (e.g. `users.js`) and mount at `/api/v1/users` for profile, positions, balance, and (if needed) public profile and update profile.
3. **Wallet:** Add **GET /wallet/transactions** and **POST /wallet/withdraw** only if the app is supposed to use them; otherwise remove or guard calls in Dart.
4. **Trading:** Implement **POST /trades/orders** if in-app order placement is required.
5. **Markets / Feed / Notifications:** Either implement under `/api/v1` or switch the app to another data source (e.g. Polymarket APIs) and document which endpoints are still from your backend.

End of report.
