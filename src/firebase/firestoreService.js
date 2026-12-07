import {
  collection,
  doc,
  getDocs,
  addDoc,
  updateDoc,
  deleteDoc,
  query,
  orderBy,
  limit as firestoreLimit,
  startAfter,
  Timestamp,
  writeBatch,
  getDoc,
  setDoc,
  where,
  arrayUnion,
  arrayRemove,
} from "firebase/firestore";
import { db } from "./firebase";
import {
  checkTransactionRate,
  recordTransaction,
  formatCooldown,
} from "../utils/rateLimiter";
import {
  sanitizeString,
  validateAmount,
  validateTransactionType,
} from "../utils/sanitizer";

// ─── USER PROFILE ──────────────────────────────────────────────
export const getUserProfile = async (userId) => {
  if (!userId) return null;

  try {
    const userRef = doc(db, "users", userId);
    const userDoc = await getDoc(userRef);

    if (userDoc.exists()) {
      return { id: userDoc.id, ...userDoc.data() };
    }
    return null;
  } catch (error) {
    console.error("Error getting user profile:", error);
    return null;
  }
};

export const ALL_CATEGORIES = [
  "Salary",
  "Freelance",
  "Investment",
  "Gift",
  "Food",
  "Transport",
  "Entertainment",
  "Shopping",
  "Bills",
  "Healthcare",
  "Education",
  "Other",
];

export const DEFAULT_CATEGORIES = {
  income: ALL_CATEGORIES,
  expense: ALL_CATEGORIES,
};

const sanitizeCategoryName = (raw) => {
  const clean = sanitizeString(raw || "").trim();
  if (!clean) throw new Error("Category name cannot be empty");
  const lower = clean.toLowerCase();
  if (lower === "transfer" || lower === "initial balance") {
    throw new Error(`"${clean}" is a reserved category name`);
  }
  return clean;
};

const collectUniqueCategoryKeys = (userProfile, keys) => {
  const items = [];
  const seen = new Set();
  for (const key of keys) {
    const list = userProfile?.[key];
    if (!Array.isArray(list)) continue;
    for (const raw of list) {
      const clean = typeof raw === "string" ? raw.trim() : "";
      if (clean && !seen.has(clean)) {
        seen.add(clean);
        items.push(clean);
      }
    }
  }
  return items;
};

export const getCategories = (userProfile) => {
  const hidden = new Set(
    collectUniqueCategoryKeys(userProfile, [
      "hiddenCategories",
      "hiddenIncomeCategories",
      "hiddenExpenseCategories",
    ])
  );
  const custom = collectUniqueCategoryKeys(userProfile, [
    "customCategories",
    "customIncomeCategories",
    "customExpenseCategories",
  ]);

  const merged = [];
  const seen = new Set();
  for (const cat of ALL_CATEGORIES) {
    if (!hidden.has(cat) && !seen.has(cat)) {
      seen.add(cat);
      merged.push(cat);
    }
  }
  for (const cat of custom) {
    if (!seen.has(cat)) {
      seen.add(cat);
      merged.push(cat);
    }
  }
  return merged.length > 0 ? merged : ["Other"];
};

export const getEffectiveCategories = (_type, userProfile) =>
  getCategories(userProfile);

export const addCustomCategory = async (userId, category) => {
  if (!userId) throw new Error("User ID is required");
  const clean = sanitizeCategoryName(category);

  const payload = {
    hiddenCategories: arrayRemove(clean),
    hiddenIncomeCategories: arrayRemove(clean),
    hiddenExpenseCategories: arrayRemove(clean),
    updatedAt: Timestamp.now(),
  };
  if (!ALL_CATEGORIES.includes(clean)) {
    payload.customCategories = arrayUnion(clean);
  }
  await setDoc(doc(db, "users", userId), payload, { merge: true });
  return clean;
};

