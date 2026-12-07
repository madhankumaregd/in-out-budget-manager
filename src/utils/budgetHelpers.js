export const CATEGORY_CHART_COLORS = [
  "#EF4444",
  "#2563EB",
  "#DC2626",
  "#1D4ED8",
  "#F87171",
  "#60A5FA",
  "#B91C1C",
  "#1E40AF",
];

/**
 * Checks whether a transaction represents an account's initial/opening balance,
 * which adjusts starting balance rather than counting as earned income.
 */
export const isInitialBalanceTx = (t) => {
  if (!t) return false;
  const cat = (t.category || "").toLowerCase().trim();
  const desc = (t.description || "").toLowerCase().trim();
  return (
    cat === "initial balance" ||
    cat === "opening balance" ||
    cat === "initial" ||
    cat === "initial value" ||
    desc === "initial balance" ||
    desc === "opening balance" ||
    desc === "initial account balance" ||
    desc === "initial value" ||
    desc === "account initial balance"
  );
};

/**
 * Returns true if transaction `t` falls within the calendar month of `monthDate`.
 */
export const isTransactionInMonth = (t, monthDate) => {
  if (!t || !t.date || !monthDate) return false;
  const d = new Date(t.date);
  return (
    d.getFullYear() === monthDate.getFullYear() &&
    d.getMonth() === monthDate.getMonth()
  );
};

/**
 * Computes compact human-readable numbers for chart axes and bar labels.
 */
export const formatShortValue = (val) => {
  if (!val || val === 0) return "";
  if (val >= 10000000) return `${(val / 10000000).toFixed(1)}Cr`;
  if (val >= 100000) return `${(val / 100000).toFixed(1)}L`;
  if (val >= 1000) {
    const k = val / 1000;
    return `${k % 1 === 0 ? k.toFixed(0) : k.toFixed(1)}K`;
  }
  return `${Math.round(val)}`;
};

/**
 * Calculates daily closing account balance history for targetMonth.
 * For the current calendar month, points start at Day 1 and end on TODAY's date
 * at the right edge, automatically adding a new day as each calendar day passes.
 */
export const getAccountBalanceHistory = (
  accountId,
  currentBalance,
  transactions = [],
  targetMonth = new Date()
) => {
  const now = new Date();
  const year = targetMonth.getFullYear();
  const month = targetMonth.getMonth();
  const isCurrentMonth = year === now.getFullYear() && month === now.getMonth();
  const daysInMonth = new Date(year, month + 1, 0).getDate();
  const endDay = isCurrentMonth ? Math.min(Math.max(now.getDate(), 1), daysInMonth) : daysInMonth;

  const accountTransactions = transactions.filter(
    (t) => t.fromAccountId === accountId || t.toAccountId === accountId
  );

  const signedEffect = (t) => {
    const amt = Number(t.amount) || 0;
    if (t.type === "income") return amt;
    if (t.type === "expense") return -amt;
    if (t.type === "transfer") {
      if (t.fromAccountId === accountId && t.toAccountId === accountId) return 0;
      if (t.toAccountId === accountId) return amt;
      if (t.fromAccountId === accountId) return -amt;
    }
    return 0;
  };

  const endCutoff = new Date(year, month, endDay, 23, 59, 59, 999);
  let running = Number(currentBalance) || 0;
  accountTransactions.forEach((t) => {
    if (t.date && new Date(t.date) > endCutoff) {
      running -= signedEffect(t);
    }
  });

  const dailyDelta = {};
  accountTransactions.forEach((t) => {
    if (!t.date) return;
    const d = new Date(t.date);
    if (d.getFullYear() === year && d.getMonth() === month && d.getDate() <= endDay) {
      const day = d.getDate();
      dailyDelta[day] = (dailyDelta[day] || 0) + signedEffect(t);
    }
  });

  const closingByDay = new Array(endDay + 1).fill(running);
  for (let d = endDay; d >= 1; d--) {
    closingByDay[d] = running;
    running -= dailyDelta[d] || 0;
  }
  const startOfDay1 = running;

  if (endDay === 1) {
    return [
      { date: new Date(year, month, 1, 0, 0, 0), balance: startOfDay1, label: "Start" },
      { date: new Date(year, month, 1, 23, 59, 59), balance: closingByDay[1], label: `${month + 1}/1` },
    ];
  }

  const points = [];
  for (let d = 1; d <= endDay; d++) {
    points.push({
      date: new Date(year, month, d, 12, 0, 0),
      balance: closingByDay[d],
      label: `${month + 1}/${d}`,
    });
  }
  return points;
};
