# Coiny

**A Little World of Money & Learning**

An accessible, offline-first educational application for children, designed to teach money management through interactive learning and inclusive experiences.

## Current Milestone: Task 01 — Cross-Platform Base Application

- Single Flutter codebase targeting **Android smartphones**, **Android tablets**, and **Windows desktop**.
- **Material 3** design system with soft, child-friendly colors, rounded components, clear typography, and large touch targets.
- **Welcome Screen** with Coiny branding, tagline, prominent **Student** entry, secondary **Teacher** entry, **English / Tamil** language selector, and **Accessibility** settings shortcut.
- **Navigation** using Flutter's built-in `Navigator` across Welcome, Student Placeholder, Teacher Placeholder, and Accessibility Settings screens.
- **Accessibility Foundation** supporting live text scaling (100%–150% via discrete buttons), high-contrast mode, reduced motion, audio feedback preference, Flutter `Semantics`, keyboard navigation, and extensible hooks for future assistive input devices (single-switch scanning, eye-pointer, AAC symbols).

## Running Locally

### Prerequisites
- Flutter SDK (`3.50+`)
- Android SDK (for Android builds/emulators)
- Visual Studio with the **Desktop development with C++** workload (for Windows desktop builds)

### Common Commands

```bash
flutter pub get
flutter analyze
flutter test
```

### Run on Windows

```bash
flutter run -d windows
```

### Run on Android

```bash
flutter run -d android
# or build a debug APK:
flutter build apk --debug
```

## Backend (Authentication & Authorisation Foundation)

The Python + FastAPI + PostgreSQL backend lives in [`backend/`](backend/README.md). See [`backend/README.md`](backend/README.md) for environment setup, Alembic database migrations, authentication methods, RBAC design, and running the automated test suite.

