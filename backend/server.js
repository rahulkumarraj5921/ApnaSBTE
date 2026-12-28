'use strict';

require('dotenv').config();

const crypto = require('crypto');
const express = require('express');
const cors = require('cors');
const { rateLimit } = require('express-rate-limit');
const { GoogleGenAI } = require('@google/genai');
const admin = require('firebase-admin');

const PORT = Number(process.env.PORT) || 3000;
const GEMINI_API_KEY = (process.env.GEMINI_API_KEY || '').trim();
const GEMINI_MODEL = (process.env.GEMINI_MODEL || 'gemini-2.5-flash').trim();
const ADMIN_SECRET = (process.env.ADMIN_SECRET || '').trim();
const CORS_ORIGIN = (process.env.CORS_ORIGIN || '*').trim();
const NOTICES_TOPIC = 'sbte_notices';

const ALLOWED_MODES = new Set([
  'simple',
  'exam_6_mark',
  'formulas',
  'hinglish',
]);

const ALLOWED_CATEGORIES = new Set([
  'Exam',
  'Result',
  'Registration',
  'Holiday',
  'General',
]);

// ---------------------------------------------------------------------------
// Safe optional Firebase Admin initialization (never blocks AI server startup)
// ---------------------------------------------------------------------------
let firebaseInitialized = false;
const rawServiceAccount = (process.env.FIREBASE_SERVICE_ACCOUNT_JSON || '').trim();

if (rawServiceAccount) {
  try {
    const parsedAccount = JSON.parse(rawServiceAccount);
    if (!admin.apps.length) {
      admin.initializeApp({
        credential: admin.credential.cert(parsedAccount),
      });
    }
    firebaseInitialized = true;
    console.log('[FirebaseAdmin] Initialized successfully.');
  } catch (err) {
    console.error('[FirebaseAdmin] Failed to initialize:', err.message);
  }
} else {
  console.log(
    '[FirebaseAdmin] FIREBASE_SERVICE_ACCOUNT_JSON not set — admin notice publishing disabled until configured.'
  );
}

// ---------------------------------------------------------------------------
// Safe optional Google Gemini SDK initialization
// ---------------------------------------------------------------------------
let genAiClient = null;
if (GEMINI_API_KEY) {
  genAiClient = new GoogleGenAI({ apiKey: GEMINI_API_KEY });
  console.log(`[Gemini] Configured with model "${GEMINI_MODEL}".`);
} else {
  console.log(
    '[Gemini] GEMINI_API_KEY not set — /api/ask-ai will return HTTP 503 until configured.'
  );
}

// ---------------------------------------------------------------------------
// Express App & Security Middleware
// ---------------------------------------------------------------------------
const app = express();
app.disable('x-powered-by');
app.set('trust proxy', 1); // Required behind Render reverse proxy for accurate IP rate limiting

app.use(
  cors({
    origin: CORS_ORIGIN === '*' ? true : CORS_ORIGIN.split(',').map((s) => s.trim()),
  })
);
app.use(express.json({ limit: '50kb' }));

// Rate limiter for /api/ask-ai: 20 requests per hour per IP.
const askAiLimiter = rateLimit({
  windowMs: 60 * 60 * 1000,
  limit: 20,
  standardHeaders: 'draft-8',
  legacyHeaders: false,
  handler: (_req, res) => {
    res.status(429).json({
      error: 'Too many AI requests from this IP. Please try again after some time.',
    });
  },
});

function sanitizeOptionalString(value, maxLength, fieldName) {
  if (value === undefined || value === null) return '';
  if (typeof value !== 'string') {
    const err = new Error(`${fieldName} must be a string.`);
    err.status = 400;
    throw err;
  }
  const trimmed = value.trim();
  if (trimmed.length > maxLength) {
    const err = new Error(`${fieldName} must be ${maxLength} characters or fewer.`);
    err.status = 400;
    throw err;
  }
  return trimmed;
}

function isValidHttpUrl(raw) {
  if (!raw) return true;
  try {
    const parsed = new URL(raw);
    return parsed.protocol === 'https:' || parsed.protocol === 'http:';
  } catch {
    return false;
  }
}

function timingSafeSecretMatch(provided, expected) {
  if (!provided || !expected) return false;
  const a = Buffer.from(provided, 'utf8');
  const b = Buffer.from(expected, 'utf8');
  if (a.length !== b.length) return false;
  return crypto.timingSafeEqual(a, b);
}

