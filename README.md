# 💰 IN & OUT — Personal Budget Manager & Financial Observability Platform

A cross-platform personal finance, budget tracking, and administrative telemetry suite built with **React 19 + Vite 8 + Tailwind CSS 4** on Web, **Flutter + Material 3 + Provider** for **Android & iOS**, and **Node.js Vercel Serverless REST APIs** backed by **Google Firebase (Authentication & Cloud Firestore)**.

---

## 📱 Mobile Application Gallery

<p align="center">
  <img src="output/screenshots/01_dashboard.png" width="19%" alt="Live Mobile Dashboard" />
  <img src="output/screenshots/02_accounts.png" width="19%" alt="Accounts & Balances" />
  <img src="output/screenshots/03_monthly_analysis.png" width="19%" alt="Monthly Analysis & Graph" />
  <img src="output/screenshots/04_transaction_details.png" width="19%" alt="Transaction Details Sheet" />
  <img src="output/screenshots/05_release_installed.png" width="19%" alt="Production Release App" />
</p>

---

## 🛠️ Complete Tech Stack

| Layer | Technologies & Libraries | Purpose |
|---|---|---|
| **Web Frontend** | React `19.2`, React Router `7.16`, Tailwind CSS `4.3`, Framer Motion `12.40`, Lucide Icons, React Hot Toast | Lazy-loaded SPA with code splitting (`react-vendor`, `firebase`, `recharts`, `framer-motion`, `date-fns`) |
| **Web Bundler & Linter** | Vite `8.0` (Rolldown), ESLint `10.3` + `eslint-plugin-react-hooks` | Manual vendor chunk isolation (`< 41 KB` main entry), fast HMR, strict hook & unused symbol checks |
| **Mobile App (Android & iOS)** | Flutter (`Dart ^3.12.1`), Material 3, Provider `6.1` | Single codebase compiled natively to ARM64 (Android) and iOS (`15.0+` deployment target) |
| **Charts & Formatting** | Recharts `3.8` (Web), FL Chart `1.3` (Mobile), `intl` / `date-fns` | Balance trend line charts, donut category breakdowns, monthly comparison bars, compact INR/currency formatting |
| **Authentication & Database** | Firebase Auth (`firebase_auth 7.0`, Google Sign-In), Cloud Firestore (`cloud_firestore 7.1`) | Email/password & native Google OAuth, real-time offline-capable listeners, atomic transactions & `WriteBatch` |
| **Local Security, Notifications & Storage** | `local_auth 3.0`, `flutter_local_notifications 23.0`, `timezone 0.11` (`latest_10y`), `shared_preferences 2.5` | Device App Lock (biometrics/pattern/PIN/password), 7-day inactivity timeout, offline 7 PM & weekly alarms, persistent inbox |
| **Serverless REST API** | Vercel Serverless Function (`api/index.js`, Node.js ESM) | API-key authenticated endpoints with CORS allowlisting, atomic transactions, and rate limiting |

---

## ✨ Core Functionalities

### 1. User Financial Experience (Mobile & Web)
- **Authentication & Onboarding**:
  - Email/Password sign-up & sign-in with strong password validation (8+ chars, uppercase, lowercase, digit, special character) and explicit User ID / password mismatch feedback.
  - Native **Google Sign-In** on Android (without external browser redirect) and OAuth popup on Web.
  - Guided multi-step onboarding (email verification, phone number with country code, profile/currency setup).
  - Real-time admin deactivation handling verified against Firestore server (prevents stale offline cache lockouts).
  - **7-Day Inactivity Auto-Logout**: Automatically signs out sessions left unused for **7 continuous days**, fires a `"Session Expired"` system/history notification, and displays a re-login notice banner on restart (active usage resets the 7-day timer).
  - **Optional Device App Lock**: Toggle inside **Accounts → App Lock** protecting app entry using device biometrics, pattern, PIN, or password (`local_auth`) on startup and when returning after **1 minute or more** away in background (`< 1 minute` app switching stays unlocked).
- **Dashboard & Financial Insights**:
  - Total net worth across all accounts plus current-month **Income**, **Expense**, **Category Spending Donut**, and **Monthly Summary Bar Chart** (excluding opening `"Initial Balance"` deposits from earned income stats).
  - Interactive popup sheets/modals with swipe-left/right month navigation (`DashboardDetailSheet`, `CategorySpendingSheet`, `MonthlySummarySheet`, `AccountDetailSheet`).
