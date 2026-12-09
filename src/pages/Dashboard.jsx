import { useState, useEffect, useRef, useCallback, lazy, Suspense } from "react";
import { useAuth } from "../contexts/AuthContext";
import { useTheme } from "../contexts/ThemeContext";
import {
  getUserAccounts,
  createAccount,
  getUserTransactions,
  createTransaction,
} from "../firebase/firestoreService";
import { evaluateAndSyncNotifications } from "../firebase/notificationService";
import {
  Tooltip,
  ResponsiveContainer,
  PieChart,
  Pie,
  Cell,
} from "recharts";
import { motion, AnimatePresence } from "framer-motion";
import {
  Plus,
  TrendingUp,
  TrendingDown,
  Wallet,
  ArrowUpCircle,
  ArrowDownCircle,
  RefreshCw,
  Loader,
  Shield,
  ChevronLeft,
  ChevronRight,
  Building,
  CreditCard,
} from "lucide-react";
import MonthlySummaryChart from "../components/MonthlySummaryChart";
const AddAccountModal = lazy(() => import("../components/AddAccountModal"));
const AddTransactionModal = lazy(() => import("../components/AddTransactionModal"));
const TransferModal = lazy(() => import("../components/TransferModal"));
const DashboardDetailModal = lazy(() => import("../components/DashboardDetailModal"));
const CategorySpendingModal = lazy(() => import("../components/CategorySpendingModal"));
const MonthlySummaryModal = lazy(() => import("../components/MonthlySummaryModal"));
const AccountDetailModal = lazy(() => import("../components/AccountDetailModal"));
import {
  CATEGORY_CHART_COLORS,
  isInitialBalanceTx,
  isTransactionInMonth,
} from "../utils/budgetHelpers";
import toast from "react-hot-toast";

