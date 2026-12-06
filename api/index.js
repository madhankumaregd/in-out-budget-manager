import { initializeApp, getApps } from "firebase/app";
import {
  getFirestore,
  collection,
  query,
  where,
  getDocs,
  doc,
  addDoc,
  updateDoc,
  runTransaction,
  increment,
  Timestamp,
  orderBy,
  limit,
} from "firebase/firestore";

const firebaseConfig = {
  apiKey: process.env.VITE_FIREBASE_API_KEY || "AIzaSyBvoQmmzWwjGqfhIVKBiE8ridGEOdjAnoo",
  authDomain: process.env.VITE_FIREBASE_AUTH_DOMAIN || "in-out-budget-manager.firebaseapp.com",
  projectId: process.env.VITE_FIREBASE_PROJECT_ID || "in-out-budget-manager",
  storageBucket: process.env.VITE_FIREBASE_STORAGE_BUCKET || "in-out-budget-manager.firebasestorage.app",
  messagingSenderId: process.env.VITE_FIREBASE_MESSAGING_SENDER_ID || "261710938232",
  appId: process.env.VITE_FIREBASE_APP_ID || "1:261710938232:web:256cfd1a4588756e21ad8d",
};

// Note: With locked-down Firestore rules, production serverless endpoints
// should run via firebase-admin + FIREBASE_SERVICE_ACCOUNT credentials.
const app = getApps().length === 0 ? initializeApp(firebaseConfig) : getApps()[0];
const db = getFirestore(app);

// In-memory sliding-window tracker for API key rate limiting per serverless instance
const keyRequestWindows = new Map();
const stripHtml = (val) =>
  String(val ?? "")
    .replace(/<script\b[^<]*(?:(?!<\/script>)<[^<]*)*<\/script>/gi, "")
    .replace(/<\/?\w+[^>]*>/g, "")
    .replace(/javascript\s*:/gi, "")
    .trim();

const VALID_ACCOUNT_TYPES = new Set(["bank", "savings", "credit_card", "cash", "investment", "other"]);

// Helper for CORS headers (restrict via ALLOWED_ORIGIN env var in production)
const setCors = (req, res) => {
  const allowedOrigin = process.env.ALLOWED_ORIGIN || "*";
  const origin = req.headers.origin;
  if (allowedOrigin === "*") {
    res.setHeader("Access-Control-Allow-Origin", "*");
  } else if (origin && allowedOrigin.split(",").map((s) => s.trim()).includes(origin)) {
    res.setHeader("Access-Control-Allow-Origin", origin);
    res.setHeader("Vary", "Origin");
  }
  res.setHeader("Access-Control-Allow-Methods", "GET, POST, OPTIONS");
  res.setHeader("Access-Control-Allow-Headers", "Content-Type, Authorization, x-api-key");
};

const enforceKeyRateLimit = (keyId, maxPerMinute) => {
  const limitNum = Number(maxPerMinute);
  if (!Number.isFinite(limitNum) || limitNum <= 0) return true;
  const now = Date.now();
  const recent = (keyRequestWindows.get(keyId) || []).filter((ts) => now - ts < 60000);
  if (recent.length >= limitNum) {
    keyRequestWindows.set(keyId, recent);
    return false;
  }
  recent.push(now);
  keyRequestWindows.set(keyId, recent);
  return true;
};

// Validate and authenticate API Key
const authenticateKey = async (req) => {
  const headerKey =
    req.headers["x-api-key"] ||
    (req.headers.authorization?.startsWith("Bearer ") ? req.headers.authorization.slice(7) : null);

  if (!headerKey || typeof headerKey !== "string") {
    return { error: "Missing API key in 'x-api-key' or 'Authorization: Bearer <key>' header", status: 401 };
  }

  const q = query(collection(db, "apiKeys"), where("key", "==", headerKey.trim()));
  const snap = await getDocs(q);

  if (snap.empty) {
    return { error: "Invalid API key", status: 401 };
  }

  const keyDoc = snap.docs[0];
  const keyData = keyDoc.data();

  if (!keyData.isActive) {
    return { error: "API key has been deactivated or revoked", status: 403 };
  }

  if (!enforceKeyRateLimit(keyDoc.id, keyData.rateLimit || 100)) {
    return { error: "API rate limit exceeded. Try again shortly.", status: 429 };
  }

  // Record atomic usage count and lastUsed timestamp
  try {
    await updateDoc(keyDoc.ref, {
      usageCount: increment(1),
      lastUsed: Timestamp.now(),
    });
  } catch {
    // Telemetry increment failure should not break authenticated reads
  }

  return { key: keyData, id: keyDoc.id };
};