function buildSystemInstruction(mode) {
  const base =
    'You are Apna SBTE AI, a friendly, accurate tutor for SBTE Bihar Polytechnic / Diploma Engineering students (Semesters 1 to 6, Civil, Mechanical, Electrical, Electronics, CSE, Automobile, AI & ML). ' +
    'Format responses in clean Markdown with short headings, bullet points, and clear formulas. Stay concise, syllabus-focused, and easy to read on a mobile screen. Do not fabricate official exam dates or circulars.';

  switch (mode) {
    case 'exam_6_mark':
      return (
        base +
        ' Write a structured, exam-ready 6-mark SBTE Bihar answer using these sections: ' +
        '1) **Definition (1 Mark)**, 2) **Working Principle / Diagram Hint (2 Marks)** (describe what to sketch & label), ' +
        '3) **Key Points / Steps / Derivation or Formulas (2 Marks)**, 4) **Applications & Advantages (1 Mark)**.'
      );
    case 'formulas':
      return (
        base +
        ' Focus on important formulas, symbol definitions, SI units, boundary conditions, unit-conversion reminders, and 1 quick worked check or exam pitfall.'
      );
    case 'hinglish':
      return (
        base +
        ' Explain in simple, natural Hinglish (Hindi written in Roman English script mixed with English technical terms) like a helpful senior guiding a junior before exams. Keep technical terms and formulas in clear English.'
      );
    default:
      return (
        base +
        ' Explain simply in clear English using a relatable real-life analogy, short bullet points, and a quick revision takeaway.'
      );
  }
}

// ---------------------------------------------------------------------------
// 1. Health Check
// ---------------------------------------------------------------------------
app.get('/api/health', (_req, res) => {
  res.json({
    status: 'ok',
    service: 'apna-sbte-backend',
    aiConfigured: Boolean(GEMINI_API_KEY),
    firebaseConfigured: Boolean(firebaseInitialized),
    timestamp: new Date().toISOString(),
  });
});

// ---------------------------------------------------------------------------
// 2. Ask Gemini AI
// ---------------------------------------------------------------------------
app.post('/api/ask-ai', askAiLimiter, async (req, res) => {
  if (!genAiClient) {
    return res.status(503).json({
      error: 'AI service is not configured on the server yet (GEMINI_API_KEY missing).',
    });
  }

  let subject;
  let topic;
  let question;
  let mode;

  try {
    const body = req.body && typeof req.body === 'object' ? req.body : {};
    question = sanitizeOptionalString(body.question, 1200, 'question');
    if (!question) {
      return res.status(400).json({ error: 'question is required and cannot be empty.' });
    }
    subject = sanitizeOptionalString(body.subject, 160, 'subject');
    topic = sanitizeOptionalString(body.topic, 200, 'topic');

    const rawMode =
      body.mode === undefined || body.mode === null || body.mode === ''
        ? 'simple'
        : String(body.mode).trim();
    if (!ALLOWED_MODES.has(rawMode)) {
      return res.status(400).json({
        error: 'Invalid mode. Allowed values: simple, exam_6_mark, formulas, hinglish.',
      });
    }
    mode = rawMode;
  } catch (err) {
    return res.status(err.status || 400).json({ error: err.message });
  }

  const contextLines = [];
  if (subject) contextLines.push(`Subject: ${subject}`);
  if (topic) contextLines.push(`Topic: ${topic}`);
  contextLines.push(`Student Question: ${question}`);

  try {
    const response = await genAiClient.models.generateContent({
      model: GEMINI_MODEL,
      contents: contextLines.join('\n'),
      config: {
        systemInstruction: buildSystemInstruction(mode),
        temperature: 0.4,
        maxOutputTokens: 1200,
      },
    });

    const answer = typeof response.text === 'string' ? response.text.trim() : '';
    if (!answer) {
      return res.status(500).json({
        error: 'The AI returned an empty response. Please rephrase and try again.',
      });
    }

    return res.json({
      answer,
      mode,
      model: GEMINI_MODEL,
    });
  } catch (err) {
    console.error('[Gemini] Request failed:', err.message);
    return res.status(500).json({
      error: 'Failed to generate an AI answer right now. Please try again shortly.',
    });
  }
});

