import { useState, useEffect, useRef, lazy, Suspense } from "react";
import { useAuth } from "../contexts/AuthContext";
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
  ChevronRight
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
import toast from 'react-hot-toast';

const Dashboard = () => {
  const { currentUser, userProfile, currencySymbol, isAdmin } = useAuth();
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

  useEffect(() => {
    if (!currentUser) return;
    
    let isMounted = true;
    
    const fetchData = async () => {
      if (!isMounted) return;
      setLoading(true);
      
      try {
        const [accountsData, transactionsData] = await Promise.all([
          getUserAccounts(currentUser.uid),
          getUserTransactions(currentUser.uid),
        ]);
        
        if (isMounted) {
          setAccounts(accountsData || []);
          setTransactions(transactionsData || []);
          evaluateAndSyncNotifications(
            currentUser.uid,
            accountsData || [],
            transactionsData || [],
            currencySymbol
          );
        }
      } catch (error) {
        console.error("Error loading data:", error);
        toast.error("Failed to load data");
      } finally {
        if (isMounted) {
          setLoading(false);
        }
      }
    };
    
    fetchData();
    
    return () => {
      isMounted = false;
    };
  }, [currentUser, currencySymbol]);

  const handleAddAccount = async (accountData) => {
    if (!currentUser) return;
    
    try {
      await createAccount(currentUser.uid, accountData);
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
      toast.success("Transaction added successfully!");
    } catch (error) {
      console.error("Error adding transaction:", error);
      toast.error(error?.message || "Failed to add transaction");
      throw error;
    }
  };

  const totalBalance = accounts.reduce(
    (sum, acc) => sum + (acc.balance || 0),
    0,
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

  const COLORS = CATEGORY_CHART_COLORS;

  if (loading) {
    return (
      <div className="flex items-center justify-center h-screen">
        <Loader className="w-12 h-12 text-indigo-600 animate-spin" />
      </div>
    );
  }

  return (
    <div className="min-h-screen bg-[#f6f7f9]">
      <div className="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8 py-8">
        {/* Welcome Section */}
        <motion.div
          initial={{ opacity: 0, y: -20 }}
          animate={{ opacity: 1, y: 0 }}
          className="mb-6 md:mb-8"
        >
          <h1 className="text-2xl md:text-3xl font-bold font-display text-slate-900 tracking-tight">
            Welcome back,{" "}
            <span className="text-indigo-600">
              {userProfile?.displayName || 'User'}!
            </span>
            {isAdmin && (
              <span className="inline-flex items-center space-x-1 ml-2.5 px-2.5 py-0.5 rounded-full text-xs font-semibold bg-indigo-50 text-indigo-700 border border-indigo-200 align-middle">
                <Shield className="w-3.5 h-3.5 text-indigo-600 mr-1" />
                Admin
              </span>
            )}
          </h1>
          <p className="text-slate-600 mt-1 text-sm">Here's your financial overview</p>
        </motion.div>

        {/* Stats Cards */}
        {!isStatsCurrentMonth && (
          <div className="flex items-center justify-between mb-3 px-1">
            <div className="flex items-center gap-2 text-sm font-semibold text-gray-700">
              <button
                onClick={() =>
                  setStatsMonth((m) => new Date(m.getFullYear(), m.getMonth() - 1, 1))
                }
                className="p-1 rounded-lg bg-white border border-gray-200 hover:bg-gray-100 transition"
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
                  setStatsMonth((m) => new Date(m.getFullYear(), m.getMonth() + 1, 1))
                }
                className="p-1 rounded-lg bg-white border border-gray-200 hover:bg-gray-100 transition"
                title="Next Month"
              >
                <ChevronRight className="w-4 h-4" />
              </button>
            </div>
            <button
              onClick={() =>
                setStatsMonth(new Date(now.getFullYear(), now.getMonth(), 1))
              }
              className="text-xs font-semibold text-violet-600 bg-violet-50 hover:bg-violet-100 px-3 py-1 rounded-lg transition"
            >
              Jump to Current Month
            </button>
          </div>
        )}

        <div
          className="grid grid-cols-1 md:grid-cols-3 gap-6 mb-8"
          onTouchStart={(e) => {
            statsTouchStartX.current = e.touches[0].clientX;
          }}
          onTouchEnd={(e) => {
            if (statsTouchStartX.current === null) return;
            const deltaX = e.changedTouches[0].clientX - statsTouchStartX.current;
            statsTouchStartX.current = null;
            if (deltaX > 50) {
              setStatsMonth((m) => new Date(m.getFullYear(), m.getMonth() - 1, 1));
            } else if (deltaX < -50) {
              setStatsMonth((m) => new Date(m.getFullYear(), m.getMonth() + 1, 1));
            }
          }}
        >
          <motion.div
            initial={{ opacity: 0, x: -20 }}
            animate={{ opacity: 1, x: 0 }}
            transition={{ delay: 0.1 }}
            whileHover={{ scale: 1.015, y: -2 }}
            whileTap={{ scale: 0.99 }}
            onClick={() => setDetailMode("accounts")}
            className="bg-gradient-to-br from-slate-900 to-indigo-950 rounded-2xl border border-slate-800 shadow-md p-5 md:p-6 text-white cursor-pointer hover:shadow-lg transition-all"
          >
            <div className="flex items-center justify-between mb-3 md:mb-4">
              <div className="w-10 h-10 rounded-xl bg-white/10 flex items-center justify-center">
                <Wallet className="w-5 h-5 text-white" />
              </div>
              <span className="text-xs md:text-sm font-semibold text-slate-300">Total Balance</span>
            </div>
            <p className="text-3xl md:text-4xl font-extrabold font-display tabular-nums tracking-tight">
              {currencySymbol}{totalBalance.toLocaleString('en-IN')}
            </p>
            <p className="text-xs md:text-sm text-slate-300 mt-1.5">Across {accounts.length} accounts</p>
          </motion.div>

          <motion.div
            initial={{ opacity: 0, x: -20 }}
            animate={{ opacity: 1, x: 0 }}
            transition={{ delay: 0.2 }}
            whileHover={{ scale: 1.015, y: -2 }}
            whileTap={{ scale: 0.99 }}
            onClick={() => setDetailMode("income")}
            className="bg-white rounded-2xl border border-slate-200/80 shadow-xs p-5 md:p-6 cursor-pointer hover:shadow-md transition-all"
          >
            <div className="flex items-center justify-between mb-3 md:mb-4">
              <div className="w-10 h-10 rounded-xl bg-emerald-50 flex items-center justify-center">
                <TrendingUp className="w-5 h-5 text-emerald-700" />
              </div>
              <span className="text-xs md:text-sm font-semibold text-slate-600">Income ({statsMonthShort})</span>
            </div>
            <p className="text-2xl md:text-3xl font-bold font-display tabular-nums text-emerald-700">
              +{currencySymbol}{statsIncome.toLocaleString('en-IN')}
            </p>
            <p className="text-xs md:text-sm text-slate-500 mt-1.5">From {statsIncomeTxs.length} transactions</p>
          </motion.div>

          <motion.div
            initial={{ opacity: 0, x: -20 }}
            animate={{ opacity: 1, x: 0 }}
            transition={{ delay: 0.3 }}
            whileHover={{ scale: 1.015, y: -2 }}
            whileTap={{ scale: 0.99 }}
            onClick={() => setDetailMode("expense")}
            className="bg-white rounded-2xl border border-slate-200/80 shadow-xs p-5 md:p-6 cursor-pointer hover:shadow-md transition-all"
          >
            <div className="flex items-center justify-between mb-3 md:mb-4">
              <div className="w-10 h-10 rounded-xl bg-red-50 flex items-center justify-center">
                <TrendingDown className="w-5 h-5 text-red-600" />
              </div>
              <span className="text-xs md:text-sm font-semibold text-slate-600">Expense ({statsMonthShort})</span>
            </div>
            <p className="text-2xl md:text-3xl font-bold font-display tabular-nums text-red-600">-{currencySymbol}{statsExpense.toLocaleString('en-IN')}</p>
            <p className="text-xs md:text-sm text-slate-500 mt-1.5">From {statsExpenseTxs.length} transactions</p>
          </motion.div>
        </div>

        {/* Quick Actions */}
        <motion.div
          initial={{ opacity: 0, y: 20 }}
          animate={{ opacity: 1, y: 0 }}
          transition={{ delay: 0.4 }}
          className="grid grid-cols-3 gap-3 md:gap-4 mb-8"
        >
          <motion.button
            whileHover={{ scale: 1.02 }}
            whileTap={{ scale: 0.98 }}
            onClick={() => setShowAddIncome(true)}
            className="bg-white rounded-xl shadow-md p-3 md:p-4 flex flex-col md:flex-row items-center justify-center space-y-1 md:space-y-0 md:space-x-2 hover:shadow-lg transition-all"
          >
            <ArrowUpCircle className="w-6 h-6 text-green-600" />
            <span className="text-xs md:text-base font-semibold text-gray-700">Income</span>
          </motion.button>

          <motion.button
            whileHover={{ scale: 1.02 }}
            whileTap={{ scale: 0.98 }}
            onClick={() => setShowAddExpense(true)}
            className="bg-white rounded-xl shadow-md p-3 md:p-4 flex flex-col md:flex-row items-center justify-center space-y-1 md:space-y-0 md:space-x-2 hover:shadow-lg transition-all"
          >
            <ArrowDownCircle className="w-6 h-6 text-red-600" />
            <span className="text-xs md:text-base font-semibold text-gray-700">Expense</span>
          </motion.button>

          <motion.button
            whileHover={{ scale: 1.02 }}
            whileTap={{ scale: 0.98 }}
            onClick={() => setShowTransfer(true)}
            className="bg-white rounded-xl border border-slate-200/80 shadow-xs p-3 md:p-4 flex flex-col md:flex-row items-center justify-center space-y-1 md:space-y-0 md:space-x-2 hover:shadow-md transition-all"
          >
            <RefreshCw className="w-6 h-6 text-sky-700" />
            <span className="text-xs md:text-base font-semibold text-slate-700">Transfer</span>
          </motion.button>
        </motion.div>

        {/* Charts */}
        {(transactions.length > 0 || pieData.length > 0) && (
          <div className="grid grid-cols-1 lg:grid-cols-2 gap-6 mb-8">
            {/* Monthly Chart (Current Month; click to compare previous & future months) */}
            <motion.div
              initial={{ opacity: 0, scale: 0.95 }}
              animate={{ opacity: 1, scale: 1 }}
              transition={{ delay: 0.5 }}
              whileHover={{ y: -2 }}
              onClick={() => setShowMonthlySummaryModal(true)}
              className="bg-white rounded-2xl shadow-lg p-6 cursor-pointer hover:shadow-xl transition-shadow"
            >
              <div className="mb-4 flex items-start justify-between">
                <div>
                  <h2 className="text-xl font-bold text-gray-800">{currentMonthTitle} Summary</h2>
                  <p className="text-xs text-gray-500 mt-0.5">
                    Monthly cash flow · Click to view history
                  </p>
                </div>
                <ChevronRight className="w-5 h-5 text-gray-400 shrink-0 mt-1" />
              </div>
              <MonthlySummaryChart
                monthShort={currentMonthShort}
                income={totalIncome}
                expense={totalExpense}
                currencySymbol={currencySymbol}
                height={340}
              />
            </motion.div>

            {/* Category Spending (Current Month; click to browse previous months) */}
            <motion.div
              initial={{ opacity: 0, scale: 0.95 }}
              animate={{ opacity: 1, scale: 1 }}
              transition={{ delay: 0.6 }}
              whileHover={{ y: -2 }}
              onClick={() => setShowCategoryModal(true)}
              className="bg-white rounded-2xl shadow-lg p-6 cursor-pointer hover:shadow-xl transition-shadow"
            >
              <div className="mb-4 flex items-start justify-between">
                <div>
                  <h2 className="text-xl font-bold text-gray-800">Spending by Category</h2>
                  <p className="text-xs text-gray-500 mt-0.5">
                    {currentMonthTitle} · Click to view history
                  </p>
                </div>
                <ChevronRight className="w-5 h-5 text-gray-400 shrink-0 mt-1" />
              </div>
              {pieData.length === 0 ? (
                <div className="h-[300px] flex flex-col items-center justify-center bg-gray-50 rounded-xl border border-gray-100 text-center px-4">
                  <p className="text-sm font-semibold text-gray-600">
                    No spending recorded in {currentMonthTitle}
                  </p>
                  <p className="text-xs text-gray-400 mt-1">
                    Click to view previous months' spending
                  </p>
                </div>
              ) : (
                <ResponsiveContainer width="100%" height={300}>
                  <PieChart>
                    <Pie
                      data={pieData}
                      cx="50%"
                      cy="50%"
                      labelLine={false}
                      label={({ name, percent }) => `${name} (${(percent * 100).toFixed(0)}%)`}
                      outerRadius={80}
                      fill="#8884d8"
                      dataKey="value"
                    >
                      {pieData.map((entry, index) => (
                        <Cell key={`cell-${index}`} fill={COLORS[index % COLORS.length]} />
                      ))}
                    </Pie>
                    <Tooltip formatter={(value) => `${currencySymbol}${value.toLocaleString('en-IN')}`} />
                  </PieChart>
                </ResponsiveContainer>
              )}
            </motion.div>
          </div>
        )}

        {/* Accounts Summary */}
        <motion.div
          initial={{ opacity: 0, y: 20 }}
          animate={{ opacity: 1, y: 0 }}
          transition={{ delay: 0.7 }}
          className="bg-white rounded-2xl shadow-lg p-6"
        >
          <div className="flex justify-between items-center mb-6">
            <h2 className="text-xl font-bold text-gray-800">Your Accounts</h2>
            <motion.button
              whileHover={{ scale: 1.05 }}
              whileTap={{ scale: 0.95 }}
              onClick={() => setShowAddAccount(true)}
              className="bg-gradient-to-r from-indigo-500 to-purple-500 text-white px-4 py-2 rounded-lg flex items-center space-x-2 hover:shadow-lg transition-all"
            >
              <Plus className="w-4 h-4" />
              <span>Add Account</span>
            </motion.button>
          </div>

          <div className="grid grid-cols-1 md:grid-cols-2 lg:grid-cols-3 gap-4">
            <AnimatePresence>
              {accounts.map((account, index) => (
                <motion.div
                  key={account.id}
                  initial={{ opacity: 0, scale: 0.9 }}
                  animate={{ opacity: 1, scale: 1 }}
                  exit={{ opacity: 0, scale: 0.9 }}
                  transition={{ delay: index * 0.1 }}
                  whileHover={{ y: -5 }}
                  onClick={() => setSelectedDetailAccount(account)}
                  className="border border-gray-200 rounded-xl p-4 hover:shadow-xl transition-all duration-300 cursor-pointer"
                >
                  <div className="flex justify-between items-start mb-3">
                    <div>
                      <h3 className="font-bold text-lg text-gray-800">{account.name}</h3>
                      <p className="text-sm text-gray-500 capitalize">{account.type}</p>
                    </div>
                    <div className="w-10 h-10 bg-gradient-to-br from-indigo-100 to-purple-100 rounded-full flex items-center justify-center">
                      <Wallet className="w-5 h-5 text-indigo-600" />
                    </div>
                  </div>
                  <p className="text-2xl font-bold bg-gradient-to-r from-indigo-600 to-purple-600 bg-clip-text text-transparent">
                    {currencySymbol}{account.balance?.toLocaleString('en-IN') || '0'}
                  </p>
                </motion.div>
              ))}
            </AnimatePresence>
          </div>

          {accounts.length === 0 && (
            <motion.div
              initial={{ opacity: 0 }}
              animate={{ opacity: 1 }}
              className="text-center py-12"
            >
              <Wallet className="w-16 h-16 text-gray-300 mx-auto mb-4" />
              <p className="text-gray-500">No accounts yet. Create your first account!</p>
            </motion.div>
          )}
        </motion.div>
      </div>

      {/* Modals (lazy-loaded on open to minimize initial bundle size) */}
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
          />
        )}

        {/* Detail Modal */}
        <DashboardDetailModal
          isOpen={!!detailMode}
          onClose={() => setDetailMode(null)}
          mode={detailMode}
          transactions={transactions}
          accounts={accounts}
          initialMonth={statsMonth}
        />

        {/* Category Spending Month-Swipe Modal */}
        {showCategoryModal && (
          <CategorySpendingModal
            isOpen={showCategoryModal}
            onClose={() => setShowCategoryModal(false)}
            transactions={transactions}
            currencySymbol={currencySymbol}
          />
        )}

        {/* Monthly Summary Month-Swipe Modal */}
        {showMonthlySummaryModal && (
          <MonthlySummaryModal
            isOpen={showMonthlySummaryModal}
            onClose={() => setShowMonthlySummaryModal(false)}
            transactions={transactions}
            currencySymbol={currencySymbol}
          />
        )}

        {/* Account Detail Modal */}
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