export const renameCategory = async (
  userId,
  _type,
  oldCategory,
  newCategory
) => {
  if (!userId) throw new Error("User ID is required");
  const cleanOld = (oldCategory || "").trim();
  const cleanNew = sanitizeCategoryName(newCategory);
  if (!cleanOld || cleanOld === cleanNew) return 0;

  const userRef = doc(db, "users", userId);
  const userSnap = await getDoc(userRef);
  const userData = userSnap.exists() ? userSnap.data() : {};

  let custom = collectUniqueCategoryKeys(userData, [
    "customCategories",
    "customIncomeCategories",
    "customExpenseCategories",
  ]);
  let hidden = collectUniqueCategoryKeys(userData, [
    "hiddenCategories",
    "hiddenIncomeCategories",
    "hiddenExpenseCategories",
  ]);

  if (ALL_CATEGORIES.includes(cleanOld) && !hidden.includes(cleanOld)) {
    hidden.push(cleanOld);
  }
  hidden = hidden.filter((c) => c !== cleanNew);

  if (ALL_CATEGORIES.includes(cleanNew)) {
    custom = custom.filter((c) => c !== cleanOld);
  } else {
    const oldIdx = custom.indexOf(cleanOld);
    if (oldIdx !== -1) {
      if (custom.includes(cleanNew)) {
        custom.splice(oldIdx, 1);
      } else {
        custom[oldIdx] = cleanNew;
      }
    } else if (!custom.includes(cleanNew)) {
      custom.push(cleanNew);
    }
  }

  custom = [...new Set(custom)];
  hidden = [...new Set(hidden)];

  await setDoc(
    userRef,
    {
      customCategories: custom,
      hiddenCategories: hidden,
      customIncomeCategories: [],
      customExpenseCategories: [],
      hiddenIncomeCategories: [],
      hiddenExpenseCategories: [],
      updatedAt: Timestamp.now(),
    },
    { merge: true }
  );

  // Sync all matching non-transfer transactions across both income and expense
  const txSnap = await getDocs(
    query(collection(db, "users", userId, "transactions"), where("category", "==", cleanOld))
  );
  const matchingTxs = txSnap.docs.filter((d) => d.data().type !== "transfer");

  const trashSnap = await getDocs(
    query(collection(db, "users", userId, "trash"), where("itemType", "==", "transaction"))
  );
  const matchingTrash = trashSnap.docs.filter((d) => {
    const data = d.data();
    if (data.type === "transfer") return false;
    const topCat = typeof data.category === "string" ? data.category.trim() : "";
    const innerCat =
      data.data && typeof data.data === "object" && typeof data.data.category === "string"
        ? data.data.category.trim()
        : "";
    return topCat === cleanOld || innerCat === cleanOld;
  });

  const updates = [];
  const nowTs = Timestamp.now();
  matchingTxs.forEach((d) => {
    updates.push({
      ref: d.ref,
      data: { category: cleanNew, updatedAt: nowTs },
    });
  });
  matchingTrash.forEach((d) => {
    const data = d.data();
    const patch = { category: cleanNew };
    if (data.title === cleanOld) patch.title = cleanNew;
    if (data.data && typeof data.data === "object") {
      patch.data = { ...data.data, category: cleanNew };
    }
    updates.push({ ref: d.ref, data: patch });
  });

  const MAX_BATCH = 400;
  for (let i = 0; i < updates.length; i += MAX_BATCH) {
    const batch = writeBatch(db);
    updates.slice(i, i + MAX_BATCH).forEach((u) => batch.update(u.ref, u.data));
    await batch.commit();
  }

  return matchingTxs.length;
};

export const updateUserProfile = async (userId, profileData) => {
  if (!userId) throw new Error("User ID is required");

  // Sanitize text fields
  const sanitized = { ...profileData };
  if (sanitized.displayName)
    sanitized.displayName = sanitizeString(sanitized.displayName);

  const userRef = doc(db, "users", userId);
  await updateDoc(userRef, {
    ...sanitized,
    updatedAt: Timestamp.now(),
  });
};