// ---------------------------------------------------------------------------
// 3. Admin Notice Publisher (Firestore + FCM topic `sbte_notices`)
// ---------------------------------------------------------------------------
app.post('/api/admin/publish-notice', async (req, res) => {
  if (!ADMIN_SECRET) {
    return res.status(503).json({
      error: 'ADMIN_SECRET is not configured on the server.',
    });
  }

  const providedSecret = String(req.get('x-admin-secret') || '').trim();
  if (!timingSafeSecretMatch(providedSecret, ADMIN_SECRET)) {
    return res.status(401).json({ error: 'Unauthorized: invalid or missing x-admin-secret.' });
  }

  if (!firebaseInitialized) {
    return res.status(503).json({
      error: 'Firebase Admin is not configured on the server (FIREBASE_SERVICE_ACCOUNT_JSON missing).',
    });
  }

  let title;
  let category;
  let dateStr;
  let summary;
  let pdfUrl;
  let sourceUrl;
  let isImportant;

  try {
    const body = req.body && typeof req.body === 'object' ? req.body : {};
    title = sanitizeOptionalString(body.title, 200, 'title');
    if (!title) {
      return res.status(400).json({ error: 'title is required.' });
    }
    summary = sanitizeOptionalString(body.summary, 2000, 'summary');
    if (!summary) {
      return res.status(400).json({ error: 'summary is required.' });
    }

    const rawCategory = sanitizeOptionalString(body.category, 40, 'category') || 'General';
    category = ALLOWED_CATEGORIES.has(rawCategory) ? rawCategory : 'General';
    dateStr =
      sanitizeOptionalString(body.date, 40, 'date') ||
      new Date().toISOString().slice(0, 10);
    pdfUrl = sanitizeOptionalString(body.pdf_url, 600, 'pdf_url');
    sourceUrl =
      sanitizeOptionalString(body.source_url, 600, 'source_url') ||
      'https://sbte.bihar.gov.in/official-letters';
    isImportant = Boolean(body.is_important);

    if (!isValidHttpUrl(pdfUrl)) {
      return res.status(400).json({ error: 'pdf_url must be a valid http/https URL.' });
    }
    if (!isValidHttpUrl(sourceUrl)) {
      return res.status(400).json({ error: 'source_url must be a valid http/https URL.' });
    }
  } catch (err) {
    return res.status(err.status || 400).json({ error: err.message });
  }

  try {
    const parsedDate = new Date(dateStr);
    const noticeDate = Number.isNaN(parsedDate.getTime()) ? new Date() : parsedDate;

    const docRef = await admin.firestore().collection('notices').add({
      title,
      category,
      date: noticeDate.toISOString(),
      summary,
      pdf_url: pdfUrl || null,
      pdfUrl: pdfUrl || null,
      source_url: sourceUrl,
      sourceUrl,
      is_important: isImportant,
      isImportant,
      created_at: admin.firestore.FieldValue.serverTimestamp(),
    });

    try {
      await admin.messaging().send({
        topic: NOTICES_TOPIC,
        notification: {
          title: isImportant ? `[Important] ${title}` : title,
          body: summary.length > 140 ? `${summary.slice(0, 137)}...` : summary,
        },
        data: {
          noticeId: docRef.id,
          category,
          sourceUrl,
        },
      });
    } catch (fcmErr) {
      // Do not fail publishing if FCM dispatch has a transient error.
      console.error('[FCM] Notification send failed:', fcmErr.message);
    }

    return res.status(201).json({
      success: true,
      noticeId: docRef.id,
    });
  } catch (err) {
    console.error('[Admin] Publish notice failed:', err.message);
    return res.status(500).json({
      error: 'Failed to publish notice. Please try again.',
    });
  }
});

// ---------------------------------------------------------------------------
// 404 & Safe JSON Error Handlers
// ---------------------------------------------------------------------------
app.use((_req, res) => {
  res.status(404).json({ error: 'Endpoint not found.' });
});

// eslint-disable-next-line no-unused-vars
app.use((err, _req, res, _next) => {
  if (err && err.type === 'entity.too.large') {
    return res.status(413).json({ error: 'Request payload too large (max 50kb).' });
  }
  if (err instanceof SyntaxError && err.status === 400 && 'body' in err) {
    return res.status(400).json({ error: 'Malformed JSON body.' });
  }
  console.error('[Server] Unhandled error:', err && err.message ? err.message : err);
  return res.status(500).json({ error: 'Internal server error.' });
});

app.listen(PORT, () => {
  console.log(`[ApnaSBTE] Backend listening on port ${PORT}`);
});
