<div align="center">

<img src="assets/logo.png" alt="inClass Logo" width="108" />

# inClass — Flutter Mobile Client

**Biometric Classroom Attendance • Geofenced Check-In • Koko AI Copilot • Soft Glass UI**

</div>

This directory contains the Flutter mobile application for **inClass** (built around the *Soft Glass Daydream* design tokens in [`DESIGN.md`](DESIGN.md)), supporting both **Student** and **Faculty** portals.

> For the complete full-stack documentation (InsightFace + FastAPI ML backend, n8n automation workflows, and MongoDB Atlas schema), see the [root README](../../README.md).

---

## App Highlights

- **Student Portal**:
  - College email ID login with hardware **Device Binding** verification
  - 3-Phase registration: **Supabase 6-digit Email OTP** → **3-angle (Front/Left/Right) live face capture** → n8n/FastAPI embedding verification
  - Class-filtered geofenced session discovery (`100m` default radius), biometric attendance marking, duplicate check-in lock, and attendance history filters (`All`, `Present`, `Absent`)
- **Faculty Portal**:
  - Official email ID login & onboarding with canonical department dropdown and MongoDB multi-subject selection
  - 24-hour geofenced session scheduler with automatic `upcoming` / `active` / `expired` status synchronization
  - Real-time Live Session Monitor, Student Directory with multi-filter support, individual student drill-downs, and Attendance & Defaulters Reports
- **Koko AI Assistant**:
  - Role-aware in-app AI copilot connected to the n8n LangChain + Groq agent (`chat_<userId>` memory)
- **Supabase Profile Avatars**:
  - `512x512` WebP/JPEG compression, immutable `avatars` bucket history (`{role}/{userId}/avatar_{utcTimestampMs}.{ext}`), pure-Dart memory/disk image caching, and **Previous Photos** archive

---

## Quick Start

```bash
# 1. Configure environment variables
cp .env.example .env

# 2. Fetch dependencies
flutter pub get

# 3. Run widget & unit tests
flutter test --no-pub

# 4. Run on device or emulator
flutter run
```

## Key Directories

- [`lib/config/`](lib/config/) — `AppConfig` (`inClass`, `Koko`, canonical `departments`), `AppTheme`, `EnvConfig`, `DateTimeUtils` (IST conversion)
- [`lib/providers/`](lib/providers/) — `AuthProvider`, `AttendanceProvider`, `AiChatProvider`, `ThemeProvider`
- [`lib/services/`](lib/services/) — `MongoDbService`, `ApiService`, `EmailOtpService`, `ProfileImageService`, `FaceRecognitionService`, `LocationService`, `DeviceBindingService`, `StorageService`
- [`lib/screens/`](lib/screens/) — Auth, Registration, Student, Faculty, and Shared screens
- [`lib/widgets/`](lib/widgets/) — `FloatingBottomNavBar` (Liquid Glass capsule), `ProfileAvatarWidget`, `EmailOtpField`, charts, and animations
- [`test/`](test/) — Unit & widget test suites (`branding_and_email_login_test.dart`, `email_otp_verification_test.dart`, `profile_image_service_test.dart`)
