# meU (Love Battle / AMOR) - Project Documentation

## Project Overview
**meU** (also referred to as **Love Battle** or **AMOR**) is a high-performance, production-ready Flutter dating application designed for global scalability. The app features a rich set of dating functionalities including swipe-based discovery, real-time chat, soulmate matching algorithms, and integrated music features.

### Core Technologies
- **Frontend:** Flutter (Dart)
- **Backend:** 
  - **Firebase:** Primary backend (Authentication, Firestore, Cloud Storage, Cloud Functions).
  - **Supabase:** Used for specific real-time or auxiliary features.
- **Monetization:** RevenueCat (`purchases_flutter`) for subscription management.
- **AI/ML:** Google ML Kit for face detection and verification.
- **Audio:** `just_audio` for global music autoplay and profile music.

### Architecture
The project follows a feature-based clean architecture:
- `lib/features/`: Contains feature-specific logic (UI, models, services).
- `lib/core/`: Global configurations, constants, theme, and state management.
- `lib/shared/`: Reusable widgets and cross-cutting services (Auth, User, Presence, etc.).
- `lib/screens/`: High-level shell screens and navigation entry points.

## Building and Running

### Prerequisites
- Flutter SDK (>= 3.10.0)
- Firebase CLI
- Node.js (for Cloud Functions)

### Development Commands
- **Run the app:** `flutter run`
- **Run tests:** `flutter test`
- **Build Android:** `flutter build apk`
- **Build iOS:** `flutter build ios`
- **Deploy Firebase Rules/Indexes:** `firebase deploy --only firestore`
- **Deploy Cloud Functions:** `cd functions && npm run deploy`
- **Run Firebase Emulators:** `firebase emulators:start`

## Development Conventions

### 1. Data Modeling & Field Standardization
To ensure consistency across the global database, always use the following standardized fields:
- Use `branch` instead of `course`.
- Use `bio` instead of `about`.
- Use `photoUrls` (List<String>) as the primary source for profile photos.
- Legacy fields are maintained in `documentToProfile()` for backward compatibility but should not be used for new writes.

### 2. Service Layer
- **Factory Pattern:** Standardize services using the factory pattern for singletons.
- **Helper Methods:** Extract repetitive logic (like query building or flag initialization) into private helper methods within services.
- **Query Optimization:** Minimize Firestore reads. Avoid duplicate queries in the same execution path.

### 3. State Management
- The project primarily uses `Provider` and `ChangeNotifier`.
- Global state should reside in `lib/core/state/`.

### 4. UI & Performance
- **Heavy Widgets:** Large widgets (like `swipe_engine.dart` or `home_screen.dart`) should be refactored into smaller, specialized components where possible.
- **Debug Logging:** Wrap all `debugPrint` statements in `if (kDebugMode)` checks to prevent noise in production.
- **Caching:** Use `CachedNetworkImage` for network images and implement TTL-based caching for expensive compatibility calculations.

### 5. Code Quality
- Follow standard Flutter lints (`flutter_lints`).
- Ensure all new features include appropriate error handling and logging (non-silent fail-safes).
- Maintain "Production-ready" terminology; avoid "Phase-1/2" comments in new code.

## Key Files
- `lib/main.dart`: App entry point with complex auth/routing logic.
- `lib/shared/services/user_service.dart`: Centralized user data management.
- `lib/shared/services/recommendation_service.dart`: Core discovery/matching logic.
- `lib/shared/widgets/swipe_engine.dart`: The main swipe UI and logic handler.
- `ARCHITECTURE_AUDIT_REPORT.md`: Comprehensive audit of the codebase state.
- `CLEANUP_REPORT.md`: Documentation of recent refactoring and optimizations.
