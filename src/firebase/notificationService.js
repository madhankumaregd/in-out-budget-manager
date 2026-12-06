import {
  collection,
  doc,
  getDocs,
  getDoc,
  updateDoc,
  deleteDoc,
  query,
  orderBy,
  limit,
  writeBatch,
  Timestamp,
  onSnapshot,
} from "firebase/firestore";
import { db } from "./firebase";
import { isInitialBalanceTx } from "../utils/budgetHelpers";

/**
 * Request browser desktop notification permission
 */
export const requestBrowserNotificationPermission = async () => {
  if (typeof window !== "undefined" && "Notification" in window) {
    try {
      if (Notification.permission === "default") {
        const permission = await Notification.requestPermission();
        return permission === "granted";
      }
      return Notification.permission === "granted";
    } catch (e) {
      console.warn("Notification permission error:", e);
      return false;
    }
  }
  return false;
};

/**
 * Show native browser desktop notification if permitted
 */
export const showBrowserNotification = (title, body, tag) => {
  if (
    typeof window !== "undefined" &&
    "Notification" in window &&
    Notification.permission === "granted"
  ) {
    try {
      new Notification(title, {
        body,
        icon: "/favicon.ico",
        tag: tag || "in-and-out-notification",
      });
    } catch (e) {
      console.warn("Error firing desktop notification:", e);
    }
  }
};

/**
 * Stream real-time notifications for a user, newest first
 */
export const streamNotifications = (userId, onUpdate, onError) => {
  if (!userId) return () => {};

  const notifsRef = collection(db, "users", userId, "notifications");
  const q = query(notifsRef, orderBy("createdAt", "desc"), limit(200));

  return onSnapshot(
    q,
    (snapshot) => {
      const items = snapshot.docs.map((d) => {
        const data = d.data();
        let parsedDate = new Date();
        if (data.createdAt instanceof Timestamp) {
          parsedDate = data.createdAt.toDate();
        } else if (data.createdAt?.seconds) {
          parsedDate = new Date(data.createdAt.seconds * 1000);
        } else if (typeof data.createdAt === "string") {
          parsedDate = new Date(data.createdAt);
        }

        return {
          id: d.id,
          ...data,
          createdAt: parsedDate,
        };
      });
      onUpdate(items);
    },
    (err) => {
      console.warn("Notifications listener error:", err);
      if (onError) onError(err);
    }
  );
};

/**
 * Mark a single notification as read
 */
export const markNotificationAsRead = async (userId, notificationId) => {
  if (!userId || !notificationId) return;
  try {
    const docRef = doc(db, "users", userId, "notifications", notificationId);
    await updateDoc(docRef, { read: true });
  } catch (e) {
    console.error("Error marking notification read:", e);
  }
};

/**
 * Mark all user notifications as read
 */
export const markAllNotificationsAsRead = async (userId) => {
  if (!userId) return;
  try {
    const notifsRef = collection(db, "users", userId, "notifications");
    const snap = await getDocs(notifsRef);
    const unreadDocs = snap.docs.filter((d) => !d.data().read);
    if (unreadDocs.length === 0) return;

    const batch = writeBatch(db);
    unreadDocs.forEach((d) => {
      batch.update(d.ref, { read: true });
    });
    await batch.commit();
  } catch (e) {
    console.error("Error marking all read:", e);
  }
};

/**
 * Delete a single notification
 */
export const deleteNotification = async (userId, notificationId) => {
  if (!userId || !notificationId) return;
  try {
    const docRef = doc(db, "users", userId, "notifications", notificationId);
    await deleteDoc(docRef);
  } catch (e) {
    console.error("Error deleting notification:", e);
  }
};

/**
 * Clear all notifications
 */
export const clearAllNotifications = async (userId) => {
  if (!userId) return;
  try {
    const notifsRef = collection(db, "users", userId, "notifications");
    const snap = await getDocs(query(notifsRef, limit(100)));
    if (snap.empty) return;

    const batch = writeBatch(db);
    snap.docs.forEach((d) => {
      batch.delete(d.ref);
    });
    await batch.commit();
  } catch (e) {
    console.error("Error clearing notifications:", e);
  }
};

/**
 * Evaluate user accounts & transactions to generate intelligent alerts
 */
let lastEvaluationTime = 0;