// ─── ACCOUNTS ──────────────────────────────────────────────────
export const createAccount = async (userId, accountData) => {
  if (!userId) throw new Error("User ID is required");

  const accountsRef = collection(db, "users", userId, "accounts");
  const docRef = await addDoc(accountsRef, {
    name: sanitizeString(accountData.name),
    type: accountData.type,
    balance: Number(accountData.balance) || 0,
    currency: accountData.currency || "INR",
    createdAt: Timestamp.now(),
  });

  return { id: docRef.id, ...accountData };
};

export const getUserAccounts = async (userId) => {
  if (!userId) return [];

  try {
    const accountsRef = collection(db, "users", userId, "accounts");
    const q = query(accountsRef, orderBy("createdAt", "desc"));
    const querySnapshot = await getDocs(q);

    return querySnapshot.docs.map((doc) => ({
      id: doc.id,
      ...doc.data(),
      balance: doc.data().balance || 0,
    }));
  } catch (error) {
    console.error("Error getting accounts:", error);
    return [];
  }
};

export const getAccountById = async (userId, accountId) => {
  if (!userId || !accountId) return null;

  try {
    const accountRef = doc(db, "users", userId, "accounts", accountId);
    const accountDoc = await getDoc(accountRef);

    if (accountDoc.exists()) {
      return { id: accountDoc.id, ...accountDoc.data() };
    }
    return null;
  } catch (error) {
    console.error("Error getting account:", error);
    return null;
  }
};

export const updateAccount = async (userId, accountId, updates) => {
  if (!userId || !accountId)
    throw new Error("User ID and Account ID are required");

  // Sanitize any text updates
  const sanitized = { ...updates };
  if (sanitized.name) sanitized.name = sanitizeString(sanitized.name);

  const accountRef = doc(db, "users", userId, "accounts", accountId);
  await updateDoc(accountRef, sanitized);
};

export const deleteAccount = async (userId, accountId) => {
  if (!userId || !accountId)
    throw new Error("User ID and Account ID are required");

  const accountRef = doc(db, "users", userId, "accounts", accountId);
  const accSnap = await getDoc(accountRef);
  if (accSnap.exists()) {
    const accData = accSnap.data();
    const trashPayload = {
      originalId: accountId,
      itemType: "account",
      data: accData,
      userId,
      title: accData.name || "Account",
      amount: Number(accData.balance) || 0,
      type: "account",
      deletedAt: Timestamp.now(),
      expiresAt: Timestamp.fromDate(new Date(Date.now() + 30 * 24 * 60 * 60 * 1000)),
    };
    try {
      await setDoc(doc(db, "users", userId, "trash", accountId), trashPayload);
      await setDoc(doc(db, "trash", `${userId}_${accountId}`), trashPayload);
    } catch {
      // Ignore secondary trash mirror failure
    }
  }
  await deleteDoc(accountRef);
};

