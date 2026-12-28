# Apna SBTE — Backend API (Vercel & Render Ready)

Lightweight, secure Node.js + Express backend powering:
- **`GET /api/health`** — Service status (`aiProvider: "openrouter"`, `aiConfigured`, `model`, `firebaseConfigured`).
- **`POST /api/ask-ai`** — Live OpenRouter AI tutor (`simple`, `exam_6_mark`, `formulas`, `hinglish`), rate-limited to **20 req/hour/IP**.
- **`POST /api/admin/publish-notice`** — Secret-protected (`x-admin-secret`) publisher saving to Firestore `notices` and pushing to FCM topic `sbte_notices`.

Uses Node 18+ built-in `fetch` directly — zero extra AI SDK dependency.

---

## 1. Get a Free OpenRouter API Key

1. Open https://openrouter.ai/keys and sign in.
2. Create an API key (never commit it to GitHub or embed it in the Flutter app!).
3. Default model is **`openrouter/free`** (auto-routes to live free models with automatic fallback to `nvidia/nemotron-3.5-super-vl:free`, `google/gemma-4-26b-a4b-it:free`, `google/gemma-4-31b-it:free`, `nvidia/nemotron-3.5-lightning:free`, `z-ai/glm-5.3:free`, and `recursive/flint-v1.1:free`). Override anytime via `OPENROUTER_MODEL`.

---

## 2. Deploy on Vercel Serverless (Recommended — Free & Fast)

1. Push this repository to GitHub.
2. Open https://vercel.com/new → import your **`ApnaSBTE`** repo.
3. Set **Root Directory** to **`backend`** (Vercel automatically reads `backend/vercel.json`).
4. Add Environment Variables:
   - `OPENROUTER_API_KEY` = *(your OpenRouter API key)*
   - `OPENROUTER_MODEL` = `openrouter/free` *(optional)*
   - `APP_URL` = `https://apna-sbte.app` *(optional)*
   - `ADMIN_SECRET` = *(optional strong secret for publishing notices)*
   - `FIREBASE_SERVICE_ACCOUNT_JSON` = *(optional single-line Firebase service account JSON for `apnasbte`)*
5. Click **Deploy**. Copy your deployment URL (e.g., `https://apna-sbte-backend.vercel.app`).

---

## 3. Alternative: Deploy Free on Render

1. Open https://render.com → **New +** → **Web Service** → select **`ApnaSBTE`**.
   - *(Or **Blueprint** using `backend/render.yaml`.)*
2. Set **Root Directory** to `backend`, **Build Command** `npm install`, **Start Command** `npm start`, **Health Check Path** `/api/health`.
3. Add `OPENROUTER_API_KEY` (plus optional `OPENROUTER_MODEL`, `APP_URL`, `ADMIN_SECRET`, `FIREBASE_SERVICE_ACCOUNT_JSON`).

---

## 4. Connect the Deployed URL to the Flutter App

Open `lib/core/constants/app_constants.dart` and set:

```dart
static const String aiBackendBaseUrl = 'https://apna-sbte.vercel.app';
```

Commit & push to `main` so GitHub Actions rebuilds the APK with live AI enabled.

---

## 5. Local Smoke Test

```bash
cd backend
cp .env.example .env   # add OPENROUTER_API_KEY
npm install
npm start
```

Test endpoints:

```bash
curl http://localhost:3000/api/health

curl -X POST http://localhost:3000/api/ask-ai \
  -H "Content-Type: application/json" \
  -d '{"subject":"Hydraulics","topic":"Bernoulli theorem","question":"Explain Bernoulli theorem with assumptions","mode":"exam_6_mark"}'

curl -X POST http://localhost:3000/api/admin/publish-notice \
  -H "Content-Type: application/json" \
  -H "x-admin-secret: YOUR_ADMIN_SECRET" \
  -d '{"title":"Semester Exam Form Date Extended","category":"Exam","date":"2026-12-28","summary":"Updated last date details.","source_url":"https://sbte.bihar.gov.in/official-letters","is_important":true}'
```
