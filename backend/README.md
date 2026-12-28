# Apna SBTE — Backend API (Free Render Tier)

Lightweight, secure Node.js + Express backend powering:
- **`GET /api/health`** — Service status check (`aiConfigured`, `firebaseConfigured`).
- **`POST /api/ask-ai`** — Live Gemini AI tutor responses (`simple`, `exam_6_mark`, `formulas`, `hinglish`), rate-limited to **20 req/hour/IP**.
- **`POST /api/admin/publish-notice`** — Secret-protected (`x-admin-secret`) publisher saving to Firestore `notices` and pushing to FCM topic `sbte_notices`.

---

## 1. Get a Free Gemini API Key (Google AI Studio)

1. Open https://aistudio.google.com/apikey and sign in with Google.
2. Click **Create API key** → choose or create a free project.
3. Copy the key (never commit it to GitHub or put it inside the Flutter app!).

---

## 2. Optional: Firebase Admin Credentials (`apnasbte`)

Only needed if you want to use `POST /api/admin/publish-notice` (the AI endpoint works cleanly without this):

1. Open Firebase Console → project **`apnasbte`** → **Project Settings** → **Service accounts**.
2. Click **Generate new private key** → download the JSON file.
3. Minify it into a single line (do **not** commit this file!).

---

## 3. Deploy Free on Render (No Card Needed)

1. Push this repository to GitHub.
2. Sign in to https://render.com with GitHub.
3. Click **New +** → **Web Service** → select your **`ApnaSBTE`** repo.
   - *(Or click **New +** → **Blueprint** to auto-read `backend/render.yaml`.)*
4. Configure:
   - **Root Directory:** `backend`
   - **Runtime:** `Node`
   - **Instance Type:** `Free`
   - **Build Command:** `npm install`
   - **Start Command:** `npm start`
   - **Health Check Path:** `/api/health`
5. Add Environment Variables under **Environment**:
   - `GEMINI_API_KEY` = *(your Google AI Studio key)*
   - `GEMINI_MODEL` = `gemini-2.5-flash`
   - `ADMIN_SECRET` = *(a long random secret password you choose)*
   - `FIREBASE_SERVICE_ACCOUNT_JSON` = *(optional single-line service account JSON)*
   - `NODE_VERSION` = `22`
6. Click **Create Web Service**. After ~1–2 minutes you'll get a URL like:
   `https://apna-sbte-backend.onrender.com`

---

## 4. Connect the Deployed URL to the Flutter App

Open `lib/core/constants/app_constants.dart` and paste your Render URL (no trailing slash):

```dart
static const String aiBackendBaseUrl = 'https://apna-sbte-backend.onrender.com';
```

Commit & push to `main` so GitHub Actions rebuilds the APK with live Gemini AI enabled.

> **Free-tier tip:** Render sleeps free services after ~15 minutes of inactivity. The first request can take 20–40 seconds to wake up; `AskAiBottomSheet` already uses generous `40s / 45s` timeouts.

---

## 5. Local Testing

```bash
cd backend
cp .env.example .env   # fill GEMINI_API_KEY
npm install
npm start
```

Test endpoints:

```bash
curl https://apna-sbte-backend.onrender.com/api/health

curl -X POST https://apna-sbte-backend.onrender.com/api/ask-ai \
  -H "Content-Type: application/json" \
  -d '{"subject":"Hydraulics","topic":"Bernoulli theorem","question":"Explain Bernoulli theorem with assumptions","mode":"exam_6_mark"}'

curl -X POST https://apna-sbte-backend.onrender.com/api/admin/publish-notice \
  -H "Content-Type: application/json" \
  -H "x-admin-secret: YOUR_ADMIN_SECRET" \
  -d '{"title":"Semester Exam Form Date Extended","category":"Exam","date":"2026-12-28","summary":"Updated last date details.","source_url":"https://sbte.bihar.gov.in/official-letters","is_important":true}'
```
