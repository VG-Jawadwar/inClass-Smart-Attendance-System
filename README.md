<div align="center">

<img src="Attendence%20System/ai_attendence/assets/logo.png" alt="inClass Logo" width="120" style="border-radius: 24px;" />

# inClass — Smart Biometric & Geofenced Attendance Platform

**Facial Recognition (InsightFace) • Geofenced Classroom Verification • Device Binding • n8n Automation • Koko AI Copilot**

[![Flutter](https://img.shields.io/badge/Flutter-3.x-02569B?style=for-the-badge&logo=flutter&logoColor=white)](https://flutter.dev/)
[![FastAPI](https://img.shields.io/badge/FastAPI-Python%203.8%2B-009688?style=for-the-badge&logo=fastapi&logoColor=white)](https://fastapi.tiangolo.com/)
[![InsightFace](https://img.shields.io/badge/InsightFace-buffalo__l%20512D-6366F1?style=for-the-badge)](https://github.com/deepinsight/insightface)
[![MongoDB](https://img.shields.io/badge/MongoDB-Atlas-47A248?style=for-the-badge&logo=mongodb&logoColor=white)](https://www.mongodb.com/)
[![Supabase](https://img.shields.io/badge/Supabase-OTP%20%26%20Storage-3ECF8E?style=for-the-badge&logo=supabase&logoColor=white)](https://supabase.com/)
[![n8n](https://img.shields.io/badge/n8n-Workflow%20Automation-EA4B71?style=for-the-badge&logo=n8n&logoColor=white)](https://n8n.io/)

[Architecture](#-system-architecture) •
[Features](#-key-features) •
[Tech Stack](#-tech-stack) •
[Project Structure](#-project-structure) •
[Setup Guide](#-setup--installation) •
[API & Webhooks](#-api--webhook-contracts)

</div>

---

## Overview

**inClass** is an end-to-end, role-based academic attendance platform combining a cross-platform **Flutter** mobile application (**Soft Glass Daydream** UI), an **InsightFace (`buffalo_l`) + FastAPI** deep-learning biometric service, **n8n** workflow orchestration, **MongoDB Atlas** persistence, and **Supabase** authentication & media storage.

It eliminates proxy attendance through **three independent verification layers**:
1. **3-Angle Facial Biometrics**: Captures Front, Left, and Right angles during registration, converts faces into 512-D embeddings via InsightFace `buffalo_l`, and applies continuous embedding updates on high-confidence matches.
2. **Dynamic Classroom Geofencing**: Faculty capture live classroom GPS coordinates and configure radius (default `100m`); student devices must verify proximity at check-in.
3. **Hardware Device Binding**: Binds each student account to a unique device identifier (`DEV-...`) to block multi-account / proxy check-ins from another handset.

Alongside core attendance workflows, the built-in **Koko** AI assistant (powered by n8n LangChain + Groq + MongoDB read tools) answers student and faculty questions in natural language.

---

## System Architecture

```mermaid
flowchart LR
    subgraph App["inClass Mobile App (Flutter)"]
        STU["Student Portal\n(Email Login, 3-Angle Face Reg,\nGPS + Camera Check-in, History)"]
        FAC["Faculty Portal\n(Email Login, Create Geofenced Session,\nLive Monitor, Directory, Reports)"]
        KOKO["Koko AI Chat\n(Student & Faculty Copilot)"]
    end

    subgraph Supa["Supabase"]
        OTP["Email 6-Digit OTP Auth"]
        STG["Storage Bucket: avatars\n(Immutable WebP/JPEG History)"]
    end

    subgraph N8N["n8n Automation Server (:5678)"]
        WREG["/webhook-test/register"]
        WATT["/webhook-test/attendance_updated"]
        WCHAT["/webhook-test/ai_chat"]
        WCRON["Monthly Report Scheduler\n(Google Sheets + Drive .xlsx + Gmail)"]
    end

    subgraph ML["Python FastAPI + InsightFace (:8000)"]
        API["app.py\nPOST /register | POST /recognize"]
        INF["InsightFace buffalo_l\n+ Cosine Similarity (.npy)\n+ SQLite Embeddings Index"]
    end

    subgraph DB["MongoDB Atlas (attendance_db)"]
        COL["students | faculty |\nattendance_sessions |\nattendance_records | subjects"]
    end

    STU -->|Email OTP| OTP
    FAC -->|Email OTP| OTP
    STU -->|Upload & Archive| STG
    FAC -->|Upload & Archive| STG

    STU -->|Register Face Photos| WREG --> API --> INF
    STU -->|Mark Attendance| WATT --> API
    WATT -->|Verify Success & Insert Record| COL
    KOKO -->|Scoped Chat Query| WCHAT -->|Groq LLM + Memory + Tools| COL
    WCRON -->|Aggregate Monthly Data| COL

    STU <-->|Direct Read/Sync| COL
    FAC <-->|Sessions, Roster & Reports| COL
```

---

## Key Features

### Student Experience
- **Verified Onboarding (3-Phase Flow)**:
  - Phase 1: Profile details + **real-time 6-digit Supabase Email OTP verification** (with 60s resend cooldown and locked verified email).
  - Phase 2: Guided **3-angle facial capture** (Front, Left, Right) with live overlay alignment feedback.
  - Phase 3: Automatic hardware **Device ID binding** + n8n/FastAPI embedding validation before persisting to MongoDB.
- **Email-Only Sign In**: Authenticates students by college email ID and password, enforcing bound-device verification.
- **Live Geofenced Sessions**: Displays only sessions matching the student's **Branch, Year, and Division** (`upcoming` / `active` / `expired` in IST), validates 100m GPS proximity, runs InsightFace check-in, and disables re-marking once recorded.
- **Attendance Analytics & History**: Filterable records (`All`, `Present`, `Absent`) with subject-wise attendance breakdowns.
- **Koko AI Buddy**: Role-scoped assistant answering eligibility, session, and attendance queries.
- **Profile Avatars & Archive**: Client-side WebP/JPEG compression (`512x512`), immutable Supabase uploads, and **Previous Photos** gallery with full-screen preview.

### Faculty Experience
- **Instructor Onboarding**: Email OTP verification, canonical department dropdown selection, and multi-subject assignment fetched directly from MongoDB `subjects`.
- **24-Hour Geofenced Session Scheduler**: Supports cross-department classes, full AM/PM 24-hour time slots, live classroom GPS capture, configurable radius, and automated status transitions (`upcoming` → `active` → `expired`).
- **Live Session Monitor**: Real-time class-matched roster (`Present` vs `Absent` counts) with dropdown switching across sessions.
- **Student Directory & Drill-Down**: Live search and multi-criteria filtering (Year, Division, Department, Active Status, Subject) with individual student analytics.
- **Attendance Reports & Defaulters**: Filter by Subject, Department, Year, Division, and a Defaulters (`< 75%`) toggle.
- **Automated Monthly Excel Reports (n8n)**: Scheduled monthly pipeline generating a multi-tab Google Sheet (Defaulters + per-subject sheets), exporting `.xlsx`, and emailing it to faculty via Gmail.

---

## Tech Stack

| Layer | Technologies |
| :--- | :--- |
| **Mobile Client** | Flutter (`provider`, `mongo_dart`, `supabase_flutter`, `flutter_dotenv`, `geolocator`, `image_picker`, `flutter_image_compress`, `google_fonts`, `http`, `intl`, `shared_preferences`, `uuid`) |
| **ML & Vision API** | Python, FastAPI, Uvicorn, InsightFace (`buffalo_l` 512-D embeddings), ONNX Runtime, OpenCV, NumPy, scikit-learn (`cosine_similarity`), SQLAlchemy, SQLite |
| **Workflow Automation** | n8n (Webhooks, LangChain AI Agent with Groq Chat Model & MongoDB Chat Memory, Google Sheets, Google Drive, Gmail) |
| **Primary Database** | MongoDB Atlas (`attendance_db`: `students`, `faculty`, `attendance_sessions`, `attendance_records`, `subjects`) |
| **Auth & Object Storage** | Supabase Auth (6-digit Email OTP) & Supabase Storage (`avatars` bucket with immutable `Cache-Control: 31536000`) |

---

## Project Structure

```text
FaceRecognition Using InsightFace/
├── app.py                                              # FastAPI server (/ , /register, /recognize)
├── register.py                                         # Multi-image face detection, 15% crop & .npy embedding append
├── recognize.py                                        # Single-face recognition + continuous embedding update (>= 0.63)
├── similarity.py                                       # Cosine similarity matching against stored student embeddings
├── attendance.py                                       # Local SQLite attendance logging helper
├── database.py                                         # SQLAlchemy engine & session setup (sqlite:///database.db)
├── models.py                                           # SQLAlchemy Student & Attendance ORM models
├── init_db.py                                          # Initializes local SQLite schema
├── evaluate.py                                         # Offline biometric evaluation (R², MAE, MSE, Accuracy, F1)
├── req.txt                                             # Python ML & FastAPI dependencies
├── inClass_AI Attendence System_n8n_Automation_Workflow_Json.json
├── inClass_AI Attendence System_n8n_Automation_Workflow_Screenshot_1.png
├── inClass_AI Attendence System_n8n_Automation_Workflow_Screenshot_2.png
│
└── Attendence System/ai_attendence/                    # Flutter mobile app (inClass)
    ├── .env.example                                    # Required runtime environment variables template
    ├── pubspec.yaml                                    # Flutter dependencies & registered assets
    ├── DESIGN.md                                       # Soft Glass Daydream UI design specification
    ├── android/                                        # Android manifest, Gradle & full-bleed adaptive icons
    ├── lib/
    │   ├── main.dart                                   # Entry point (.env, Supabase, MongoDB, Device ID init)
    │   ├── config/                                     # AppConfig (inClass, Koko, departments), AppTheme, DateTimeUtils, EnvConfig
    │   ├── models/                                     # UserModel, AttendanceSessionModel, AttendanceRecordModel, SubjectModel, ChatMessageModel
    │   ├── providers/                                  # AuthProvider, AttendanceProvider, AiChatProvider, ThemeProvider
    │   ├── services/                                   # ApiService, MongoDbService, EmailOtpService, ProfileImageService, FaceRecognitionService, LocationService, DeviceBindingService, StorageService
    │   ├── screens/
    │   │   ├── auth/                                   # Splash, Welcome, Terms, Role Selector, Student & Faculty Email Login
    │   │   ├── registration/                           # 3-Phase Student Registration, Face Capture, Device Binding, Faculty Registration, Success
    │   │   ├── student/                                # Student Dashboard, Mark Attendance, Camera, Result, History
    │   │   ├── faculty/                                # Faculty Dashboard, Create Session, Schedule Review, Live Monitor, Directory, Student Details, Reports
    │   │   └── shared/                                 # Koko AI Assistant, Profile & Previous Photos, About inClass
    │   └── widgets/                                    # Liquid Glass Bottom Nav Bar, ProfileAvatarWidget, EmailOtpField, Charts, Animations
    └── test/                                           # Widget & unit tests (OTP, Avatar cache/upload, Email login, Koko UI)
```

---

## Biometric Pipeline & n8n Workflow

<details>
<summary><strong>Click to view the n8n Automation Workflow Screenshots</strong></summary>

<br />

![n8n Workflow Overview](inClass_AI%20Attendence%20System_n8n_Automation_Workflow_Screenshot_1.png)

![n8n Workflow Nodes Detail](inClass_AI%20Attendence%20System_n8n_Automation_Workflow_Screenshot_2.png)

</details>

### How Face Verification Works (`register.py` & `recognize.py`)
- **Face Detection & Alignment**: Uses InsightFace `FaceAnalysis(name="buffalo_l")` (`ctx_id=0`). Images with `0` faces or `> 1` face are rejected to prevent group-photo spoofing.
- **Face Cropping**: Extracts bounding boxes with a `15%` spatial margin via OpenCV before saving cropped inspection frames.
- **Similarity Matching**: Computes cosine similarity between the incoming 512-D embedding and stored per-student NumPy embedding matrices (`embeddings/{roll_no}.npy`).
- **Recognition Threshold & Continuous Learning**:
  - **Acceptance threshold**: `0.48`
  - **Adaptive update threshold**: `>= 0.63` automatically appends the new embedding (up to `max_embeddings = 15`) so the model adapts smoothly to lighting and appearance changes over time.

---

## API & Webhook Contracts

<details>
<summary><strong>FastAPI Endpoints (<code>app.py</code>) & n8n Webhooks</strong></summary>

### 1. FastAPI Backend (`http://localhost:8000`)
| Endpoint | Method | Parameters | Behavior |
| :--- | :--- | :--- | :--- |
| `/` | `GET` | — | Health check returning JSON status |
| `/register` | `POST` | `name`, `roll_no`, `files: List[UploadFile]` | Validates single faces, builds `embeddings/{roll_no}.npy`, returns `200` or `400 {"error": ...}` |
| `/recognize` | `POST` | `file: UploadFile` | Matches face (`>= 0.48`), updates high-confidence embeddings (`>= 0.63`), returns `success`, `faceConfidence`, `status`, `date`, `time`, `timestamp` |

### 2. n8n Webhooks (`http://localhost:5678`)
| Webhook Env Key | Default Path | Purpose |
| :--- | :--- | :--- |
| `N8N_FACE_REGISTER_WEBHOOK` | `/webhook-test/register` | Relays multi-angle registration images to FastAPI `/register` and awaits ML validation result |
| `N8N_FACE_RECOGNIZE_WEBHOOK` | `/webhook-test/attendance_updated` | Calls FastAPI `/recognize`, merges session/GPS/device payload, inserts `_id: "<studentId>_<sessionId>"` into `attendance_records` on success |
| `N8N_AI_CHAT_WEBHOOK` | `/webhook-test/ai_chat` | Sends `{message, userId, role, chatSessionId}` to Groq LangChain Agent with MongoDB tools & memory |

</details>

<details>
<summary><strong>MongoDB Collections (<code>attendance_db</code>)</strong></summary>

| Collection | Key Fields |
| :--- | :--- |
| `students` | `_id`, `name`, `email`, `Password`, `mobile`, `rollNumber`, `course`, `year`, `division`, `department`, `isFaceRegistered`, `isDeviceBound`, `deviceId`, `role`, `isActive`, `createdAt`, `updatedAt` |
| `faculty` | `_id`, `facultyId`, `name`, `email`, `mobile`, `role`, `department`, `designation`, `subjectIds[]`, `isActive`, `password` |
| `attendance_sessions` | `_id`, `sessionId`, `facultyId`, `facultyName`, `subject`, `subjectId`, `branch`, `year`, `division`, `room`, `startTime`, `endTime`, `status`, `latitude`, `longitude`, `locationAccuracy`, `locationCapturedAt`, `allowedRadiusMeters` |
| `attendance_records` | `_id` (`<studentId>_<sessionId>`), `sessionId`, `studentId`, `studentName`, `rollNumber`, `subject`, `subjectId`, `room`, `timestamp`, `status`, `confidenceScore`, `faceConfidence`, `latitude`, `longitude`, `distanceMeters`, `locationVerified`, `deviceVerified` |
| `subjects` | `_id`, `subjectCode`, `subjectName`, `department`, `year`, `semester`, `isActive` |

</details>

---

## Setup & Installation

### 1. Python ML & FastAPI Backend
> Requires Python 3.8+ (and C++ Build Tools / ONNX Runtime compatible environment).

```bash
# From repository root: D:\FaceRecognition Using InsightFace
python -m venv venv

# Activate virtual environment
# Windows:
venv\Scripts\activate
# macOS / Linux:
source venv/bin/activate

# Install ML & API dependencies (+ scikit-learn for similarity/evaluation)
pip install -r req.txt
pip install scikit-learn

# Initialize local SQLite embedding index
python init_db.py

# Start the FastAPI server
uvicorn app:app --host 0.0.0.0 --port 8000 --reload
```

To run offline biometric accuracy metrics (after registering students):
```bash
python evaluate.py
```

### 2. n8n Automation Setup
1. Start n8n locally (`npx n8n` or desktop/Docker on port `5678`).
2. Import [`inClass_AI Attendence System_n8n_Automation_Workflow_Json.json`](inClass_AI%20Attendence%20System_n8n_Automation_Workflow_Json.json).
3. Configure credentials inside n8n for:
   - **MongoDB Atlas** (`attendance_db`)
   - **Groq Chat Model** (for Koko AI Agent)
   - **Google Sheets / Google Drive / Gmail** (for monthly defaulter reports)
4. Activate or listen on the webhook endpoints (`register`, `attendance_updated`, `ai_chat`).

### 3. Supabase Setup
1. Create a Supabase project and enable **Email** provider (6-digit OTP login) under **Authentication → Providers**.
2. Create a storage bucket named **`avatars`** under **Storage** and enable upload/read policies (`INSERT` / `SELECT` on `storage.objects` for `bucket_id = 'avatars'`).

### 4. Flutter Mobile App (`inClass`)
```bash
cd "Attendence System/ai_attendence"

# Create .env from template and fill in your credentials
cp .env.example .env

# Install Flutter packages
flutter pub get

# Run unit & widget tests
flutter test --no-pub

# Launch on connected Android/iOS device or emulator
flutter run
```

> **Note on Android Emulator URLs**: `AppConfig.getResolvedUrl()` automatically translates `localhost` / `127.0.0.1` in `.env` webhook URLs to `10.0.2.2` on Android so emulator builds reach your local FastAPI and n8n servers seamlessly. For physical devices, set your machine's LAN IP in `.env`.

<details>
<summary><strong>Required <code>.env</code> Variables (<code>Attendence System/ai_attendence/.env.example</code>)</strong></summary>

```env
MONGODB_URI=mongodb+srv://<username>:<password>@<cluster>.mongodb.net/<db_name>?appName=<app_name>
MONGODB_DB_NAME=attendance_db

API_BASE_URL=http://localhost:8000
N8N_FACE_REGISTER_WEBHOOK=http://localhost:5678/webhook-test/register
N8N_FACE_RECOGNIZE_WEBHOOK=http://localhost:5678/webhook-test/attendance_updated
N8N_AI_CHAT_WEBHOOK=http://localhost:5678/webhook-test/ai_chat
N8N_STUDENT_LOGIN_WEBHOOK=http://localhost:5678/webhook-test/student-login
N8N_STUDENT_SESSIONS_WEBHOOK=http://localhost:5678/webhook-test/student-sessions
N8N_STUDENT_ATTENDANCE_WEBHOOK=http://localhost:5678/webhook-test/student-attendance
N8N_STUDENT_SUBJECTS_WEBHOOK=http://localhost:5678/webhook-test/student-subjects
N8N_API_KEY=

SUPABASE_URL=https://YOUR_PROJECT_REF.supabase.co
SUPABASE_PUBLISHABLE_KEY=sb_publishable_YOUR_KEY_HERE
```

</details>

---

## Testing & Verification

Run the Flutter automated test suite covering email-only login validation, 6-digit Supabase OTP gating, WebP/JPEG compression & immutable avatar history caching, and **Koko** UI state:

```bash
cd "Attendence System/ai_attendence"
flutter test --no-pub
flutter analyze --no-pub
```

---

## Security Practices

- All MongoDB URIs, n8n webhook URLs, API keys, and Supabase keys are externalized to `.env` (git-ignored) and loaded via `flutter_dotenv` / `--dart-define`.
- Biometric face images are converted into 512-D embeddings via InsightFace, and multi-face frames are rejected during both registration and recognition.
- Student accounts enforce hardware Device ID binding alongside dynamic classroom geofencing (`100m` default radius).