export default async function handler(req, res) {
  setCors(req, res);

  if (req.method === "OPTIONS") {
    return res.status(200).end();
  }

  try {
    const auth = await authenticateKey(req);
    if (auth.error) {
      return res.status(auth.status).json({ success: false, error: auth.error });
    }

    const { url, method } = req;
    const permissions = auth.key.permissions || ["read"];
    const hasRead = permissions.includes("read") || permissions.includes("admin");
    const hasWrite = permissions.includes("write") || permissions.includes("admin");

    const parsedUrl = new URL(url, "http://localhost");
    const endpoint = parsedUrl.pathname.replace(/^\/api\/?/, "");
    const userId = String(parsedUrl.searchParams.get("userId") || req.body?.userId || "").trim();

    // ── Health/Verify Endpoint ──
    if (endpoint === "verify" || endpoint === "") {
      return res.status(200).json({
        success: true,
        message: "API Key authenticated successfully",
        keyName: auth.key.name,
        permissions: auth.key.permissions,
        rateLimit: auth.key.rateLimit,
      });
    }

    if (!userId || userId.includes("/")) {
      return res.status(400).json({
        success: false,
        error: "Valid 'userId' parameter is required via query ?userId=... or JSON body.",
      });
    }

    // Optional tenant scoping when API key binds ownerId or allowedUserIds
    if (auth.key.ownerId && auth.key.ownerId !== userId && !permissions.includes("admin")) {
      return res.status(403).json({
        success: false,
        error: "API key is not authorized to access this userId.",
      });
    }
    if (Array.isArray(auth.key.allowedUserIds) && auth.key.allowedUserIds.length > 0 && !auth.key.allowedUserIds.includes(userId)) {
      return res.status(403).json({
        success: false,
        error: "API key is not authorized for this userId.",
      });
    }

    // ── Transactions Endpoints ──
    if (endpoint === "transactions") {
      if (method === "GET") {
        if (!hasRead) {
          return res.status(403).json({ success: false, error: "API key does not have 'read' permission" });
        }

        const rawLimit = Number(parsedUrl.searchParams.get("limit") || 50);
        const maxResults = Number.isFinite(rawLimit) ? Math.min(Math.max(Math.trunc(rawLimit), 1), 100) : 50;
        const txSnap = await getDocs(
          query(collection(db, "users", userId, "transactions"), orderBy("date", "desc"), limit(maxResults))
        );

        const transactions = txSnap.docs.map((d) => {
          const data = d.data();
          return {
            id: d.id,
            ...data,
            date: data.date?.toDate?.()?.toISOString() || null,
            createdAt: data.createdAt?.toDate?.()?.toISOString() || null,
          };
        });

        return res.status(200).json({ success: true, count: transactions.length, transactions });
      }

      if (method === "POST") {
        if (!hasWrite) {
          return res.status(403).json({ success: false, error: "API key does not have 'write' permission" });
        }

        const { type, amount, category, fromAccountId, toAccountId, description, date } = req.body || {};

        if (!type || !["income", "expense", "transfer"].includes(type)) {
          return res.status(400).json({ success: false, error: "Invalid type. Must be 'income', 'expense', or 'transfer'" });
        }

        const parsedAmount = Math.round(Number(amount) * 100) / 100;
        if (!Number.isFinite(parsedAmount) || parsedAmount <= 0 || parsedAmount > 10000000) {
          return res.status(400).json({ success: false, error: "Amount must be between 0 and 10,000,000" });
        }

        if (!fromAccountId || typeof fromAccountId !== "string") {
          return res.status(400).json({ success: false, error: "fromAccountId is required" });
        }
        if (type === "transfer") {
          if (!toAccountId || typeof toAccountId !== "string") {
            return res.status(400).json({ success: false, error: "toAccountId is required for transfers" });
          }
          if (fromAccountId === toAccountId) {
            return res.status(400).json({ success: false, error: "Source and destination accounts must be different" });
          }
        }

        const txDate = date ? new Date(date) : new Date();
        if (Number.isNaN(txDate.getTime())) {
          return res.status(400).json({ success: false, error: "Invalid date format" });
        }

        // Atomic balance check + update + transaction write
        const txRef = doc(collection(db, "users", userId, "transactions"));
        try {
          await runTransaction(db, async (transaction) => {
            const fromAccRef = doc(db, "users", userId, "accounts", fromAccountId);
            const fromAccSnap = await transaction.get(fromAccRef);
            if (!fromAccSnap.exists()) {
              throw Object.assign(new Error(`Account '${fromAccountId}' not found`), { status: 404 });
            }
            const fromBalance = Number(fromAccSnap.data()?.balance) || 0;

            if ((type === "expense" || type === "transfer") && fromBalance < parsedAmount) {
              throw Object.assign(
                new Error(`Insufficient balance in account. Current: ${fromBalance.toFixed(2)}, Required: ${parsedAmount.toFixed(2)}`),
                { status: 400 }
              );
            }

            if (type === "transfer") {
              const toAccRef = doc(db, "users", userId, "accounts", toAccountId);
              const toAccSnap = await transaction.get(toAccRef);
              if (!toAccSnap.exists()) {
                throw Object.assign(new Error(`Destination account '${toAccountId}' not found`), { status: 404 });
              }
              const toBalance = Number(toAccSnap.data()?.balance) || 0;
              transaction.update(fromAccRef, { balance: fromBalance - parsedAmount });
              transaction.update(toAccRef, { balance: toBalance + parsedAmount });
            } else if (type === "income") {
              transaction.update(fromAccRef, { balance: fromBalance + parsedAmount });
            } else {
              transaction.update(fromAccRef, { balance: fromBalance - parsedAmount });
            }

            transaction.set(txRef, {
              type,
              amount: parsedAmount,
              category: stripHtml(category || "API Transaction") || "API Transaction",
              fromAccountId,
              toAccountId: type === "transfer" ? toAccountId : null,
              description: stripHtml(description || "External API") || "External API",
              date: Timestamp.fromDate(txDate),
              createdAt: Timestamp.now(),
            });
          });
        } catch (txErr) {
          if (txErr?.status) {
            return res.status(txErr.status).json({ success: false, error: txErr.message });
          }
          throw txErr;
        }

        return res.status(201).json({
          success: true,
          message: "Transaction created successfully via API",
          transactionId: txRef.id,
        });
      }
    }

    // ── Accounts Endpoints ──
    if (endpoint === "accounts") {
      if (method === "GET") {
        if (!hasRead) {
          return res.status(403).json({ success: false, error: "API key does not have 'read' permission" });
        }

        const accSnap = await getDocs(collection(db, "users", userId, "accounts"));
        const accounts = accSnap.docs.map((d) => ({ id: d.id, ...d.data() }));
        return res.status(200).json({ success: true, count: accounts.length, accounts });
      }

      if (method === "POST") {
        if (!hasWrite) {
          return res.status(403).json({ success: false, error: "API key does not have 'write' permission" });
        }

        const { name, type = "bank", initialBalance = 0, currency = "INR" } = req.body || {};
        const cleanName = stripHtml(name);
        if (!cleanName) {
          return res.status(400).json({ success: false, error: "Account name is required" });
        }

        const safeBalance = Math.round(Number(initialBalance) * 100) / 100;
        if (!Number.isFinite(safeBalance) || safeBalance < 0 || safeBalance > 100000000) {
          return res.status(400).json({ success: false, error: "initialBalance must be a valid non-negative number" });
        }

        const safeType = VALID_ACCOUNT_TYPES.has(type) ? type : "other";
        const safeCurrency = ["INR", "USD", "EUR", "GBP"].includes(String(currency).toUpperCase())
          ? String(currency).toUpperCase()
          : "INR";

        const accDoc = await addDoc(collection(db, "users", userId, "accounts"), {
          name: cleanName,
          type: safeType,
          balance: safeBalance,
          currency: safeCurrency,
          createdAt: Timestamp.now(),
        });

        return res.status(201).json({
          success: true,
          message: "Account created successfully via API",
          accountId: accDoc.id,
        });
      }
    }

    // ── Summary Endpoint ──
    if (endpoint === "summary") {
      if (!hasRead) {
        return res.status(403).json({ success: false, error: "API key does not have 'read' permission" });
      }

      const [accSnap, txSnap] = await Promise.all([
        getDocs(collection(db, "users", userId, "accounts")),
        getDocs(query(collection(db, "users", userId, "transactions"), orderBy("date", "desc"), limit(100))),
      ]);

      const totalBalance = accSnap.docs.reduce((sum, d) => sum + (Number(d.data()?.balance) || 0), 0);
      let totalIncome = 0;
      let totalExpense = 0;

      txSnap.docs.forEach((d) => {
        const data = d.data();
        if (data.type === "income") totalIncome += Number(data.amount) || 0;
        if (data.type === "expense") totalExpense += Number(data.amount) || 0;
      });

      return res.status(200).json({
        success: true,
        summary: {
          totalBalance,
          recentIncome: totalIncome,
          recentExpense: totalExpense,
          accountCount: accSnap.size,
          transactionCount: txSnap.size,
        },
      });
    }

    return res.status(404).json({
      success: false,
      error: `Endpoint '${endpoint}' not found. Available endpoints: /api/verify, /api/transactions, /api/accounts, /api/summary`,
    });
  } catch (error) {
    console.error("API Handler Error:", error);
    return res.status(500).json({ success: false, error: "Internal server error" });
  }
}

