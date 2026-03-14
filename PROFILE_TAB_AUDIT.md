# Profile tab – full audit (how it all works)

## File map

| File | Role |
|------|------|
| **lib/viewmodels/profile_viewmodel.dart** | State for “my profile” tab: profile, positions, balance, real-time updates. |
| **lib/views/profile/profile_screen.dart** | UI for the Profile tab (logged-in user). |
| **lib/views/settings/edit_profile_screen.dart** | Edit name, username, bio, avatar; uses same ProfileViewModel when opened from profile. |
| **lib/viewmodels/public_profile_viewmodel.dart** | State for viewing someone else’s profile (by address or username). |
| **lib/views/profile/public_profile_screen.dart** | UI for “other user” profile (follow button, read-only). |
| **lib/views/profile/public_profile_shimmer.dart** | Shimmer placeholder while public profile loads. |
| **lib/views/profile/open_positions_screen.dart** | Full-screen list of open positions (uses ProfileViewModel). |
| **lib/services/user_service.dart** | API: getProfile, updateProfile, getPublicProfile, getPublicProfileByAddress, getUserStats, getPositions, getPublicPositions. |
| **lib/models/user_model.dart** | UserModel (API/Gamma), UserProfile (UI shape), AuthResponse. |

---

## 1. “My profile” flow (Profile tab)

### Entry point

- **home_screen.dart** shows bottom nav; the Profile tab is `const ProfileScreen()`.

### ProfileScreen

- **Provider**: `ChangeNotifierProvider(create: (_) => ProfileViewModel())`. New VM per tab mount.
- **Post-frame**: `viewModel.initializeBalanceNotifier(context)` to wire balance + position auto-updates.
- **VM constructor**: Calls `loadProfile()` and `loadPositions()` immediately; sets up `PositionUpdater` listener.
- **UI**:
  - If `viewModel.userProfile == null` → full-screen `CircularProgressIndicator`.
  - Else → header (username + settings), avatar (tap → Edit Profile), handle, stats (Trades / Followers / Following), bio (tap → Edit Profile), portfolio card (balance, profit, time filters, chart), “Cash balance” row, expandable Open/Closed positions.
- **Chart**: When `viewModel.isLoading` (e.g. after time filter change), chart area shows a small spinner; rest of page stays.
- **Open/Closed positions**: Expanded on tap; each section loads on first expand (`loadOpenPositions` / `loadClosedPositions`) and shows its own loading spinner.

### ProfileViewModel (my profile)

- **Data**: `_userProfile` (UserModel from backend), `_openPositions`, `_closedPositions`.  
- **Computed**: `userProfile` getter builds a **UserProfile** (display shape) from `_userProfile` + BalanceNotifier balance + P/L from open positions. Username is forced to start with `@`; followers/following are formatted via `AppConstants.formatCount`.
- **Loading flags**: `_isLoading` (profile), `_isLoadingOpenPositions`, `_isLoadingClosedPositions` (and legacy `_isLoadingPositions` for bulk load).
- **APIs**:
  - **Profile**: `_userService.getProfile(timeFilter)` → GET `/users/profile` (backend). Time filter is sent but backend may ignore it; chart is still full dataset.
  - **Positions**: `_userService.getPositions(type: 'open'|'closed')` → GET `/users/positions` (backend).
- **Balance**: From `BalanceNotifier` when present; else from profile. ViewModel listens to BalanceNotifier and refreshes balance display; also starts `PositionUpdater` (e.g. every 5s) and a 30s timer to call `balanceNotifier.loadBalance()`.
- **Time filter**: `setTimeFilter(filter)` updates `_selectedTimeFilter` and calls `loadProfile()` again.
- **Sell flow**: From profile or open positions screen, sell opens trade bottom sheet; on success, `loadOpenPositions()` and `loadProfile()` are called to refresh.

### Edit profile (EditProfileScreen)

- **Opened from**: Profile tab (avatar or bio tap) with `ChangeNotifierProvider.value(value: viewModel, child: EditProfileScreen())`, or from Settings.
- **State**: Own `_isLoading`, `_isSaving`, `_error`, `_avatarPath`, `_selectedImageFile`; controllers for name, username, bio.
- **Load**: `initState` → `_loadProfile()` → `UserService.getProfile()` (no time filter) → fills controllers and `_avatarPath`. Shows full-screen spinner until done.
- **Save**: `_saveProfile()` → `UserService.updateProfile(name, username, bio, avatarFile)`. Currently **always multipart** PUT to `/users/profile` (backend PUT accepts JSON; avatar upload would need server-side multipart support). On success: if `ProfileViewModel` is in context, calls `profileViewModel.loadProfile()`, then pops and shows success snackbar.
- **No ViewModel**: When opened from Settings, there is no ProfileViewModel in context; save still works but the main Profile tab is not refreshed until user goes back to it (tab’s VM will refetch on next load if needed).

### Open positions screen (OpenPositionsScreen)

- **Uses**: `Provider.of<ProfileViewModel>(context)` – expects to be used where ProfileViewModel is above in the tree (e.g. after navigating from Profile tab with that VM).
- **Behavior**: On init and when dependencies change, calls `viewModel.refreshPositions()` (which runs `loadPositions()`). Renders `viewModel.openPositions` (ClosedPositionModel list). Each row has a Sell button that opens trade bottom sheet; on sheet close it calls `refreshPositions()` again.
- **Note**: If this screen is ever pushed from a route that doesn’t have ProfileViewModel (e.g. from Settings), Provider will throw unless a parent provides it.

---

## 2. “Other user” profile flow (public profile)

### Entry points

