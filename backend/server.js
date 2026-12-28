'use strict';

require('dotenv').config();

const crypto = require('crypto');
const express = require('express');
const cors = require('cors');
const { rateLimit } = require('express-rate-limit');
const admin = require('firebase-admin');

const PORT = Number(process.env.PORT) || 3000;
const OPENROUTER_API_KEY = (process.env.OPENROUTER_API_KEY || '').trim();
const OPENROUTER_MODEL = (
  process.env.OPENROUTER_MODEL || 'openrouter/free'
).trim();
const FALLBACK_MODELS = Array.from(
  new Set([
    OPENROUTER_MODEL,
    'openrouter/free',
    'nvidia/nemotron-3.5-super-vl:free',
    'google/gemma-4-26b-a4b-it:free',
    'google/gemma-4-31b-it:free',
    'nvidia/nemotron-3.5-lightning:free',
    'z-ai/glm-5.3:free',
    'recursive/flint-v1.1:free',
  ])
);
const OPENROUTER_ENDPOINT = 'https://openrouter.ai/api/v1/chat/completions';
const PER_ATTEMPT_TIMEOUT_MS = 11000;
const TOTAL_ASK_AI_BUDGET_MS = 28000;
const MODEL_COOLDOWN_MS = 3 * 60 * 1000;

// In-memory per-instance health hints (speed up warm serverless invocations).
let lastWorkingModel = null;
const modelCooldownUntil = new Map();
const modelsRejectingReasoningOff = new Set();
const APP_URL = (process.env.APP_URL || 'https://apna-sbte.app').trim();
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

if (OPENROUTER_API_KEY) {
  console.log(`[OpenRouter] Configured with model "${OPENROUTER_MODEL}".`);
} else {
  console.log(
    '[OpenRouter] OPENROUTER_API_KEY not set — /api/ask-ai will return HTTP 503 until configured.'
  );
}

// ---------------------------------------------------------------------------
// Express App & Security Middleware
// ---------------------------------------------------------------------------
const app = express();
app.disable('x-powered-by');
app.set('trust proxy', 1); // Accurate client IP rate limiting behind Vercel / Render proxies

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
    'Format responses in clean Markdown with short headings and bullet points so they read cleanly on a mobile screen. ' +
    'Do NOT use LaTeX math delimiters like $...$, $$...$$, \\frac, or \\binom, and do NOT use HTML tags like <sub>, <sup>, or <br> — write clean Unicode math instead (e.g., x², √x, ±, ×, ÷, ≤, ≥, π, θ, →, T₁, C(n, r), (a)/(b)) or plain code blocks for equations. ' +
    'For short greetings (like "hi" or "hii"), reply concisely in 3-5 short bullet lines offering help with the given subject/topic. ' +
    'Do not fabricate official exam dates or circulars.';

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