const Dashboard = () => {
  const { currentUser, userProfile, currencySymbol, isAdmin } = useAuth();
  const { isDark } = useTheme();
  const [accounts, setAccounts] = useState([]);
  const [transactions, setTransactions] = useState([]);
  const [loading, setLoading] = useState(true);
  const [showAddAccount, setShowAddAccount] = useState(false);
  const [showAddIncome, setShowAddIncome] = useState(false);
  const [showAddExpense, setShowAddExpense] = useState(false);
  const [showTransfer, setShowTransfer] = useState(false);
  const [detailMode, setDetailMode] = useState(null);
  const [showCategoryModal, setShowCategoryModal] = useState(false);
  const [showMonthlySummaryModal, setShowMonthlySummaryModal] = useState(false);
  const [selectedDetailAccount, setSelectedDetailAccount] = useState(null);
  const [statsMonth, setStatsMonth] = useState(() => {
    const n = new Date();
    return new Date(n.getFullYear(), n.getMonth(), 1);
  });
  const statsTouchStartX = useRef(null);

  const fetchData = useCallback(async () => {
    if (!currentUser) return;
    try {
      const [accountsData, transactionsData] = await Promise.all([
        getUserAccounts(currentUser.uid),
        getUserTransactions(currentUser.uid),
      ]);
      setAccounts(accountsData || []);
      setTransactions(transactionsData || []);
      evaluateAndSyncNotifications(
        currentUser.uid,
        accountsData || [],
        transactionsData || [],
        currencySymbol
      );
    } catch (error) {
      console.error("Error loading data:", error);
      toast.error("Failed to load data");
    } finally {
      setLoading(false);
    }
  }, [currentUser, currencySymbol]);

  useEffect(() => {
    const init = async () => {
      await fetchData();
    };
    init();
  }, [fetchData]);

  const handleAddAccount = async (accountData) => {
    if (!currentUser) return;
    try {
      await createAccount(currentUser.uid, accountData);
      await fetchData();
      toast.success("Account created successfully!");
    } catch (error) {
      console.error("Error adding account:", error);
      toast.error("Failed to create account");
    }
  };

  const handleAddTransaction = async (transactionData) => {
    if (!currentUser) return;
    try {
      await createTransaction(currentUser.uid, transactionData);
      await fetchData();
      toast.success("Transaction added successfully!");
    } catch (error) {
      console.error("Error adding transaction:", error);
      toast.error(error?.message || "Failed to add transaction");
      throw error;
    }
  };

  const totalBalance = accounts.reduce(
    (sum, acc) => sum + (acc.balance || 0),
    0
  );

  const now = new Date();
  const currentMonthShort = now.toLocaleString("en-US", { month: "short" });
  const currentMonthTitle = now.toLocaleString("en-US", {
    month: "long",
    year: "numeric",
  });

  const currentMonthTransactions = transactions.filter((t) =>
    isTransactionInMonth(t, now)
  );
  const currentMonthIncomeTxs = currentMonthTransactions.filter(
    (t) => t.type === "income" && !isInitialBalanceTx(t)
  );
  const currentMonthExpenseTxs = currentMonthTransactions.filter(
    (t) => t.type === "expense"
  );

  const totalIncome = currentMonthIncomeTxs.reduce(
    (sum, t) => sum + (t.amount || 0),
    0
  );
  const totalExpense = currentMonthExpenseTxs.reduce(
    (sum, t) => sum + (t.amount || 0),
    0
  );

  const isStatsCurrentMonth =
    statsMonth.getFullYear() === now.getFullYear() &&
    statsMonth.getMonth() === now.getMonth();
  const statsMonthShort =
    statsMonth.getFullYear() === now.getFullYear()
      ? statsMonth.toLocaleString("en-US", { month: "short" })
      : `${statsMonth.toLocaleString("en-US", { month: "short" })} '${String(
          statsMonth.getFullYear() % 100
        ).padStart(2, "0")}`;

  const statsMonthTransactions = transactions.filter((t) =>
    isTransactionInMonth(t, statsMonth)
  );
  const statsIncomeTxs = statsMonthTransactions.filter(
    (t) => t.type === "income" && !isInitialBalanceTx(t)
  );
  const statsExpenseTxs = statsMonthTransactions.filter(
    (t) => t.type === "expense"
  );
  const statsIncome = statsIncomeTxs.reduce(
    (sum, t) => sum + (t.amount || 0),
    0
  );
  const statsExpense = statsExpenseTxs.reduce(
    (sum, t) => sum + (t.amount || 0),
    0
  );

  const categoryData = currentMonthExpenseTxs
    .filter((t) => t.category)
    .reduce((acc, t) => {
      acc[t.category] = (acc[t.category] || 0) + (t.amount || 0);
      return acc;
    }, {});

  const pieData = Object.entries(categoryData)
    .map(([name, value]) => ({ name, value }))
    .sort((a, b) => b.value - a.value);

  const getAccountIcon = (type) => {
    if (type === "bank") return Building;
    if (type === "credit_card") return CreditCard;
    return Wallet;
  };

  if (loading) {
    return (
      <div className="flex items-center justify-center min-h-[70vh]">
        <Loader className="w-10 h-10 text-blue-600 dark:text-blue-400 animate-spin" />
      </div>
    );
  }

  return (
    <div className="min-h-screen bg-[#F6F7F9] dark:bg-[#0D1117] pb-24 md:pb-8 transition-colors">
      <div className="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8 py-5 md:py-8">
        {/* Welcome Header (matches Mobile App) */}
        <motion.div
          initial={{ opacity: 0, y: -12 }}
          animate={{ opacity: 1, y: 0 }}
          className="mb-5 md:mb-7"
        >
          <p className="text-xs sm:text-sm font-medium text-slate-500 dark:text-slate-400">
            Welcome back,
          </p>
          <div className="flex flex-wrap items-center gap-2 mt-0.5">
            <h1 className="text-2xl md:text-3xl font-bold font-display text-slate-900 dark:text-slate-100 tracking-tight">
              {userProfile?.displayName || "User"}
            </h1>
            {isAdmin && (
              <span className="inline-flex items-center px-2.5 py-0.5 rounded-full text-xs font-semibold bg-blue-50 dark:bg-blue-500/15 text-blue-700 dark:text-blue-400 border border-blue-200 dark:border-blue-500/30">
                <Shield className="w-3.5 h-3.5 mr-1" />
                Admin
              </span>
            )}
          </div>
        </motion.div>

        {/* Stats Month Banner (when viewing past/future month) */}
        {!isStatsCurrentMonth && (
          <div className="flex flex-wrap items-center justify-between gap-2 mb-3 px-1">
            <div className="flex items-center gap-2 text-sm font-semibold text-slate-700 dark:text-slate-200">
              <button
                onClick={() =>
                  setStatsMonth(
                    (m) => new Date(m.getFullYear(), m.getMonth() - 1, 1)
                  )
                }
                className="p-1.5 rounded-lg bg-white dark:bg-[#161B22] border border-slate-200 dark:border-[#272E3A] hover:bg-slate-100 dark:hover:bg-[#1E2530] transition"
                title="Previous Month"
              >
                <ChevronLeft className="w-4 h-4" />
              </button>
              <span>
                {statsMonth.toLocaleString("en-US", {
                  month: "long",
                  year: "numeric",
                })}
              </span>
              <button
                onClick={() =>
                  setStatsMonth(
                    (m) => new Date(m.getFullYear(), m.getMonth() + 1, 1)
                  )
                }
                className="p-1.5 rounded-lg bg-white dark:bg-[#161B22] border border-slate-200 dark:border-[#272E3A] hover:bg-slate-100 dark:hover:bg-[#1E2530] transition"
                title="Next Month"
              >
                <ChevronRight className="w-4 h-4" />
              </button>
            </div>
            <button
              onClick={() =>
                setStatsMonth(new Date(now.getFullYear(), now.getMonth(), 1))
              }
              className="text-xs font-semibold text-blue-600 dark:text-blue-400 bg-blue-50 dark:bg-blue-500/15 hover:bg-blue-100 dark:hover:bg-blue-500/25 px-3 py-1 rounded-lg transition"
            >
              Jump to Current Month
            </button>
          </div>
        )}

        {/* Mobile Hero Card + Tonal Pair (matches Mobile App) / Desktop 3-Column Row */}
        <div
          className="grid grid-cols-2 md:grid-cols-3 gap-3 sm:gap-5 mb-6 md:mb-8"
          onTouchStart={(e) => {
            statsTouchStartX.current = e.touches[0].clientX;
          }}
          onTouchEnd={(e) => {
            if (statsTouchStartX.current === null) return;
            const deltaX = e.changedTouches[0].clientX - statsTouchStartX.current;
            statsTouchStartX.current = null;
            if (deltaX > 50) {
              setStatsMonth(
                (m) => new Date(m.getFullYear(), m.getMonth() - 1, 1)
              );
            } else if (deltaX < -50) {
              setStatsMonth(
                (m) => new Date(m.getFullYear(), m.getMonth() + 1, 1)
              );
            }
          }}
        >
          {/* Total Balance Hero Card (spans full 2 cols on mobile, 1 col on desktop) */}
          <motion.div
            whileHover={{ scale: 1.01, y: -2 }}
            whileTap={{ scale: 0.99 }}
            onClick={() => setDetailMode("accounts")}
            className="col-span-2 md:col-span-1 bg-gradient-to-br from-[#1D4ED8] to-[#2563EB] dark:from-[#172554] dark:to-[#1E3A8A] rounded-2xl border border-blue-700/80 dark:border-blue-900/60 shadow-md p-5 md:p-6 text-white cursor-pointer hover:shadow-lg transition-all"
          >
            <div className="flex items-center justify-between mb-3">
              <div className="w-10 h-10 rounded-xl bg-white/15 flex items-center justify-center">
                <Wallet className="w-5 h-5 text-white" />
              </div>
              <span className="text-xs md:text-sm font-semibold text-blue-100">
                Total Balance
              </span>
            </div>
            <p className="text-3xl md:text-4xl font-extrabold font-display tabular-nums tracking-tight truncate">
              {currencySymbol}
              {totalBalance.toLocaleString("en-IN")}
            </p>
            <p className="text-xs md:text-sm text-blue-100 mt-1.5">
              Across {accounts.length}{" "}
              {accounts.length === 1 ? "account" : "accounts"}
            </p>
          </motion.div>

          {/* Income Tonal Card */}
          <motion.div
            whileHover={{ scale: 1.01, y: -2 }}
            whileTap={{ scale: 0.99 }}
            onClick={() => setDetailMode("income")}
            className="bg-white dark:bg-[#161B22] rounded-2xl border border-slate-200/80 dark:border-[#272E3A] shadow-xs p-4 sm:p-5 md:p-6 cursor-pointer hover:shadow-md transition-all"
          >
            <div className="flex items-center justify-between mb-2.5 md:mb-3">
              <div className="w-9 h-9 md:w-10 md:h-10 rounded-xl bg-emerald-50 dark:bg-emerald-500/15 flex items-center justify-center">
                <TrendingUp className="w-4 h-4 md:w-5 md:h-5 text-emerald-700 dark:text-emerald-400" />
              </div>
              <span className="text-xs md:text-sm font-semibold text-slate-600 dark:text-slate-300 truncate ml-1">
                Income ({statsMonthShort})
              </span>
            </div>
            <p className="text-lg sm:text-2xl md:text-3xl font-bold font-display tabular-nums text-emerald-700 dark:text-emerald-400 truncate">
              +{currencySymbol}
              {statsIncome.toLocaleString("en-IN")}
            </p>
            <p className="text-[11px] sm:text-xs md:text-sm text-slate-500 dark:text-slate-400 mt-1">
              From {statsIncomeTxs.length} txns
            </p>
          </motion.div>

          {/* Expense Tonal Card */}
          <motion.div
            whileHover={{ scale: 1.01, y: -2 }}
            whileTap={{ scale: 0.99 }}
            onClick={() => setDetailMode("expense")}
            className="bg-white dark:bg-[#161B22] rounded-2xl border border-slate-200/80 dark:border-[#272E3A] shadow-xs p-4 sm:p-5 md:p-6 cursor-pointer hover:shadow-md transition-all"
          >
            <div className="flex items-center justify-between mb-2.5 md:mb-3">
              <div className="w-9 h-9 md:w-10 md:h-10 rounded-xl bg-red-50 dark:bg-red-500/15 flex items-center justify-center">
                <TrendingDown className="w-4 h-4 md:w-5 md:h-5 text-red-600 dark:text-red-400" />
              </div>
              <span className="text-xs md:text-sm font-semibold text-slate-600 dark:text-slate-300 truncate ml-1">
                Expense ({statsMonthShort})
              </span>
            </div>
            <p className="text-lg sm:text-2xl md:text-3xl font-bold font-display tabular-nums text-red-600 dark:text-red-400 truncate">
              −{currencySymbol}
              {statsExpense.toLocaleString("en-IN")}
            </p>
            <p className="text-[11px] sm:text-xs md:text-sm text-slate-500 dark:text-slate-400 mt-1">
              From {statsExpenseTxs.length} txns
            </p>
          </motion.div>
        </div>

        {/* Quick Actions (Income = Emerald, Expense = Crimson, Transfer = Ocean Teal) */}
        <div className="grid grid-cols-3 gap-3 md:gap-4 mb-6 md:mb-8">
          <motion.button
            whileHover={{ scale: 1.02 }}
            whileTap={{ scale: 0.98 }}
            onClick={() => setShowAddIncome(true)}
            className="bg-white dark:bg-[#161B22] rounded-2xl border border-slate-200/80 dark:border-[#272E3A] shadow-xs p-3.5 md:p-4 flex flex-col md:flex-row items-center justify-center gap-1.5 md:gap-2.5 hover:shadow-md transition-all"
          >
            <div className="w-9 h-9 rounded-xl bg-emerald-50 dark:bg-emerald-500/15 flex items-center justify-center">
              <ArrowUpCircle className="w-5 h-5 text-emerald-700 dark:text-emerald-400" />
            </div>
            <span className="text-xs md:text-sm font-bold text-slate-800 dark:text-slate-100">
              Income
            </span>
          </motion.button>

          <motion.button
            whileHover={{ scale: 1.02 }}
            whileTap={{ scale: 0.98 }}
            onClick={() => setShowAddExpense(true)}
            className="bg-white dark:bg-[#161B22] rounded-2xl border border-slate-200/80 dark:border-[#272E3A] shadow-xs p-3.5 md:p-4 flex flex-col md:flex-row items-center justify-center gap-1.5 md:gap-2.5 hover:shadow-md transition-all"
          >
            <div className="w-9 h-9 rounded-xl bg-red-50 dark:bg-red-500/15 flex items-center justify-center">
              <ArrowDownCircle className="w-5 h-5 text-red-600 dark:text-red-400" />
            </div>
            <span className="text-xs md:text-sm font-bold text-slate-800 dark:text-slate-100">
              Expense
            </span>
          </motion.button>

          <motion.button
            whileHover={{ scale: 1.02 }}
            whileTap={{ scale: 0.98 }}
            onClick={() => setShowTransfer(true)}
            className="bg-white dark:bg-[#161B22] rounded-2xl border border-slate-200/80 dark:border-[#272E3A] shadow-xs p-3.5 md:p-4 flex flex-col md:flex-row items-center justify-center gap-1.5 md:gap-2.5 hover:shadow-md transition-all"
          >
            <div className="w-9 h-9 rounded-xl bg-teal-50 dark:bg-teal-500/15 flex items-center justify-center">
              <RefreshCw className="w-5 h-5 text-teal-700 dark:text-teal-400" />
            </div>
            <span className="text-xs md:text-sm font-bold text-slate-800 dark:text-slate-100">
              Transfer
            </span>
          </motion.button>
        </div>

        {/* Charts */}
        {(transactions.length > 0 || pieData.length > 0) && (
          <div className="grid grid-cols-1 lg:grid-cols-2 gap-5 md:gap-6 mb-6 md:mb-8">
            {/* Monthly Cash Flow Summary */}
            <motion.div
              whileHover={{ y: -2 }}
              onClick={() => setShowMonthlySummaryModal(true)}
              className="bg-white dark:bg-[#161B22] rounded-2xl border border-slate-200/80 dark:border-[#272E3A] shadow-xs p-5 sm:p-6 cursor-pointer hover:shadow-md transition-all"
            >
              <div className="mb-4 flex items-start justify-between">
                <div>
                  <h2 className="text-lg sm:text-xl font-bold text-slate-900 dark:text-slate-100">
                    {currentMonthTitle} Summary
                  </h2>
                  <p className="text-xs text-slate-500 dark:text-slate-400 mt-0.5">
                    Monthly cash flow · Click to view history
                  </p>
                </div>
                <ChevronRight className="w-5 h-5 text-slate-400 shrink-0 mt-1" />
              </div>
              <MonthlySummaryChart
                monthShort={currentMonthShort}
                income={totalIncome}
                expense={totalExpense}
                currencySymbol={currencySymbol}
                height={300}
              />
            </motion.div>

            {/* Category Spending */}
            <motion.div
              whileHover={{ y: -2 }}
              onClick={() => setShowCategoryModal(true)}
              className="bg-white dark:bg-[#161B22] rounded-2xl border border-slate-200/80 dark:border-[#272E3A] shadow-xs p-5 sm:p-6 cursor-pointer hover:shadow-md transition-all"
            >
              <div className="mb-4 flex items-start justify-between">
                <div>
                  <h2 className="text-lg sm:text-xl font-bold text-slate-900 dark:text-slate-100">
                    Spending by Category
                  </h2>
                  <p className="text-xs text-slate-500 dark:text-slate-400 mt-0.5">
                    {currentMonthTitle} · Click to view history
                  </p>
                </div>
                <ChevronRight className="w-5 h-5 text-slate-400 shrink-0 mt-1" />
              </div>
              {pieData.length === 0 ? (
                <div className="h-[280px] flex flex-col items-center justify-center bg-slate-50 dark:bg-[#1E2530] rounded-xl border border-slate-100 dark:border-[#272E3A] text-center px-4">
                  <p className="text-sm font-semibold text-slate-600 dark:text-slate-300">
                    No spending recorded in {currentMonthTitle}
                  </p>
                  <p className="text-xs text-slate-400 mt-1">
                    Click to view previous months' spending
                  </p>
                </div>
              ) : (
                <ResponsiveContainer width="100%" height={280}>
                  <PieChart>
                    <Pie
                      data={pieData}
                      cx="50%"
                      cy="50%"
                      labelLine={false}
                      label={({ name, percent }) =>
                        `${name} (${(percent * 100).toFixed(0)}%)`
                      }
                      outerRadius={82}
                      dataKey="value"
                    >
                      {pieData.map((_, index) => (
                        <Cell
                          key={`cell-${index}`}
                          fill={
                            CATEGORY_CHART_COLORS[
                              index % CATEGORY_CHART_COLORS.length
                            ]
                          }
                        />
                      ))}
                    </Pie>
                    <Tooltip
                      contentStyle={{
                        backgroundColor: isDark ? "#1E2530" : "#0F172A",
                        border: isDark ? "1px solid #272E3A" : "none",
                        borderRadius: "12px",
                        color: "#F3F4F6",
                        fontSize: "12px",
                      }}
                      formatter={(value) =>
                        `${currencySymbol}${value.toLocaleString("en-IN")}`
                      }
                    />
                  </PieChart>
                </ResponsiveContainer>
              )}
            </motion.div>
          </div>
        )}

        {/* Accounts Summary */}
        <div className="bg-white dark:bg-[#161B22] rounded-2xl border border-slate-200/80 dark:border-[#272E3A] shadow-xs p-5 sm:p-6">
          <div className="flex justify-between items-center mb-5 gap-3">
            <h2 className="text-lg sm:text-xl font-bold text-slate-900 dark:text-slate-100">
              Your Accounts
            </h2>
            <button
              onClick={() => setShowAddAccount(true)}
              className="bg-blue-600 hover:bg-blue-700 text-white px-3.5 py-2 rounded-xl text-xs sm:text-sm font-semibold flex items-center space-x-1.5 shadow-xs transition shrink-0"
            >
              <Plus className="w-4 h-4" />
              <span>Add Account</span>
            </button>
          </div>

          <div className="grid grid-cols-1 md:grid-cols-2 lg:grid-cols-3 gap-3.5 sm:gap-4">
            <AnimatePresence>
              {accounts.map((account) => {
                const AccIcon = getAccountIcon(account.type);
                return (
                  <motion.div
                    key={account.id}
                    initial={{ opacity: 0, scale: 0.96 }}
                    animate={{ opacity: 1, scale: 1 }}
                    exit={{ opacity: 0, scale: 0.96 }}
                    whileHover={{ y: -3 }}
                    onClick={() => setSelectedDetailAccount(account)}
                    className="bg-slate-50/70 dark:bg-[#1E2530] border border-slate-200/80 dark:border-[#272E3A] rounded-2xl p-4 hover:border-blue-300 dark:hover:border-blue-500/40 hover:shadow-md transition-all cursor-pointer"
                  >
                    <div className="flex justify-between items-start mb-3 gap-2">
                      <div className="min-w-0">
                        <h3 className="font-bold text-base sm:text-lg text-slate-900 dark:text-slate-100 truncate">
                          {account.name}
                        </h3>
                        <p className="text-xs text-slate-500 dark:text-slate-400 capitalize">
                          {account.type?.replace("_", " ")}
                        </p>
                      </div>
                      <div className="w-10 h-10 bg-blue-50 dark:bg-blue-500/15 rounded-xl flex items-center justify-center shrink-0">
                        <AccIcon className="w-5 h-5 text-blue-600 dark:text-blue-400" />
                      </div>
                    </div>
                    <p className="text-xl sm:text-2xl font-extrabold font-display tabular-nums text-blue-600 dark:text-blue-400 truncate">
                      {currencySymbol}
                      {account.balance?.toLocaleString("en-IN") || "0"}
                    </p>
                  </motion.div>
                );
              })}
            </AnimatePresence>
          </div>

          {accounts.length === 0 && (
            <div className="text-center py-12">
              <Wallet className="w-14 h-14 text-slate-300 dark:text-slate-600 mx-auto mb-3" />
              <p className="text-sm text-slate-500 dark:text-slate-400">
                No accounts yet. Create your first account!
              </p>
            </div>
          )}
        </div>
      </div>

      {/* Modals */}
      <Suspense fallback={null}>
        {showAddAccount && (
          <AddAccountModal
            onClose={() => setShowAddAccount(false)}
            onSave={handleAddAccount}
          />
        )}
        {showAddIncome && (
          <AddTransactionModal
            type="income"
            accounts={accounts}
            onClose={() => setShowAddIncome(false)}
            onSave={handleAddTransaction}
            onCategoriesSynced={(oldName, newName) => {
              setTransactions((prev) =>
                prev.map((t) =>
                  t.type !== "transfer" && t.category === oldName
                    ? { ...t, category: newName }
                    : t
                )
              );
            }}
          />
        )}
        {showAddExpense && (
          <AddTransactionModal
            type="expense"
            accounts={accounts}
            onClose={() => setShowAddExpense(false)}
            onSave={handleAddTransaction}
            onCategoriesSynced={(oldName, newName) => {
              setTransactions((prev) =>
                prev.map((t) =>
                  t.type !== "transfer" && t.category === oldName
                    ? { ...t, category: newName }
                    : t
                )
              );
            }}
          />
        )}
        {showTransfer && (
          <TransferModal
            accounts={accounts}
            onClose={() => setShowTransfer(false)}
            onSave={handleAddTransaction}
            onCompleted={fetchData}
          />
        )}

        <DashboardDetailModal
          isOpen={!!detailMode}
          onClose={() => setDetailMode(null)}
          mode={detailMode}
          transactions={transactions}
          accounts={accounts}
          initialMonth={statsMonth}
        />

        {showCategoryModal && (
          <CategorySpendingModal
            isOpen={showCategoryModal}
            onClose={() => setShowCategoryModal(false)}
            transactions={transactions}
            currencySymbol={currencySymbol}
          />
        )}

        {showMonthlySummaryModal && (
          <MonthlySummaryModal
            isOpen={showMonthlySummaryModal}
            onClose={() => setShowMonthlySummaryModal(false)}
            transactions={transactions}
            currencySymbol={currencySymbol}
          />
        )}

        {selectedDetailAccount && (
          <AccountDetailModal
            key={selectedDetailAccount.id}
            account={selectedDetailAccount}
            isOpen={Boolean(selectedDetailAccount)}
            onClose={() => setSelectedDetailAccount(null)}
            transactions={transactions}
            currencySymbol={currencySymbol}
          />
        )}
      </Suspense>
    </div>
  );
};

export default Dashboard;