- **Multi-Account & Transfer Engine**:
  - Supports **Bank Account**, **Savings Account**, **Credit Card**, **Cash Wallet**, **Investment**, and **Other** account types.
  - Atomic Firestore **Single & Multi-Account Split Transfers** (Mobile `TransferSheet` & Web `TransferModal`), overdraft prevention, daily right-aligned account balance trend graphs, edit/delete (soft-delete to Trash), zero-balance deletion guard, and explicit delete confirmation across **all** delete & sign-out operations (`ConfirmDialog` / `ConfirmModal`).
- **Transactions & Unified Category Manager**:
  - Seamless horizontal month swipe navigation synchronized with the month header, search bar, type/account filters, custom date range picker, and monthly **Income vs. Expense Category Analysis** modal (`MonthAnalysisSheet` on Mobile).
  - **Single Unified & Editable Category List (Mobile & Web)**: Uses one unified category list everywhere (Income, Expense, Add/Edit modals) (`CategoryManagerDialog` / `CategoryField`). Adding or renaming any category automatically syncs the updated name across all matching active and trashed non-transfer Firestore transactions.
  - **Smooth Swipe Navigation (Mobile)**: Swipe left/right on the bottom navigation bar (`SwipeableBottomNavBar` with live sliding highlight pill) or center of **Dashboard** / **Accounts** to animate smoothly between screens; center swipes inside **Transactions** remain dedicated to month navigation while bottom-bar swiping still switches tabs, and tapping **Transactions** in the bottom bar smoothly returns any past/future month view to the present month.
  - **Popup Ergonomics (Mobile)**: Below-box anchored dropdown lists (`AnchoredDropdownField`) and edit bottom sheets (`SwipeDismissBottomSheet`) that open at 80% height and smoothly glide to 100% when typing starts.
  - Pull-to-refresh server sync across Dashboard, Transactions, and Accounts.
- **Notifications & Reminders**:
  - Persistent in-app notification sheet with severity filtering and tap-to-open quick transaction entry.
  - High-legibility enlarged Android status-bar `₹` notification icon (`drawable-*/ic_notification.png`), plus offline **Daily 7:00 PM reminder**, **Saturday 11:00 AM Low Balance alert** (`< ₹1,000`), **Saturday 9:00 PM Weekly Summary**, and **7-Day Session Expiry alert** with Android & iOS `UNUserNotificationCenter` support.
- **Humanized Typography, Adaptive Colors & Text Sizing (Mobile & Web)**:
  - Dual-font editorial hierarchy pairing **Plus Jakarta Sans** (headings & tabular currency figures) with **Inter** (body text, forms & dense lists).
  - Shared Light, Dark & System theme across Mobile **and** Web (User & Admin portals), responsive mobile bottom pill navigation + adaptive desktop navbar (`< md` / `>= md`), and responsive mobile card layouts across Admin Management (`AdminUsers`, `AdminDashboard`, `AdminTrash`, `AdminApiKeys`, `AdminSettings`).
  - Manual **Text Size** selector (`Compact 90%`, `Default 100%`, `Large 115%`, `Extra 130%`) inside **Accounts -> Appearance & Text Size** (Mobile & Web). Fresh installs and newly created accounts automatically initialize to **System** theme and **Default** font size upon first login/onboarding.
  - Priority-driven responsive top AppBar for small phones (`< 360dp`), keeping High Priority controls clean and legible.

### 2. Administrator Control Center (`/in-out-manager` & Mobile Admin Shield)
- **Database Telemetry & Quota Monitoring**: Aggregate `.count()` metrics across `users`, `accounts`, `transactions`, `trash`, and `apiKeys` with `24h` / `7d` / `30d` / custom timeframe views.
- **User Access Control**: Live user search/sorting, user balance/profile inspection, instant **Active / Disabled** toggling (primary root admin protected), and bulk trash/delete tools.
- **Trash Bin & Safe Recovery**: 30-day soft-delete archive with schema-validated restore (`restoreFromTrashItem` avoids double-counting bulk-trashed account balances), permanent delete, and chunked `WriteBatch` cleanup.
- **Admin Delegation**: Grant or revoke delegated administrator access by email, or transfer primary ownership.
- **API Key Manager**: Generate `iom_...` keys using cryptographically secure randomness (`Random.secure()` on Mobile, `crypto.getRandomValues()` on Web), toggle active status, set scopes (`read`, `write`, `admin`), and configure per-minute rate limits.