// ─── TRANSACTIONS (Rate-Limited + Sanitized) ───────────────────
export const createTransaction = async (userId, transactionData) => {
  if (!userId) throw new Error("User ID is required");

  // ── Rate Limit Check ──
  const rateCheck = checkTransactionRate(userId);
  if (!rateCheck.allowed) {
    throw new Error(
      rateCheck.error || `Too many transactions. Please wait ${formatCooldown(rateCheck.retryAfterMs)} before adding more.`
    );
  }

  // ── Input Validation ──
  const amountCheck = validateAmount(transactionData.amount);
  if (!amountCheck.valid) throw new Error(amountCheck.error);

  if (!validateTransactionType(transactionData.type)) {
    throw new Error("Invalid transaction type");
  }

  // ── Sanitize text fields ──
  const description = sanitizeString(transactionData.description || "");
  const category = sanitizeString(transactionData.category || "");

  const transactionsRef = collection(db, "users", userId, "transactions");

  if (transactionData.type === "transfer") {
    const fromAccountRef = doc(
      db,
      "users",
      userId,
      "accounts",
      transactionData.fromAccountId
    );
    const toAccountRef = doc(
      db,
      "users",
      userId,
      "accounts",
      transactionData.toAccountId
    );

    // Fetch both accounts concurrently
    const [fromAccount, toAccount] = await Promise.all([
      getDoc(fromAccountRef),
      getDoc(toAccountRef),
    ]);

    const fromBalance = fromAccount.data().balance || 0;
    const transferAmount = amountCheck.value;

    if (fromBalance < transferAmount) {
      throw new Error(
        `Insufficient balance! Account has ${fromBalance.toFixed(2)} but you tried to transfer ${transferAmount.toFixed(2)}.`
      );
    }

    const docRef = await addDoc(transactionsRef, {
      type: "transfer",
      amount: transferAmount,
      fromAccountId: transactionData.fromAccountId,
      toAccountId: transactionData.toAccountId,
      date: Timestamp.fromDate(new Date(transactionData.date)),
      description,
      category: "Transfer",
      createdAt: Timestamp.now(),
    });

    const batch = writeBatch(db);
    batch.update(fromAccountRef, {
      balance: fromBalance - transferAmount,
    });
    batch.update(toAccountRef, {
      balance: (toAccount.data().balance || 0) + transferAmount,
    });
    await batch.commit();

    // Record rate limit hit
    recordTransaction(userId);

    return { id: docRef.id, ...transactionData };
  } else {
    const accountRef = doc(
      db,
      "users",
      userId,
      "accounts",
      transactionData.fromAccountId
    );
    const account = await getDoc(accountRef);
    const currentBalance = account.data().balance || 0;
    const txAmount = amountCheck.value;

    if (transactionData.type === "expense" && currentBalance < txAmount) {
      throw new Error(
        `Insufficient balance! Account has ${currentBalance.toFixed(2)} but you tried to spend ${txAmount.toFixed(2)}.`
      );
    }

    const newBalance =
      transactionData.type === "income"
        ? currentBalance + txAmount
        : currentBalance - txAmount;

    const docRef = await addDoc(transactionsRef, {
      type: transactionData.type,
      amount: txAmount,
      category,
      fromAccountId: transactionData.fromAccountId,
      date: Timestamp.fromDate(new Date(transactionData.date)),
      description,
      createdAt: Timestamp.now(),
    });

    await updateDoc(accountRef, { balance: newBalance });

    // Record rate limit hit
    recordTransaction(userId);

    return { id: docRef.id, ...transactionData };
  }
};

// Multi-account split transfer
export const createSplitTransfer = async (userId, splitData) => {
  if (!userId) throw new Error("User ID is required");

  // Rate limit check
  const rateCheck = checkTransactionRate(userId);
  if (!rateCheck.allowed) {
    throw new Error(
      rateCheck.error || `Too many transactions. Please wait ${formatCooldown(rateCheck.retryAfterMs)} before adding more.`
    );
  }

  const transactionsRef = collection(db, "users", userId, "transactions");

  // Validate all amounts
  for (const split of splitData.splits) {
    const check = validateAmount(split.amount);
    if (!check.valid) throw new Error(check.error);
  }

  // Fetch ALL accounts concurrently instead of sequential loop
  const accountFetches = splitData.splits.map((split) =>
    getDoc(doc(db, "users", userId, "accounts", split.fromAccountId))
  );
  const toAccountRef = doc(
    db,
    "users",
    userId,
    "accounts",
    splitData.toAccountId
  );
  accountFetches.push(getDoc(toAccountRef));

  const accountDocs = await Promise.all(accountFetches);
  const toAccountDoc = accountDocs.pop();

  // Validate all source balances
  for (let i = 0; i < splitData.splits.length; i++) {
    const split = splitData.splits[i];
    const accountDoc = accountDocs[i];
    const balance = accountDoc.data().balance || 0;
    const splitAmount = Number(split.amount);
    if (balance < splitAmount) {
      const accountName = accountDoc.data().name || split.fromAccountId;
      throw new Error(
        `Insufficient balance in "${accountName}"! Has ${balance.toFixed(2)} but needs ${splitAmount.toFixed(2)}.`
      );
    }
  }

  // All checks passed — apply in a batch
  const batch = writeBatch(db);
  const docIds = [];
  let toBalance = toAccountDoc.data().balance || 0;
  const sanitizedDesc = sanitizeString(splitData.description || "");

  for (let i = 0; i < splitData.splits.length; i++) {
    const split = splitData.splits[i];
    const splitAmount = Number(split.amount);
    const fromAccountRef = doc(
      db,
      "users",
      userId,
      "accounts",
      split.fromAccountId
    );
    const fromBalance = accountDocs[i].data().balance || 0;

    batch.update(fromAccountRef, { balance: fromBalance - splitAmount });
    toBalance += splitAmount;

    const docRef = doc(transactionsRef);
    docIds.push(docRef.id);
    batch.set(docRef, {
      type: "transfer",
      amount: splitAmount,
      fromAccountId: split.fromAccountId,
      toAccountId: splitData.toAccountId,
      date: Timestamp.fromDate(new Date(splitData.date)),
      description: sanitizedDesc,
      category: "Transfer (Split)",
      createdAt: Timestamp.now(),
    });
  }

  batch.update(toAccountRef, { balance: toBalance });
  await batch.commit();

  // Record rate limit count matching number of generated transfers
  recordTransaction(userId, splitData.splits.length);

  return docIds;
};