export const evaluateAndSyncNotifications = async (
  userId,
  accounts = [],
  transactions = [],
  currencySymbol = "₹"
) => {
  if (!userId) return;

  // Rate-limit evaluation in browser session to at most once every 15s
  const nowMs = Date.now();
  if (nowMs - lastEvaluationTime < 15000) return;
  lastEvaluationTime = nowMs;

  const now = new Date();
  const yyyy = now.getFullYear();
  const mm = String(now.getMonth() + 1).padStart(2, "0");
  const dd = String(now.getDate()).padStart(2, "0");
  const todayStr = `${yyyy}-${mm}-${dd}`;
  const isSaturday = now.getDay() === 6;
  const batch = writeBatch(db);
  let hasWrites = false;

  // 1. WEEKLY LOW BALANCE (< 1000): Saturdays at 11:00 AM
  if (isSaturday && now.getHours() >= 11) {
    const lowAccounts = accounts.filter((acc) => Number(acc.balance) < 1000);
    if (lowAccounts.length > 0) {
      const docId = `weekly_low_bal_${todayStr}`;
      const docRef = doc(db, "users", userId, "notifications", docId);
      const snap = await getDoc(docRef);

      if (!snap.exists()) {
        const title = "Low Balance Alert";
        const message =
          lowAccounts.length === 1
            ? `${lowAccounts[0].name} balance is ${currencySymbol}${Number(lowAccounts[0].balance).toFixed(2)}, below ${currencySymbol} 1,000.`
            : `${lowAccounts.length} accounts below ${currencySymbol} 1,000: ${lowAccounts
                .map((a) => `${a.name} (${currencySymbol}${Number(a.balance).toFixed(2)})`)
                .join(", ")}.`;
        const scheduledAt = new Date(yyyy, now.getMonth(), now.getDate(), 11, 0, 0);

        batch.set(docRef, {
          title,
          message,
          type: "weekly_low_balance",
          severity: "warning",
          read: false,
          createdAt: Timestamp.fromDate(scheduledAt),
          metadata: {
            date: todayStr,
            accountCount: lowAccounts.length,
            threshold: 1000,
          },
        });
        hasWrites = true;
        showBrowserNotification(title, message, docId);
      }
    }
  }

  // 2. WEEKLY SUMMARY: Saturdays at 9:00 PM
  if (isSaturday && now.getHours() >= 21) {
    const dayOfWeek = now.getDay(); // 0 = Sun ... 6 = Sat
    const weekStart = new Date(yyyy, now.getMonth(), now.getDate() - dayOfWeek);
    const weekEnd = new Date(weekStart.getFullYear(), weekStart.getMonth(), weekStart.getDate() + 7);

    const weekTxs = transactions.filter((t) => {
      const d = new Date(t.date);
      return d >= weekStart && d < weekEnd;
    });

    const earned = weekTxs
      .filter((t) => t.type === "income" && !isInitialBalanceTx(t))
      .reduce((sum, t) => sum + (Number(t.amount) || 0), 0);
    const spent = weekTxs
      .filter((t) => t.type === "expense")
      .reduce((sum, t) => sum + (Number(t.amount) || 0), 0);
    const netFlow = earned - spent;
    const netSign = netFlow >= 0 ? "+" : "-";
    const message = `Earned: ${currencySymbol}${earned.toFixed(2)}, Spent: ${currencySymbol}${spent.toFixed(2)}, Net flow: ${netSign}${currencySymbol}${Math.abs(netFlow).toFixed(2)}`;

    const summaryDocId = `weekly_summary_${todayStr}`;
    const summaryDocRef = doc(db, "users", userId, "notifications", summaryDocId);
    const snap = await getDoc(summaryDocRef);
    const scheduledAt = new Date(yyyy, now.getMonth(), now.getDate(), 21, 0, 0);

    if (!snap.exists()) {
      const title = "This Week Summary";
      batch.set(summaryDocRef, {
        title,
        message,
        type: "weekly_summary",
        severity: "info",
        read: false,
        createdAt: Timestamp.fromDate(scheduledAt),
        metadata: {
          date: todayStr,
          txCount: weekTxs.length,
          earned,
          spent,
          netFlow,
        },
      });
      hasWrites = true;
      showBrowserNotification(title, message, summaryDocId);
    } else {
      const existingData = snap.data();
      const prevCount = existingData?.metadata?.txCount || 0;
      if (prevCount !== weekTxs.length) {
        batch.update(summaryDocRef, {
          message,
          "metadata.txCount": weekTxs.length,
          "metadata.earned": earned,
          "metadata.spent": spent,
          "metadata.netFlow": netFlow,
        });
        hasWrites = true;
      }
    }
  }

  if (hasWrites) {
    try {
      await batch.commit();
    } catch (e) {
      console.warn("Failed to commit notification batch:", e);
    }
  }
};