function convertLatexFragment(expr) {
  let out = expr.trim();
  // Resolve simple \binom{a}{b} and \frac{a}{b} up to 2 nested passes.
  for (let i = 0; i < 2; i++) {
    out = out.replace(/\\binom\{([^{}]+)\}\{([^{}]+)\}/g, 'C($1, $2)');
    out = out.replace(/\\frac\{([^{}]+)\}\{([^{}]+)\}/g, '($1)/($2)');
    out = out.replace(/\\sqrt\{([^{}]+)\}/g, '√($1)');
  }
  const replacements = [
    [/\\left|\\right/g, ''],
    [/\\times(?![a-zA-Z])/g, '×'],
    [/\\cdot(?![a-zA-Z])/g, '·'],
    [/\\div(?![a-zA-Z])/g, '÷'],
    [/\\pm(?![a-zA-Z])/g, '±'],
    [/\\mp(?![a-zA-Z])/g, '∓'],
    [/\\leq?(?![a-zA-Z])/g, '≤'],
    [/\\geq?(?![a-zA-Z])/g, '≥'],
    [/\\neq(?![a-zA-Z])/g, '≠'],
    [/\\approx(?![a-zA-Z])/g, '≈'],
    [/\\equiv(?![a-zA-Z])/g, '≡'],
    [/\\propto(?![a-zA-Z])/g, '∝'],
    [/\\infty(?![a-zA-Z])/g, '∞'],
    [/\\(?:rightarrow|to)(?![a-zA-Z])/g, '→'],
    [/\\leftarrow(?![a-zA-Z])/g, '←'],
    [/\\Rightarrow(?![a-zA-Z])/g, '⇒'],
    [/\\pi(?![a-zA-Z])/g, 'π'],
    [/\\theta(?![a-zA-Z])/g, 'θ'],
    [/\\alpha(?![a-zA-Z])/g, 'α'],
    [/\\beta(?![a-zA-Z])/g, 'β'],
    [/\\gamma(?![a-zA-Z])/g, 'γ'],
    [/\\delta(?![a-zA-Z])/g, 'δ'],
    [/\\Delta(?![a-zA-Z])/g, 'Δ'],
    [/\\lambda(?![a-zA-Z])/g, 'λ'],
    [/\\mu(?![a-zA-Z])/g, 'μ'],
    [/\\sigma(?![a-zA-Z])/g, 'σ'],
    [/\\omega(?![a-zA-Z])/g, 'ω'],
    [/\\Omega(?![a-zA-Z])/g, 'Ω'],
    [/\\sum(?![a-zA-Z])/g, '∑'],
    [/\\int(?![a-zA-Z])/g, '∫'],
    [/\\partial(?![a-zA-Z])/g, '∂'],
    [/\\degree|\^\\circ/g, '°'],
    [/\\text\{([^{}]+)\}/g, '$1'],
    [/\\mathrm\{([^{}]+)\}/g, '$1'],
    [/\^\{([^{}]+)\}/g, '^($1)'],
    [/_\{([^{}]+)\}/g, '_$1'],
  ];
  for (const [pattern, replacement] of replacements) {
    out = out.replace(pattern, replacement);
  }
  return out.replace(/\s{2,}/g, ' ').trim();
}

function toUnicodeSubscript(text) {
  const map = {
    '0': '₀', '1': '₁', '2': '₂', '3': '₃', '4': '₄',
    '5': '₅', '6': '₆', '7': '₇', '8': '₈', '9': '₉',
    '+': '₊', '-': '₋', '=': '₌', '(': '₍', ')': '₎',
    'a': 'ₐ', 'e': 'ₑ', 'h': 'ₕ', 'i': 'ᵢ', 'j': 'ⱼ',
    'k': 'ₖ', 'l': 'ₗ', 'm': 'ₘ', 'n': 'ₙ', 'o': 'ₒ',
    'p': 'ₚ', 'r': 'ᵣ', 's': 'ₛ', 't': 'ₜ', 'u': 'ᵤ',
    'v': 'ᵥ', 'x': 'ₓ',
  };
  const chars = Array.from(text);
  if (chars.length > 0 && chars.every((ch) => map[ch] !== undefined)) {
    return chars.map((ch) => map[ch]).join('');
  }
  return `_${text}`;
}

function toUnicodeSuperscript(text) {
  const map = {
    '0': '⁰', '1': '¹', '2': '²', '3': '³', '4': '⁴',
    '5': '⁵', '6': '⁶', '7': '⁷', '8': '⁸', '9': '⁹',
    '+': '⁺', '-': '⁻', '=': '⁼', '(': '⁽', ')': '⁾',
    'i': 'ⁱ', 'n': 'ⁿ',
  };
  const chars = Array.from(text);
  if (chars.length > 0 && chars.every((ch) => map[ch] !== undefined)) {
    return chars.map((ch) => map[ch]).join('');
  }
  return `^(${text})`;
}