// ─── PAGINATED TRANSACTIONS ────────────────────────────────────
const DEFAULT_PAGE_SIZE = 25;

export const getUserTransactionsPaginated = async (
  userId,
  filters = {},
  pageSize = DEFAULT_PAGE_SIZE,
  lastDoc = null
) => {
  if (!userId) return { transactions: [], lastDoc: null, hasMore: false };

  try {
    const transactionsRef = collection(db, "users", userId, "transactions");

    // Build query with pagination
    const constraints = [orderBy("date", "desc"), firestoreLimit(pageSize + 1)];
    if (lastDoc) {
      constraints.push(startAfter(lastDoc));
    }

    const q = query(transactionsRef, ...constraints);
    const querySnapshot = await getDocs(q);

    let transactions = querySnapshot.docs.slice(0, pageSize).map((doc) => ({
      id: doc.id,
      ...doc.data(),
      date: doc.data().date?.toDate() || new Date(),
      amount: doc.data().amount || 0,
    }));

    const hasMore = querySnapshot.docs.length > pageSize;
    const newLastDoc = querySnapshot.docs[pageSize - 1] || null;

    // Client-side filters (for filters not supported by Firestore composite indexes)
    if (filters.type && filters.type !== "all") {
      transactions = transactions.filter((t) => t.type === filters.type);
    }

    if (filters.accountId) {
      transactions = transactions.filter(
        (t) =>
          t.fromAccountId === filters.accountId ||
          t.toAccountId === filters.accountId
      );
    }

    return { transactions, lastDoc: newLastDoc, hasMore };
  } catch (error) {
    console.error("Error getting transactions:", error);
    return { transactions: [], lastDoc: null, hasMore: false };
  }
};

// Backward-compatible: returns flat array (used by Dashboard, Transactions, Accounts)
export const getUserTransactions = async (userId, filters = {}) => {
  const result = await getUserTransactionsPaginated(userId, filters, 500);
  return result.transactions;
};