- **Feed**: Tapping a feed item opens `PublicProfileScreen(polymarketAddress: item.polymarketAddress)`.
- **Following**: Tapping a user opens `PublicProfileScreen(polymarketAddress: ..., username: ..., ...)` (see following_screen.dart).

### PublicProfileScreen

- **Provider**: `ChangeNotifierProvider(create: (_) => PublicProfileViewModel(polymarketAddress: ..., username: ...))` then `viewModel.loadProfile()`.
- **UI**:
  - If `isLoading && userProfile == null` → **PublicProfileShimmer**.
  - If `error != null && userProfile == null` → error message + Retry.
  - If `userProfile == null` (but not loading) → “Profile not found”.
  - Else → back button, username, avatar (read-only), handle, Follow/Unfollow, stats, bio (if any), portfolio card (profit + time filters + chart), then trades/positions section.
- **Chart**: When `isLoading || chartLoading`, chart area shows shimmer; otherwise `ChartPainter` with `profile.chartData`.

### PublicProfileViewModel

- **Input**: Either `polymarketAddress` or `username` (or both); one required.
- **Profile load**:
  - If **polymarketAddress**: Calls PolymarketService `getUserProfile(address)` (Gamma public-profile). If that returns data, builds `UserModel` with `fromGammaPublicProfileJson`, then starts chart/profit load in background (`_loadChartAndProfitForAddress`). If Gamma fails, fallback is `UserService.getPublicProfileByAddress(...)`.
  - If **username** only: `UserService.getPublicProfile(username)` (Gamma search + public-profile + our stats).
- **Chart/profit**: For address, uses `PolymarketService.getUserPnlChart(address, interval)`; interval comes from `_appTimeFilterToPnlInterval` (24h→1d, 7d→1w, 30d→1m, All→all). If that fails or is empty, falls back to `getPublicProfileByAddress` for chart/profit.
- **Positions**: `loadOpenPositions()` / `loadClosedPositions()`: when **polymarketAddress** set, use PolymarketService `getPositions` / `getClosedPositions`; when **username** only, use `UserService.getPublicPositions(username: ..., type: open|closed)`.
- **Follow**: `_checkFollowingStatus()` uses SocialService `isFollowing(polymarketAddress | userId)`. `followUser()` / `unfollowUser()` call SocialService then optimistically update followers count (or reload stats when by address).
- **userProfile getter**: Builds **UserProfile** from `_userProfile` (UserModel), adding `@` to username and formatting followers/following.

### PublicProfileShimmer

- Layout placeholder matching public profile: back + title, avatar, handle, button, stats row, chart block, positions block. Uses `Shimmer.fromColors` with dark gray base/highlight.

---

## 3. UserService – profile APIs

| Method | Endpoint / source | Auth | Purpose |
|--------|-------------------|------|--------|
| **getProfile** | GET `/users/profile` | Yes | Current user profile (my profile + edit screen). |
| **updateProfile** | PUT `/users/profile` (multipart) | Yes | Update name, username, bio, optional avatar file. |
| **getPublicProfileByAddress** | Gamma public-profile + GET `/users/stats` | No | Public profile by Polymarket address; stats from our backend. |
| **getPublicProfile** | Gamma search + public-profile + GET `/users/stats` | No | Public profile by username. |
| **getUserStats** | GET `/users/stats?polymarketAddress=|userId=` | No | Followers / following (and trades if we add it). |
| **getPositions** | GET `/users/positions?type=&timeFilter=` | Yes | My open/closed positions. |
| **getPublicPositions** | GET `/users/public/positions?polymarketAddress=|username=&type=&timeFilter=` | No | Someone else’s positions. |

- **UserModel**: From backend uses `UserModel.fromJson` (camelCase). From Gamma uses `UserModel.fromGammaPublicProfileJson` (proxyWallet, name, pseudonym, profileImage, etc.).
- **UserProfile**: UI-only DTO (username, handle, avatarPath, trades, followers, following, bio, balance, profit, chartData). Built in both ProfileViewModel and PublicProfileViewModel from UserModel (+ balance/PnL where applicable).

---

## 4. Data flow summary

- **Profile tab**: Home → ProfileScreen → ProfileViewModel → UserService.getProfile + getPositions. Display uses UserProfile from VM; balance from BalanceNotifier; P/L from open positions. Edit Profile and Open Positions reuse the same VM when opened from profile.
- **Edit profile**: EditProfileScreen → UserService.getProfile (load), UserService.updateProfile (save). Optionally refreshes ProfileViewModel if in context.
- **Public profile**: PublicProfileScreen → PublicProfileViewModel → Gamma (and/or UserService getPublicProfile*) for profile; PolymarketService or UserService for chart and positions; SocialService for follow state and follow/unfollow.

---

## 5. Duplicate UserProfile class

- **ProfileViewModel** defines `UserProfile` and **ClosedPositionModel** at the bottom of the file.
- **PublicProfileViewModel** defines its own **UserProfile** (same shape).
- **user_model.dart** does not define UserProfile; it defines UserModel and AuthResponse.
- So there are two separate `UserProfile` classes (profile_viewmodel.dart and public_profile_viewmodel.dart) with the same field set. Consider moving one shared definition to user_model.dart or a small profile_models.dart to avoid drift.

---

## 6. Backend expectations (profile)

- **GET /api/v1/users/profile**: Returns `{ user: { id, email, name, username, handle, avatarUrl, avatarPath, bio, balance, profit, trades, followers, following, chartData, createdAt } }` (camelCase). Auth required; backend ensures profile row exists.
- **PUT /api/v1/users/profile**: JSON body `{ name?, username?, bio? }`. Auth required. Responds with updated `{ user: ... }`. Avatar upload would require multipart handling on the server (not implemented yet); Flutter currently sends multipart for every update (no JSON-only branch in the current user_service).