function sanitizeMarkdownForMobile(raw) {
  if (!raw) return '';
  // Preserve fenced code blocks untouched.
  const segments = raw.split(/(```[\s\S]*?```)/g);
  return segments
    .map((segment, index) => {
      if (index % 2 === 1) return segment;
      let text = segment
        .replace(/<br\s*\/?>/gi, '\n')
        .replace(/<sub>([^<]+)<\/sub>/gi, (_m, inner) =>
          toUnicodeSubscript(inner.trim())
        )
        .replace(/<sup>([^<]+)<\/sup>/gi, (_m, inner) =>
          toUnicodeSuperscript(inner.trim())
        );
      text = text.replace(/\$\$([\s\S]+?)\$\$/g, (_m, expr) => {
        return `\n${convertLatexFragment(expr)}\n`;
      });
      // Replace inline $...$ only when it looks like math (no edge spaces, never eats currency like `$100 ... $x$`).
      text = text.replace(/\$([^\s$](?:[^$\n]{0,118}?[^\s$])?)\$/g, (match, expr) => {
        const trimmed = expr.trim();
        if (!trimmed || /^\d+(?:[.,]\d+)?$/.test(trimmed)) {
          return match;
        }
        if (/[\\^_=+*/()]|^[a-zA-Z]$/.test(trimmed)) {
          return convertLatexFragment(trimmed);
        }
        return match;
      });
      return text;
    })
    .join('')
    .trim();
}

function getOrderedCandidates() {
  const now = Date.now();
  const baseOrder = Array.from(
    new Set([
      ...(lastWorkingModel ? [lastWorkingModel] : []),
      ...FALLBACK_MODELS,
    ])
  );
  const healthy = baseOrder.filter((m) => (modelCooldownUntil.get(m) || 0) <= now);
  return healthy.length > 0 ? healthy : baseOrder;
}

function markModelFailed(model, statusCode) {
  const cooldownMs =
    statusCode === 404 || statusCode === 400 ? 10 * 60 * 1000 : MODEL_COOLDOWN_MS;
  modelCooldownUntil.set(model, Date.now() + cooldownMs);
  if (lastWorkingModel === model) {
    lastWorkingModel = null;
  }
}

function extractOpenRouterAnswer(payload) {
  const rawContent = payload?.choices?.[0]?.message?.content;
  if (typeof rawContent === 'string') return rawContent.trim();
  if (Array.isArray(rawContent)) {
    return rawContent
      .map((part) => (typeof part?.text === 'string' ? part.text : ''))
      .join('')
      .trim();
  }
  return '';
}

async function callOpenRouterModel({
  candidateModel,
  systemPrompt,
  userPrompt,
  timeoutMs,
  externalSignal,
}) {
  const useReasoningOff = !modelsRejectingReasoningOff.has(candidateModel);

  const attempt = async (includeReasoningFlag) => {
    const controller = new AbortController();
    const timer = setTimeout(() => controller.abort(new Error('timeout')), timeoutMs);
    const onExternalAbort = () => controller.abort(externalSignal?.reason);
    if (externalSignal) {
      if (externalSignal.aborted) {
        clearTimeout(timer);
        const abortErr = new Error('aborted');
        abortErr.name = 'AbortError';
        throw abortErr;
      }
      externalSignal.addEventListener('abort', onExternalAbort, { once: true });
    }

    const body = {
      model: candidateModel,
      messages: [
        { role: 'system', content: systemPrompt },
        { role: 'user', content: userPrompt },
      ],
      temperature: 0.4,
      max_tokens: includeReasoningFlag ? 1200 : 1500,
    };
    if (includeReasoningFlag) {
      body.reasoning = { enabled: false };
    }

    try {
      const upstreamResponse = await fetch(OPENROUTER_ENDPOINT, {
        method: 'POST',
        headers: {
          Authorization: `Bearer ${OPENROUTER_API_KEY}`,
          'Content-Type': 'application/json',
          'HTTP-Referer': APP_URL,
          'X-Title': 'Apna SBTE',
        },
        body: JSON.stringify(body),
        signal: controller.signal,
      });
      return upstreamResponse;
    } finally {
      clearTimeout(timer);
      if (externalSignal) {
        externalSignal.removeEventListener('abort', onExternalAbort);
      }
    }
  };

  let upstreamResponse = await attempt(useReasoningOff);

  // If a model rejects `reasoning: { enabled: false }`, remember it and retry immediately without it.
  if (upstreamResponse.status === 400 && useReasoningOff) {
    await upstreamResponse.body?.cancel().catch(() => {});
    modelsRejectingReasoningOff.add(candidateModel);
    console.log(
      `[OpenRouter] Model ${candidateModel} rejected reasoning.enabled=false; retrying without it.`
    );
    upstreamResponse = await attempt(false);
  }

  if (!upstreamResponse.ok) {
    await upstreamResponse.body?.cancel().catch(() => {});
    const err = new Error(`upstream_http_${upstreamResponse.status}`);
    err.upstreamStatus = upstreamResponse.status;
    throw err;
  }

  const payload = await upstreamResponse.json();
  const rawAnswer = extractOpenRouterAnswer(payload);
  if (!rawAnswer) {
    const err = new Error('empty_answer');
    err.code = 'empty_answer';
    throw err;
  }

  return {
    answer: sanitizeMarkdownForMobile(rawAnswer),
    model:
      typeof payload?.model === 'string' && payload.model.trim()
        ? payload.model.trim()
        : candidateModel,
  };
}

