# Store Management Application

A Flutter mobile application for managing products, customers, shopping carts, invoices, favorites, and tasks. The application integrates the DummyJSON REST API with account-scoped local storage and provides an Arabic and English interface.

## Download

[Download Android APK — v1.0.0](https://github.com/aboudwork7/store-management-app/releases/tag/v1.0.0)

## Features

- **Authentication:** login, logout, session restoration, secure token storage, and automatic access-token refresh.
- **Dashboard:** summary statistics for products, users, carts and tasks, with category distribution and low-stock information.
- **Products:** browse, search, filter by category, sort, view details, and manage local product changes.
- **Users:** browse, search, filter, sort and manage customer records.
- **Favorites:** save and remove favorite products, isolated by authenticated account.
- **Carts:** browse remote carts, create local cart drafts, select customers and products, adjust quantities, apply fixed or percentage discounts, and validate stock and totals.
- **Invoices:** create an invoice from a saved cart, view invoice details, approve or cancel invoices, filter invoice records, and prevent duplicate invoice creation for the same cart.
- **Tasks:** browse, search, filter, create, edit, delete and update completion status.
- **Settings:** Arabic and English localization, RTL/LTR layouts, light/dark/system themes, and adjustable text size.
- **Visual identity:** custom Android launcher icon, native Android splash screen, in-app splash screen, and login background.

## Screenshots

| Login | Dashboard | Products |
| :---: | :---: | :---: |
| <img src="docs/screenshots/login.png.jpg" alt="Login screen" width="230" /> | <img src="docs/screenshots/dashboard.png.jpg" alt="Dashboard screen" width="230" /> | <img src="docs/screenshots/products.png.jpg" alt="Products screen" width="230" /> |

| Users | Favorites | Cart Editor |
| :---: | :---: | :---: |
| <img src="docs/screenshots/users.png.jpg" alt="Users screen" width="230" /> | <img src="docs/screenshots/favorites.png.jpg" alt="Favorites screen" width="230" /> | <img src="docs/screenshots/cart_editor.png.jpg" alt="Cart editor screen" width="230" /> |

| Invoice | Tasks | Settings |
| :---: | :---: | :---: |
| <img src="docs/screenshots/invoice.png.jpg" alt="Invoice details screen" width="230" /> | <img src="docs/screenshots/todos.png.jpg" alt="Tasks screen" width="230" /> | <img src="docs/screenshots/settings.png.jpg" alt="Settings screen" width="230" /> |

### Dark Mode

<img src="docs/screenshots/dark_mode.png.jpg" alt="Application in dark mode" width="230" />

## Technology Stack

| Technology | Purpose |
| --- | --- |
| Flutter / Dart | Application development |
| flutter_bloc / Cubit | State management |
| equatable | State and model equality |
| Dio | HTTP networking, cancellation and authentication interception |
| SQLite / sqflite | Local database and account-scoped data |
| flutter_secure_storage | Secure authentication token storage |
| shared_preferences | User preferences |
| flutter_localizations + intl | Localization and number formatting |
| flutter_test / bloc_test / mocktail | Automated testing |
| sqflite_common_ffi | Local database testing |
| integration_test | Application integration testing |
| flutter_launcher_icons / flutter_native_splash | Android branding assets |

## Architecture

The application follows a feature-first structure with separated responsibilities. Features are organized into data and presentation layers, with domain logic where needed (for example, cart calculations and validation, and invoice generation).

```text
lib/
â”œâ”€â”€ app/             # Application setup, dependency providers, routing and themes
â”œâ”€â”€ core/            # Networking, storage, database, errors and shared constants
â”œâ”€â”€ features/        # Auth, dashboard, products, users, favorites, carts,
â”‚                    # invoices, todos and settings
â””â”€â”€ l10n/            # Arabic and English localization
assets/images/       # Application branding and background images
docs/screenshots/    # Application screenshots for documentation
test/                # Unit, Cubit, database and widget tests
integration_test/    # End-to-end application tests
android/             # Android platform configuration
```

This is a high-level structure; individual feature directories contain their relevant models, data sources, repositories, DAOs, Cubits, states, screens and widgets as appropriate.

## Data and API

The application uses the DummyJSON demonstration API:

```text
https://dummyjson.com
```

Remote data is fetched through repositories and Dio data sources. Local records, modifications, favorites, cart drafts and invoices are stored on the device in SQLite, scoped to the authenticated account. Settings are stored locally and authentication tokens are stored securely.

Because this is a demo API integration, local modifications are not equivalent to persistent changes on a production backend. An internet connection is required for authentication and operations that fetch remote data. Locally stored data may be available when a remote request fails, depending on the feature.

## Getting Started

### Requirements

- Flutter SDK 3.44.4 (the version used for the Android release build)
- Dart SDK 3.12.2 or a compatible version meeting `pubspec.yaml`
- Android SDK and a compatible Java/Gradle environment
- An Android device or emulator

From the project root, run:

```sh
flutter pub get
flutter analyze
flutter devices
flutter run
```

Sign in using a valid DummyJSON demo account. Do not use real customer or sensitive business data with the demonstration API.

## Testing

Run all tests:

```sh
flutter test
```

Generate line coverage:

```sh
flutter test --coverage
```

Coverage output is available at `coverage/lcov.info`. The development test runs included unit, repository, DAO, Cubit, widget, and integration tests. Android integration scenarios included authentication, navigation, preferences, account isolation, cart editing, and the invoice lifecycle. Earlier development coverage was 39.27%; rerun coverage to obtain the current value after UI changes.

To run the integration tests on a connected Android device or emulator, first check the device identifier with `flutter devices`, then run:

```sh
flutter test integration_test -d DEVICE_ID
```

Replace `DEVICE_ID` with the identifier from the device list.

## Application Branding

The branding assets are located in `assets/images/`:

- `app_icon.png`
- `splash.png`
- `login_background.png`
- `native_splash_logo.png`

Launcher icon configuration is in `pubspec.yaml`; native splash configuration is in `flutter_native_splash.yaml`.

Regenerate Android branding after changing the source images:

```sh
dart run flutter_launcher_icons
dart run flutter_native_splash:create
```

## Android Release Build

```sh
flutter pub get
flutter analyze
flutter build apk --release
```

The generated APK is available at:

```text
build/app/outputs/flutter-apk/app-release.apk
```

Install the APK on an Android device to test the production-mode interface. Verify production signing and distribution requirements separately before publishing to an app store.

## Project Status

The Android release build completed successfully during development. The final application was launched on a physical device, and the custom application icon and images were confirmed visible. Static analysis and the automated tests were reported successful during development. The current exact coverage and test counts should be regenerated for a final submission report if required.


