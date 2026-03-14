# Profile page – loading state audit

## 1. Main profile tab (`ProfileScreen` + `ProfileViewModel`)

### When loading is shown

| Where | Condition | UI |
|-------|-----------|-----|
| **Full-page initial load** | `viewModel.userProfile == null` | Full-screen `CircularProgressIndicator` (center of `SingleChildScrollView`). Shown until first `loadProfile()` completes and sets `_userProfile`. |
| **Portfolio chart** | `viewModel.isLoading` (and profile already loaded) | Small 24×24 green `CircularProgressIndicator` inside the chart card, in place of the chart. Shown when profile is reloaded (e.g. after changing time filter). |
| **Open positions** | `viewModel.isLoadingOpenPositions` and section expanded | Padding + centered 24×24 green `CircularProgressIndicator` inside the “Open positions” section. |
| **Closed positions** | `viewModel.isLoadingClosedPositions` and section expanded | Same as open positions, inside “Closed positions” section. |

### When loading is set/cleared

- **`_isLoading`**  
  - Set `true` at start of `loadProfile()`, `false` in `finally`.  
  - `loadProfile()` is called: in constructor, on `setTimeFilter()`, after sell flow success, and when Edit Profile calls `profileViewModel.loadProfile()` after save.

- **`_isLoadingOpenPositions`**  
  - Set in `loadOpenPositions()` (true at start, false in finally).  
  - Triggered when the user expands “Open positions” (and not already loading).

- **`_isLoadingClosedPositions`**  
  - Set in `loadClosedPositions()` (true at start, false in finally).  
  - Triggered when the user expands “Closed positions” (and not already loading).

### Important detail

- Initial load uses **`userProfile == null`**, not `isLoading`. So:
  - While the first `loadProfile()` is in progress, you see the full-page spinner.
  - After the first success, `userProfile != null`, so the main content (header, avatar, stats, chart, positions) is shown.
  - On later reloads (e.g. time filter), `isLoading` is true but `userProfile` is still the previous value, so you see the **chart-area-only** spinner (line 341), not the full-page one.

---

## 2. Edit profile screen (`EditProfileScreen`)

### When loading is shown

| Where | Condition | UI |
|-------|-----------|-----|
| **Full-screen initial load** | `_isLoading == true` | `Center(child: CircularProgressIndicator())` instead of the form. Set in `initState` → `_loadProfile()`, cleared when `getProfile()` resolves (success or error). |
| **Save button** | `_isSaving == true` | Save button shows a 20×20 black `CircularProgressIndicator` instead of “Save” text; button is disabled. |

### When loading is set/cleared

- **`_isLoading`**  
  - Initial `true` (line 33).  
  - Set `true` at start of `_loadProfile()`, then `false` in `setState` after `_userService.getProfile()` completes (success or catch).

- **`_isSaving`**  
  - Set `true` at start of `_saveProfile()`, `false` in `setState` in the catch block (on success the screen is popped before updating state).

---

## 3. Public profile screen (`PublicProfileScreen` + `PublicProfileViewModel`)

### When loading is shown

| Where | Condition | UI |
|-------|-----------|-----|
| **Initial load** | `viewModel.isLoading && viewModel.userProfile == null` | `PublicProfileShimmer()` (shimmer placeholder). |
| **Chart area** | `viewModel.isLoading \|\| viewModel.chartLoading` | Loading indicator in the chart area (line 241). |

---

## Summary

- **Profile tab**: Full-page spinner only when `userProfile == null` (first load). Chart spinner when `isLoading` and profile already loaded. Section spinners when open/closed positions are loading and their section is expanded.
- **Edit profile**: Full-screen spinner while `_loadProfile()` runs; Save button spinner while `_saveProfile()` runs.
- **Public profile**: Shimmer when loading and no profile yet; chart loading when `isLoading || chartLoading`.