const NOTICES_SOURCE_URL = 'https://gpkaimur.ac.in/notices.php';
const NOTICES_CACHE_TTL_MS = 30 * 60 * 1000;
let cachedNotices = null;
let cachedNoticesAt = 0;

function decodeHtmlEntities(str) {
  return String(str || '')
    .replace(/&amp;/gi, '&')
    .replace(/&lt;/gi, '<')
    .replace(/&gt;/gi, '>')
    .replace(/&quot;/gi, '"')
    .replace(/&#39;|&apos;/gi, "'")
    .replace(/&nbsp;/gi, ' ')
    .replace(/\s+/g, ' ')
    .trim();
}

function classifyNoticeCategory(title) {
  const lower = title.toLowerCase();
  if (/holiday|puja|jayanti|eid|diwali|dipawali|chhath|chath|raksha|holi|christmas|2 october|janmashtami|navmi|bakrid|dasahra|durgapuja/.test(lower)) {
    return 'Holiday';
  }
  if (/result|scrutiny|marksheet/.test(lower)) return 'Result';
  if (/registration|enroll|admission|form/.test(lower)) return 'Registration';
  if (/exam|practical|schedule|shedule|routine|supplement|suppliment/.test(lower)) {
    return 'Exam';
  }
  return 'General';
}

function parseNoticeDateIso(dateText) {
  const parsed = Date.parse(`${dateText} UTC`);
  if (!Number.isNaN(parsed)) {
    return new Date(parsed).toISOString();
  }
  const fallback = Date.parse(dateText);
  if (!Number.isNaN(fallback)) {
    return new Date(fallback).toISOString();
  }
  return new Date().toISOString();
}

function encodeNoticePdfUrl(relPath) {
  const clean = decodeHtmlEntities(relPath).replace(/^\/+/, '');
  return (
    'https://gpkaimur.ac.in/' +
    clean
      .split('/')
      .map((part) => encodeURIComponent(part))
      .join('/')
  );
}

async function fetchOfficialNotices() {
  const now = Date.now();
  if (cachedNotices && now - cachedNoticesAt < NOTICES_CACHE_TTL_MS) {
    return { items: cachedNotices, cached: true };
  }

  const controller = new AbortController();
  const timer = setTimeout(() => controller.abort(new Error('timeout')), 9000);
  try {
    const response = await fetch(NOTICES_SOURCE_URL, {
      headers: {
        'User-Agent': 'ApnaSBTE-Backend/1.0 (+https://apna-sbte.vercel.app)',
      },
      signal: controller.signal,
    });
    if (!response.ok) {
      throw new Error(`upstream_http_${response.status}`);
    }
    const html = await response.text();
    const pattern =
      /<div class="col-date">\s*<i[^>]*><\/i>\s*([^<]+?)\s*<\/div>\s*<div class="col-category[^>]*>\s*<i[^>]*><\/i>\s*([^<]+?)\s*<\/div>\s*<div class="col-title">\s*([\s\S]*?)\s*<\/div>\s*<div class="col-action">\s*<a href="(uploads\/pdf\/[^"]+\.pdf)"/gi;

    const items = [];
    const seenUrls = new Set();
    let match;
    while ((match = pattern.exec(html)) !== null && items.length < 25) {
      const dateText = decodeHtmlEntities(match[1]);
      const titleClean = decodeHtmlEntities(
        match[3].replace(/<span[\s\S]*?<\/span>/gi, '').replace(/<[^>]+>/g, ' ')
      );
      const pdfUrl = encodeNoticePdfUrl(match[4]);
      if (!titleClean || seenUrls.has(pdfUrl)) continue;
      seenUrls.add(pdfUrl);
      const category = classifyNoticeCategory(titleClean);
      const isImportant =
        category === 'Exam' ||
        category === 'Result' ||
        category === 'Registration' ||
        /important|urgent|sbte|nft/i.test(titleClean);
      const idSlug = pdfUrl
        .split('/')
        .pop()
        .replace(/\.pdf$/i, '')
        .replace(/[^a-zA-Z0-9_-]+/g, '_');

      items.push({
        id: `gpk_${idSlug}`,
        title: titleClean,
        category,
        date: parseNoticeDateIso(dateText),
        summary: `Official Bihar Polytechnic circular issued on ${dateText} via Government Polytechnic Kaimur (SBTE Bihar affiliated). Tap View PDF to read the signed circular.`,
        pdfUrl,
        sourceUrl: NOTICES_SOURCE_URL,
        isImportant,
      });
    }

    if (items.length === 0) {
      throw new Error('no_notices_parsed');
    }

    cachedNotices = items;
    cachedNoticesAt = now;
    return { items, cached: false };
  } finally {
    clearTimeout(timer);
  }
}

// ---------------------------------------------------------------------------
// 0. Root Info (keeps Vercel deployment preview clean)
// ---------------------------------------------------------------------------
app.get('/', (_req, res) => {
  res.json({
    status: 'ok',
    service: 'apna-sbte-backend',
    health: '/api/health',
    notices: '/api/notices',
    askAi: 'POST /api/ask-ai',
  });
});

// ---------------------------------------------------------------------------
// 1. Health Check
// ---------------------------------------------------------------------------
app.get('/api/health', (_req, res) => {
  res.json({
    status: 'ok',
    service: 'apna-sbte-backend',
    aiProvider: 'openrouter',
    aiConfigured: Boolean(OPENROUTER_API_KEY),
    model: OPENROUTER_MODEL,
    lastWorkingModel,
    fallbackCount: FALLBACK_MODELS.length,
    firebaseConfigured: Boolean(firebaseInitialized),
    timestamp: new Date().toISOString(),
  });
});

// ---------------------------------------------------------------------------
// 1b. Live Official Bihar Polytechnic Notices Feed (30-min cache)
// ---------------------------------------------------------------------------
app.get('/api/notices', async (_req, res) => {
  try {
    const result = await fetchOfficialNotices();
    res.set('Cache-Control', 'public, max-age=300, s-maxage=900');
    return res.json({
      source: 'official_feed',
      authority: 'Government Polytechnic Kaimur (SBTE Bihar affiliated)',
      sourceUrl: NOTICES_SOURCE_URL,
      cached: result.cached,
      count: result.items.length,
      items: result.items,
    });
  } catch (err) {
    console.error('[Notices] Feed fetch failed:', err?.message || err);
    if (cachedNotices && cachedNotices.length > 0) {
      return res.json({
        source: 'official_feed',
        authority: 'Government Polytechnic Kaimur (SBTE Bihar affiliated)',
        sourceUrl: NOTICES_SOURCE_URL,
        cached: true,
        count: cachedNotices.length,
        items: cachedNotices,
      });
    }
    return res.status(502).json({
      error: 'Could not fetch official notices right now.',
    });
  }
});

// ---------------------------------------------------------------------------
// 2. Ask AI via OpenRouter
// ---------------------------------------------------------------------------
app.post('/api/ask-ai', askAiLimiter, async (req, res) => {
  if (!OPENROUTER_API_KEY) {
    return res.status(503).json({
      error: 'AI service is not configured on the server yet (OPENROUTER_API_KEY missing).',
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
  const userPrompt = contextLines.join('\n');
  const systemPrompt = buildSystemInstruction(mode);

  const startedAt = Date.now();
  const candidates = getOrderedCandidates();
  let lastUpstreamStatus = 0;
  let lastErrorCode = '';
  let sawAuthError = 0;
  let sawTimeout = false;

  // Execute in fast waves: primary first, then 2-way parallel hedges within total budget.
  const waves = [];
  if (candidates.length > 0) {
    waves.push([candidates[0]]);
    for (let i = 1; i < candidates.length; i += 2) {
      waves.push(candidates.slice(i, i + 2));
    }
  }

  for (const wave of waves) {
    const remainingMs = TOTAL_ASK_AI_BUDGET_MS - (Date.now() - startedAt);
    if (remainingMs < 1500) {
      sawTimeout = true;
      break;
    }

    const waveController = new AbortController();
    const timeoutMs = Math.min(PER_ATTEMPT_TIMEOUT_MS, remainingMs);

    try {
      const winner = await Promise.any(
        wave.map(async (candidateModel) => {
          const t0 = Date.now();
          try {
            const result = await callOpenRouterModel({
              candidateModel,
              systemPrompt,
              userPrompt,
              timeoutMs,
              externalSignal: waveController.signal,
            });
            console.log(
              `[OpenRouter] OK via ${candidateModel} (served: ${result.model}) in ${Date.now() - t0}ms`
            );
            return result;
          } catch (err) {
            if (!waveController.signal.aborted) {
              const status = err?.upstreamStatus || 0;
              const code = err?.code || err?.name || 'Error';
              if (status) {
                lastUpstreamStatus = status;
                if (status === 401 || status === 403) sawAuthError = status;
              } else {
                lastErrorCode = code;
                if (code === 'AbortError' || code === 'TimeoutError') {
                  sawTimeout = true;
                }
              }
              markModelFailed(candidateModel, status);
              console.error(
                `[OpenRouter] FAIL ${candidateModel} (${status || code}) in ${Date.now() - t0}ms`
              );
            }
            throw err;
          }
        })
      );

      // Cancel any slower hedged sibling still in flight.
      waveController.abort(new Error('winner_selected'));
      lastWorkingModel = winner.model;
      modelCooldownUntil.delete(winner.model);
      return res.json({
        answer: winner.answer,
        mode,
        model: winner.model,
      });
    } catch {
      waveController.abort(new Error('wave_failed'));
      if (sawAuthError) {
        return res.status(502).json({
          error:
            'AI API key was rejected by OpenRouter. Please verify OPENROUTER_API_KEY in Vercel settings.',
          upstreamStatus: sawAuthError,
        });
      }
    }
  }

  if (lastUpstreamStatus === 429) {
    return res.status(429).json({
      error: 'Free AI models are busy right now. Please try again in a minute.',
    });
  }
  if (sawTimeout && !lastUpstreamStatus) {
    return res.status(504).json({
      error: 'AI models took too long to respond. Please tap Retry in a few seconds.',
      code: 'timeout',
    });
  }
  return res.status(502).json({
    error: 'Failed to generate an AI answer right now. Please try again shortly.',
    ...(lastUpstreamStatus ? { upstreamStatus: lastUpstreamStatus } : {}),
    ...(lastErrorCode ? { code: lastErrorCode } : {}),
  });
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

// Export Express app for Vercel Serverless (`@vercel/node`), and listen locally / on Render.
if (require.main === module && !process.env.VERCEL) {
  app.listen(PORT, () => {
    console.log(`[ApnaSBTE] Backend listening on port ${PORT}`);
  });
}

module.exports = app;