### 3. External REST API (`api/index.js`)
| Endpoint | Method | Required Scope | Description |
|---|---|---|---|
| `/api/verify` | `GET` | Any | Verifies API key validity, scopes, and rate-limit quota |
| `/api/transactions?userId={id}&limit=50` | `GET` | `read` / `admin` | Fetches latest transactions (clamped `1..100`) |
| `/api/transactions` | `POST` | `write` / `admin` | Atomically creates transaction (`runTransaction`) and updates balances |
| `/api/accounts?userId={id}` | `GET` | `read` / `admin` | Lists accounts and balances for a user |
| `/api/accounts` | `POST` | `write` / `admin` | Creates an account with sanitized name and bounded non-negative balance |
| `/api/summary?userId={id}` | `GET` | `read` / `admin` | Returns total balance, recent totals, and counts |

> **Serverless Production Note**: Because `firestore.rules` restricts `/apiKeys` and `/users/{userId}` to authenticated owners/admins, deploying `/api/*` in production with strict rules requires upgrading `api/index.js` to use `firebase-admin` with service account credentials (`FIREBASE_SERVICE_ACCOUNT`), and optionally restricting CORS origins via `ALLOWED_ORIGIN`.

---

## 🛡️ Security Architecture

- **Firestore Security Rules (`firestore.rules`)**:
  - Strict owner isolation (`isOwner(userId)`) and verified admin checks (`isVerifiedAdmin()` verifying `email_verified == true` and authorized admin membership) on `/users/{userId}` and subcollections (`accounts`, `transactions`, `trash`, `notifications`).
  - Field-level privilege-escalation lock preventing users from modifying `role`, `status`, `disabled`, or `statusUpdatedAt` on their own `/users/{uid}` profile.
  - Admin-only read/write on `/apiKeys` and global `/trash`, authenticated-only reads and admin-only writes on `/adminConfig`.
  - Schema enforcement on both `create` and `update` for transactions (`amount > 0 && amount <= 10000000`, `type in ['income', 'expense', 'transfer']`).
- **Hardened Admin Authentication**:
  - Requires real Firebase Auth credentials (Email/Password or verified Google Sign-In session) — no hardcoded bypass passwords, anonymous auth backdoors, or unsigned `localStorage` sessions.
  - Critical Danger Zone actions require password re-authentication or Google re-verification.
- **Anti-Spam, Session & Device Security**:
  - Optional **App Lock** (`AppLockProvider`, `SessionSecurityService`) via `FlutterFragmentActivity` + `USE_BIOMETRIC` (Android) / `NSFaceIDUsageDescription` (iOS) enforcing device biometrics or screen lock on cold launch and `>= 1 minute` away returns.
  - **7-Day Continuous Inactivity Auto-Logout** (`AuthProvider` + `NotificationService`) signing out stale inactive sessions cleanly and alerting the user.
  - 20 transactions / 30-minute sliding-window limiter with 1-hour cooldown (`SharedPreferences` on Mobile, `localStorage` on Web).
  - Non-corrupting XSS sanitization stripping `<script>`, HTML tags, `javascript:` URIs, and inline event handlers cleanly without mangling `&` or apostrophes into HTML entities.

---

## ⚡ Performance & App Size Optimizations

- **Mobile (Android Release APK)**:
  - Built per-ABI (`--target-platform android-arm64 --split-per-abi`) with Dart code obfuscation and split debug symbols (`--obfuscate --split-debug-info`).
  - Enabled R8 full mode (`android.enableR8.fullMode=true`), shrink resources (`isShrinkResources = true`), targeted consumer ProGuard rules (removed blanket `-keep` wildcards), explicit `res/raw/keep.xml` drawables, `localeFilters = ["en"]`, Java metadata excludes, and `useLegacyPackaging = true` native `.so` compression.
  - Removed unused `cupertino_icons` font (`~116 KB` saved) and switched timezone database to `latest_10y` (`~830 KB` smaller Dart TZ table source).
  - Eliminated O(G × N) per-scroll `DateFormat` allocations, cached `O(1)` account lookups in `BudgetProvider`, and guarded root notification callbacks.
- **Web Production Bundle (Vite 8 / Rolldown)**:
  - Explicit `manualChunks` (`react-vendor`, `firebase`, `recharts`, `framer-motion`, `lucide-react`, `date-fns`, `router`) so heavy chart libraries (`recharts` ~393 KB) are **never** preloaded on the initial login route.
  - Lazy-loaded pages (`Login`, `Navigation`, `Dashboard`, `Transactions`, `Accounts`, Admin routes) and Dashboard/Account modals (`React.lazy` + `Suspense`), reducing the main entry JS chunk to `~40 KB` (~14 KB gzip).

---

## 🚀 How to Run & Build Guide

### Prerequisites
- **Node.js** `>= 20` and **npm**
- **Flutter SDK** `>= 3.x` (Dart `^3.12.1`) + **Android Studio / SDK** (JDK 17)
- **macOS + Xcode 15+ + CocoaPods** (required only for compiling iOS builds)
- **Firebase CLI** (`npm i -g firebase-tools`) if deploying `firestore.rules`