export const updateTransaction = async (userId, transactionId, updates) => {
  if (!userId || !transactionId)
    throw new Error("User ID and Transaction ID are required");

  const transactionRef = doc(
    db,
    "users",
    userId,
    "transactions",
    transactionId
  );
  const txDoc = await getDoc(transactionRef);
  if (!txDoc.exists()) {
    throw new Error("Transaction not found");
  }
  const oldTx = txDoc.data();

  // Validate amount if provided
  let newAmount = oldTx.amount;
  if (updates.amount !== undefined) {
    const amountCheck = validateAmount(updates.amount);
    if (!amountCheck.valid) throw new Error(amountCheck.error);
    newAmount = amountCheck.value;
  }

  // Validate type
  const newType = updates.type || oldTx.type;
  if (!validateTransactionType(newType)) {
    throw new Error("Invalid transaction type");
  }

  const newFromAccountId = updates.fromAccountId || oldTx.fromAccountId;
  const newToAccountId =
    newType === "transfer"
      ? updates.toAccountId !== undefined
        ? updates.toAccountId
        : oldTx.toAccountId
      : null;

  if (newType === "transfer") {
    if (!newFromAccountId || !newToAccountId) {
      throw new Error("Transfer requires both source and destination accounts");
    }
    if (newFromAccountId === newToAccountId) {
      throw new Error("Source and destination accounts must be different");
    }
  }

  // Sanitize text fields
  const description =
    updates.description !== undefined
      ? sanitizeString(updates.description)
      : oldTx.description || "";
  const category =
    newType === "transfer"
      ? "Transfer"
      : updates.category !== undefined
      ? sanitizeString(updates.category)
      : oldTx.category || "Other";

  const newDate = updates.date
    ? new Date(updates.date)
    : oldTx.date?.toDate?.() || new Date();

  // Check if balance adjustment is needed
  const financialFieldsChanged =
    newAmount !== oldTx.amount ||
    newType !== oldTx.type ||
    newFromAccountId !== oldTx.fromAccountId ||
    newToAccountId !== (oldTx.toAccountId || null);

  if (!financialFieldsChanged) {
    // Only metadata changed (description, category, date)
    const updatePayload = {
      description,
      category,
      date: Timestamp.fromDate(newDate),
      updatedAt: Timestamp.now(),
    };
    await updateDoc(transactionRef, updatePayload);
    return { id: transactionId, ...oldTx, ...updatePayload, date: newDate };
  }

  // Collect all affected accounts
  const affectedAccountIds = [
    ...new Set(
      [
        oldTx.fromAccountId,
        oldTx.toAccountId,
        newFromAccountId,
        newToAccountId,
      ].filter(Boolean)
    ),
  ];

  // Fetch all affected accounts concurrently
  const accountSnaps = await Promise.all(
    affectedAccountIds.map((accId) =>
      getDoc(doc(db, "users", userId, "accounts", accId))
    )
  );

  const accountMap = {};
  accountSnaps.forEach((snap, idx) => {
    const accId = affectedAccountIds[idx];
    if (snap.exists()) {
      accountMap[accId] = {
        name: snap.data().name || accId,
        balance: snap.data().balance || 0,
      };
    } else {
      accountMap[accId] = { name: accId, balance: 0 };
    }
  });

  // Calculate balance deltas for each account
  const delta = {};
  affectedAccountIds.forEach((accId) => {
    delta[accId] = 0;
  });

  // 1. Revert old transaction
  if (oldTx.type === "income" && oldTx.fromAccountId) {
    delta[oldTx.fromAccountId] -= oldTx.amount;
  } else if (oldTx.type === "expense" && oldTx.fromAccountId) {
    delta[oldTx.fromAccountId] += oldTx.amount;
  } else if (oldTx.type === "transfer") {
    if (oldTx.fromAccountId) delta[oldTx.fromAccountId] += oldTx.amount;
    if (oldTx.toAccountId) delta[oldTx.toAccountId] -= oldTx.amount;
  }

  // 2. Apply new transaction
  if (newType === "income") {
    delta[newFromAccountId] += newAmount;
  } else if (newType === "expense") {
    delta[newFromAccountId] -= newAmount;
  } else if (newType === "transfer") {
    delta[newFromAccountId] -= newAmount;
    delta[newToAccountId] += newAmount;
  }

  // 3. Balance guard check: ensure no account balance becomes negative
  for (const accId of affectedAccountIds) {
    const currentBal = accountMap[accId]?.balance || 0;
    const finalBal = currentBal + (delta[accId] || 0);
    if (finalBal < 0 && (accId === newFromAccountId || delta[accId] < 0)) {
      const accName = accountMap[accId]?.name || "Account";
      throw new Error(
        `Insufficient balance in "${accName}"! Action would reduce balance from ${currentBal.toFixed(2)} to ${finalBal.toFixed(2)}.`
      );
    }
  }

  // 4. Batch commit account balance updates and transaction update
  const batch = writeBatch(db);

  for (const accId of affectedAccountIds) {
    if (delta[accId] !== 0) {
      const accRef = doc(db, "users", userId, "accounts", accId);
      const newBal = (accountMap[accId]?.balance || 0) + delta[accId];
      batch.update(accRef, { balance: newBal });
    }
  }

  const txUpdatePayload = {
    type: newType,
    amount: newAmount,
    category,
    fromAccountId: newFromAccountId,
    toAccountId: newType === "transfer" ? newToAccountId : null,
    date: Timestamp.fromDate(newDate),
    description,
    updatedAt: Timestamp.now(),
  };

  batch.update(transactionRef, txUpdatePayload);
  await batch.commit();

  return { id: transactionId, ...txUpdatePayload, date: newDate };
};

