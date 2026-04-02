# GEMINI.md - Time Tracker Project

## Project Overview
**time_tracker** is a Flutter-based mobile application designed for monitoring work hours and break durations. It provides a clean, reactive UI for starting, pausing, and resuming activities, with persistent storage and data visualization.

- **Primary Language**: Dart
- **Framework**: Flutter (Material 3)
- **State Management**: `flutter_riverpod` (v3+)
- **Database**: `drift` (SQLite) with code generation.
- **Charts**: `fl_chart` for statistics.

## Project Structure
- `lib/`: Main source code directory.
  - `main.dart`: Application entry point, global theme configuration (green-themed palette), and `ProviderScope` initialization.
  - `database/`: Persistence layer.
    - `database.dart`: Drift database definition, tables (`TimeEntries`), and queries.
    - `database.g.dart`: Generated database code.
  - `providers/`: State management and business logic.
    - `timer_provider.dart`: Contains `TimerNotifier` which manages the active timer state, calculates totals, and interacts with the database.
  - `screens/`: UI Layer.
    - `home_screen.dart`: Main dashboard for starting/stopping work and breaks.
    - `stats_screen.dart`: Visual representation of tracked time using charts.
- `test/`: Unit and widget tests.
- `assets/`: Icons and static assets.

## Building and Running

### Prerequisites
- Flutter SDK installed and configured.
- Android/iOS/Desktop environment setup.

### Key Commands
- **Install Dependencies**:
  ```bash
  flutter pub get
  ```
- **Code Generation (Drift)**:
  Run this after modifying `database.dart` or when setting up for the first time.
  ```bash
  dart run build_runner build --delete-conflicting-outputs
  ```
- **Run Application**:
  ```bash
  flutter run
  ```
- **Run Tests**:
  ```bash
  flutter test
  ```

## Development Conventions

### Architecture & State Management
- **Riverpod**: Use `NotifierProvider` for complex state logic (like `timerProvider`). Prefer `ref.watch` in build methods and `ref.read` in callbacks.
- **Drift**: Schema changes must be followed by a `build_runner` execution. Use `Value` for nullable fields and `Companion` classes for inserts/updates.

### Styling
- The app uses a custom green color palette defined in `lib/main.dart`.
- Adhere to Material 3 design principles.
- Use `Theme.of(context).colorScheme` for consistent styling.

### Testing
- Unit tests should focus on business logic in `lib/providers/`.
- Ensure `build_runner` is up to date before running tests that depend on generated code.

### Linting
- The project follows `package:flutter_lints/flutter.yaml`.
- Run `flutter analyze` to check for issues.