### 1. Environment Configuration (Web)
1. Copy the example environment template and add your Firebase Web config:
   ```bash
   cp .env.example .env
   ```
2. Install dependencies and run the dev server:
   ```bash
   npm install
   npm run dev
   ```
3. Verify lint & production build:
   ```bash
   npm run lint
   npm run build
   ```

### 2. Deploy Firestore Security Rules
```bash
firebase deploy --only firestore:rules
```

### 3. Run & Build Mobile App (Android)
```bash
cd mobile_app
flutter pub get
flutter analyze
flutter test
```
Build the compact obfuscated ARM64 release APK and replace it in `output/apk/`:
```bash
flutter build apk --release --split-per-abi --target-platform android-arm64 --obfuscate --split-debug-info=build/app/outputs/symbols
cp build/app/outputs/flutter-apk/app-arm64-v8a-release.apk ../output/apk/In-Out.apk
```
> **Play Store Signing Note**: `mobile_app/android/app/build.gradle.kts` uses debug signing for local APK sideloading; configure a release keystore via `android/key.properties` before distributing on Google Play.

### 4. Build & Run on iOS (macOS + Xcode or GitHub Actions)

#### Option A: Cloud Build without a MacBook (Unsigned `.ipa` via GitHub Actions)
- A workflow is included at `.github/workflows/build-ios-ipa.yml` (`macos-latest`, Flutter `3.44.1`, CocoaPods static frameworks).
- Push to `main` (or trigger **Actions -> Build Unsigned iOS IPA -> Run workflow**) on GitHub, then open the green workflow run, scroll to **Artifacts**, download **`In-Out-iOS-Unsigned-IPA`**, and unzip it to get **`In-Out-unsigned.ipa`**.
- **Enable Google Sign-In on iOS**:
  1. In **Firebase Console -> Authentication -> Sign-in method**, ensure **Google** is enabled.
  2. In **Firebase Console -> Project Settings -> Add app -> Apple (iOS)**, register Bundle ID `com.inout.budgetmanager.mobileApp` and download **`GoogleService-Info.plist`**.
  3. Encode it to Base64 in PowerShell: `[Convert]::ToBase64String([IO.File]::ReadAllBytes("$HOME\Downloads\GoogleService-Info.plist")) | Set-Clipboard`
  4. Add GitHub repository secret **`GOOGLE_SERVICE_INFO_PLIST_BASE64`** (**Settings -> Secrets and variables -> Actions**) and re-run **Build Unsigned iOS IPA**.
- Because Apple restricts direct `.ipa` sideloading, install `In-Out-unsigned.ipa` from a Windows/Mac PC via **Sideloadly** (keep the original Bundle ID; free Apple ID re-signs every 7 days).

#### Option B: Local Build on macOS + Xcode
1. Download `GoogleService-Info.plist` from **Firebase Console -> Project Settings -> iOS App** (`com.inout.budgetmanager.mobileApp`) and add it to `mobile_app/ios/Runner/Runner.xcodeproj` via Xcode (`Copy items if needed`).
2. For Google Sign-In on iOS, copy `REVERSED_CLIENT_ID` from `GoogleService-Info.plist` into `mobile_app/ios/Runner/Info.plist` under `CFBundleURLTypes -> CFBundleURLSchemes`.
3. Install CocoaPods & run (requires iOS `15.0+` — already configured in `ios/Podfile` and `Runner.xcodeproj`):
   ```bash
   cd mobile_app
   flutter clean
   flutter pub get
   cd ios && pod install --repo-update && cd ..
   flutter run -d ios
   ```

---

## 📂 Project Structure

```text
in-out-budget-manager/
├── .github/workflows/           # GitHub Actions macOS unsigned .ipa CI workflow
├── api/index.js                 # Vercel Serverless REST API gateway
├── firestore.rules              # Locked-down owner/admin Firestore rules
├── vite.config.js               # Vite 8 Rolldown manual chunk configuration
├── src/                         # React 19 Web Application (User + Admin Portal)
├── mobile_app/
│   ├── lib/                     # Flutter 3.x (Android & iOS) source code
│   ├── android/                 # Android Gradle (R8 full mode, ABI splits, KEEP rules)
│   ├── ios/                     # iOS Runner (Podfile 15.0+, AppDelegate UNUserNotificationCenter, branded icons)
│   └── test/                    # Flutter unit & widget regression tests
└── output/apk/                  # Ready-to-install ARM64 release APK (In-Out.apk)
```