export const deleteTransaction = async (userId, transactionId) => {
  if (!userId || !transactionId)
    throw new Error("User ID and Transaction ID are required");

  const transactionRef = doc(
    db,
    "users",
    userId,
    "transactions",
    transactionId
  );
  const transactionDoc = await getDoc(transactionRef);

  if (!transactionDoc.exists()) {
    throw new Error("Transaction not found");
  }

  const transaction = transactionDoc.data();

  if (transaction.type === "transfer") {
    const fromAccountRef = doc(
      db,
      "users",
      userId,
      "accounts",
      transaction.fromAccountId
    );
    const toAccountRef = doc(
      db,
      "users",
      userId,
      "accounts",
      transaction.toAccountId
    );

    // Fetch both accounts concurrently
    const [fromAccount, toAccount] = await Promise.all([
      getDoc(fromAccountRef),
      getDoc(toAccountRef),
    ]);

    try {
      if (fromAccount.exists()) {
        await setDoc(
          fromAccountRef,
          {
            balance: (fromAccount.data().balance || 0) + transaction.amount,
          },
          { merge: true }
        );
      }
      if (toAccount.exists()) {
        await setDoc(
          toAccountRef,
          {
            balance: (toAccount.data().balance || 0) - transaction.amount,
          },
          { merge: true }
        );
      }
    } catch {
      // Balance revert failed (deleted/missing account)
    }
  } else {
    const accountRef = doc(
      db,
      "users",
      userId,
      "accounts",
      transaction.fromAccountId
    );
    try {
      const account = await getDoc(accountRef);
      if (account.exists()) {
        const adjustment =
          transaction.type === "income" ? -transaction.amount : transaction.amount;
        await setDoc(
          accountRef,
          {
            balance: (account.data().balance || 0) + adjustment,
          },
          { merge: true }
        );
      }
    } catch {
      // Ignore missing account on balance revert
    }
  }

  // Soft-delete to user trash & global mirror
  const trashPayload = {
    originalId: transactionId,
    itemType: "transaction",
    data: transaction,
    userId,
    title: transaction.description || transaction.category || "Transaction",
    amount: Number(transaction.amount) || 0,
    type: transaction.type || "expense",
    category: transaction.category || "General",
    deletedAt: Timestamp.now(),
    expiresAt: Timestamp.fromDate(new Date(Date.now() + 30 * 24 * 60 * 60 * 1000)),
  };

  try {
    await setDoc(doc(db, "users", userId, "trash", transactionId), trashPayload);
    await setDoc(doc(db, "trash", `${userId}_${transactionId}`), trashPayload);
  } catch {
    // Ignore secondary trash write error
  }

  await deleteDoc(transactionRef);
};

export const batchUpdateBalances = async (userId, operations) => {
  if (!userId) throw new Error("User ID is required");

  const batch = writeBatch(db);

  for (const op of operations) {
    const accountRef = doc(db, "users", userId, "accounts", op.accountId);
    batch.update(accountRef, { balance: op.newBalance });
  }

  await batch.commit();
};
