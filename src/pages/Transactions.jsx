import { useState, useEffect, useCallback, lazy, Suspense } from "react";
import { useLocation } from "react-router-dom";
import { useAuth } from "../contexts/AuthContext";
import {
  getUserTransactions,
  getUserAccounts,
  deleteTransaction,
  updateTransaction,
} from "../firebase/firestoreService";
import { isInitialBalanceTx } from "../utils/budgetHelpers";
import { format, addMonths, subMonths, isSameMonth } from "date-fns";
import toast from "react-hot-toast";
import {
  Search,
  ChevronLeft,
  ChevronRight,
  Trash2,
  Edit2,
  Clock,
  ArrowUpRight,
  ArrowDownRight,
  RefreshCw,
  Filter,
  ChevronDown,
  ChevronUp,
  Calendar,
  X,
  Layers,
  PieChart as PieChartIcon,
} from "lucide-react";
import ConfirmModal from "../components/ConfirmModal";

const EditTransactionModal = lazy(() =>
  import("../components/EditTransactionModal")
);
const CategorySpendingModal = lazy(() =>
  import("../components/CategorySpendingModal")
);

const Transactions = () => {
  const { currentUser, currencySymbol } = useAuth();
  const location = useLocation();
  const resetMonthSeq = location.state?.resetMonthSeq;

  const [transactions, setTransactions] = useState([]);
  const [accounts, setAccounts] = useState([]);
  const [loading, setLoading] = useState(true);
  const [selectedMonth, setSelectedMonth] = useState(() => new Date());
  const [prevResetSeq, setPrevResetSeq] = useState(resetMonthSeq);

  if (resetMonthSeq && resetMonthSeq !== prevResetSeq) {
    setPrevResetSeq(resetMonthSeq);
    setSelectedMonth(new Date());
  }
  const [searchQuery, setSearchQuery] = useState("");
  const [isFilterOpen, setIsFilterOpen] = useState(false);
  const [filter, setFilter] = useState({
    type: "all",
    accountId: "",
  });
  const [dateRange, setDateRange] = useState({ start: "", end: "" });
  const [editingTransaction, setEditingTransaction] = useState(null);
  const [pendingDeleteTx, setPendingDeleteTx] = useState(null);
  const [showCategoryModal, setShowCategoryModal] = useState(false);

  const [touchStart, setTouchStart] = useState(null);
  const [touchEnd, setTouchEnd] = useState(null);
  const minSwipeDistance = 50;

  const fetchData = useCallback(async () => {
    if (!currentUser) return;
    try {
      const [transactionsData, accountsData] = await Promise.all([
        getUserTransactions(currentUser.uid),
        getUserAccounts(currentUser.uid),
      ]);
      setTransactions(transactionsData || []);
      setAccounts(accountsData || []);
    } catch (err) {
      console.error("Error loading transactions:", err);
      toast.error("Failed to load transactions");
    } finally {
      setLoading(false);
    }
  }, [currentUser]);

  useEffect(() => {
    const init = async () => {
      await fetchData();
    };
    init();
  }, [fetchData]);

  const getAccountName = (accountId) => {
    const account = accounts.find((acc) => acc.id === accountId);
    return account ? account.name : "N/A";
  };

  const handleConfirmDelete = async () => {
    if (!pendingDeleteTx?.id) return;
    try {
      await deleteTransaction(currentUser.uid, pendingDeleteTx.id);
      toast.success("Transaction deleted");
      await fetchData();
    } catch (err) {
      console.error("Error deleting transaction:", err);
      toast.error(err.message || "Failed to delete transaction");
    }
  };

  const handleSaveEdit = async (updatedData) => {
    if (!editingTransaction) return;
    try {
      await updateTransaction(
        currentUser.uid,
        editingTransaction.id,
        updatedData
      );
      toast.success("Transaction updated successfully!");
      setEditingTransaction(null);
      await fetchData();
    } catch (err) {
      console.error("Error updating transaction:", err);
      toast.error(err.message || "Failed to update transaction");
    }
  };

  const clearFilters = () => {
    setFilter({ type: "all", accountId: "" });
    setDateRange({ start: "", end: "" });
    setSearchQuery("");
  };

  const clearDateRangeOnly = () => {
    setDateRange({ start: "", end: "" });
  };

  const handlePrevMonth = () => setSelectedMonth((prev) => subMonths(prev, 1));
  const handleNextMonth = () => setSelectedMonth((prev) => addMonths(prev, 1));
  const handleToday = () => setSelectedMonth(new Date());

  const onTouchStart = (e) => {
    setTouchEnd(null);
    setTouchStart(e.targetTouches[0].clientX);
  };

  const onTouchMove = (e) => {
    setTouchEnd(e.targetTouches[0].clientX);
  };

  const onTouchEnd = () => {
    if (!touchStart || !touchEnd) return;
    const distance = touchStart - touchEnd;
    if (distance < -minSwipeDistance) {
      handlePrevMonth();
    } else if (distance > minSwipeDistance) {
      handleNextMonth();
    }
  };

  const isCustomDateFilterActive = Boolean(dateRange.start || dateRange.end);
  const hasActiveFilters =
    filter.type !== "all" ||
    filter.accountId !== "" ||
    dateRange.start !== "" ||
    dateRange.end !== "" ||
    searchQuery !== "";

  const baseFilteredTransactions = transactions.filter((t) => {
    let match = true;
    if (filter.type !== "all" && t.type !== filter.type) match = false;
    if (
      filter.accountId &&
      t.fromAccountId !== filter.accountId &&
      t.toAccountId !== filter.accountId
    ) {
      match = false;
    }
    if (
      searchQuery &&
      !(t.description || "").toLowerCase().includes(searchQuery.toLowerCase()) &&
      !(t.category || "").toLowerCase().includes(searchQuery.toLowerCase())
    ) {
      match = false;
    }

    if (dateRange.start) {
      const start = new Date(dateRange.start);
      start.setHours(0, 0, 0, 0);
      if (new Date(t.date) < start) match = false;
    }
    if (dateRange.end) {
      const end = new Date(dateRange.end);
      end.setHours(23, 59, 59, 999);
      if (new Date(t.date) > end) match = false;
    }
    return match;
  });

  const getMonthStats = (txList) => {
    let income = 0;
    let expense = 0;
    txList.forEach((t) => {
      if (isInitialBalanceTx(t)) return;
      if (t.type === "income") income += t.amount;
      if (t.type === "expense") expense += t.amount;
    });
    return { income, expense, count: txList.length };
  };

  const monthGroups = {};
  if (isCustomDateFilterActive) {
    baseFilteredTransactions.forEach((t) => {
      const d = new Date(t.date);
      const key = format(d, "yyyy-MM");
      const label = format(d, "MMMM yyyy");
      if (!monthGroups[key]) {
        monthGroups[key] = { key, label, date: d, transactions: [] };
      }
      monthGroups[key].transactions.push(t);
    });
  }

  const sortedMonthGroups = Object.values(monthGroups).sort((a, b) =>
    b.key.localeCompare(a.key)
  );

  const currentMonthTransactions = isCustomDateFilterActive
    ? []
    : baseFilteredTransactions.filter((t) =>
      isSameMonth(new Date(t.date), selectedMonth)
    );

  const currentMonthStats = getMonthStats(currentMonthTransactions);

  if (loading) {
    return (
      <div className="flex justify-center items-center min-h-[70vh]">
        <div className="animate-spin rounded-full h-10 w-10 border-b-2 border-blue-600 dark:border-blue-400" />
      </div>
    );
  }

  const renderTransactionsTable = (txList) => (
    <div className="overflow-x-auto hidden md:block">
      <table className="min-w-full">
        <thead className="bg-slate-50 dark:bg-[#1E2530] border-b border-slate-200 dark:border-[#272E3A]">
          <tr>
            <th className="px-5 py-3 text-left text-xs font-semibold text-slate-500 dark:text-slate-400 uppercase tracking-wider">
              Time & Date
            </th>
            <th className="px-5 py-3 text-left text-xs font-semibold text-slate-500 dark:text-slate-400 uppercase tracking-wider">
              Type
            </th>
            <th className="px-5 py-3 text-left text-xs font-semibold text-slate-500 dark:text-slate-400 uppercase tracking-wider">
              Category
            </th>
            <th className="px-5 py-3 text-left text-xs font-semibold text-slate-500 dark:text-slate-400 uppercase tracking-wider">
              Amount
            </th>
            <th className="px-5 py-3 text-left text-xs font-semibold text-slate-500 dark:text-slate-400 uppercase tracking-wider">
              From
            </th>
            <th className="px-5 py-3 text-left text-xs font-semibold text-slate-500 dark:text-slate-400 uppercase tracking-wider">
              To
            </th>
            <th className="px-5 py-3 text-left text-xs font-semibold text-slate-500 dark:text-slate-400 uppercase tracking-wider">
              Description
            </th>
            <th className="px-5 py-3 text-center text-xs font-semibold text-slate-500 dark:text-slate-400 uppercase tracking-wider">
              Action
            </th>
          </tr>
        </thead>
        <tbody className="divide-y divide-slate-100 dark:divide-[#272E3A]">
          {txList.map((t) => (
            <tr
              key={t.id}
              className="hover:bg-slate-50 dark:hover:bg-white/[0.03] transition-colors"
            >
              <td className="px-5 py-4 whitespace-nowrap">
                <p className="text-sm font-medium text-slate-900 dark:text-slate-100">
                  {t.createdAt?.toDate
                    ? format(t.createdAt.toDate(), "hh:mm a")
                    : t.date
                      ? format(new Date(t.date), "hh:mm a")
                      : "—"}
                </p>
                <p className="text-xs text-slate-400">
                  {format(new Date(t.date), "MMM dd, yyyy")}
                </p>
              </td>
              <td className="px-5 py-4 whitespace-nowrap">
                <span
                  className={`px-2.5 py-1 text-xs rounded-full font-semibold ${t.type === "income"
                      ? "bg-emerald-50 dark:bg-emerald-500/15 text-emerald-700 dark:text-emerald-400"
                      : t.type === "expense"
                        ? "bg-red-50 dark:bg-red-500/15 text-red-700 dark:text-red-400"
                        : "bg-teal-50 dark:bg-teal-500/15 text-teal-700 dark:text-teal-400"
                    }`}
                >
                  {t.type.charAt(0).toUpperCase() + t.type.slice(1)}
                </span>
              </td>
              <td className="px-5 py-4 whitespace-nowrap text-sm text-slate-700 dark:text-slate-200">
                {t.category || "—"}
              </td>
              <td
                className={`px-5 py-4 whitespace-nowrap text-sm font-bold font-display tabular-nums ${t.type === "income"
                    ? "text-emerald-700 dark:text-emerald-400"
                    : t.type === "expense"
                      ? "text-red-600 dark:text-red-400"
                      : "text-teal-700 dark:text-teal-400"
                  }`}
              >
                {t.type === "income" ? "+" : t.type === "expense" ? "−" : ""}
                {currencySymbol}
                {t.amount.toLocaleString("en-IN", { minimumFractionDigits: 2 })}
              </td>
              <td className="px-5 py-4 whitespace-nowrap text-sm text-slate-700 dark:text-slate-300">
                {getAccountName(t.fromAccountId)}
              </td>
              <td className="px-5 py-4 whitespace-nowrap text-sm text-slate-700 dark:text-slate-300">
                {t.toAccountId ? getAccountName(t.toAccountId) : "—"}
              </td>
              <td className="px-5 py-4 text-sm text-slate-600 dark:text-slate-400 max-w-xs truncate">
                {t.description || "—"}
              </td>
              <td className="px-5 py-4 whitespace-nowrap text-center">
                <div className="flex items-center justify-center gap-1">
                  <button
                    onClick={() => setEditingTransaction(t)}
                    title="Edit transaction"
                    className="p-1.5 text-blue-600 dark:text-blue-400 hover:bg-blue-50 dark:hover:bg-blue-500/10 rounded-lg transition"
                  >
                    <Edit2 className="w-4 h-4" />
                  </button>
                  <button
                    onClick={() => setPendingDeleteTx(t)}
                    title="Delete transaction"
                    className="p-1.5 text-red-500 dark:text-red-400 hover:bg-red-50 dark:hover:bg-red-500/10 rounded-lg transition"
                  >
                    <Trash2 className="w-4 h-4" />
                  </button>
                </div>
              </td>
            </tr>
          ))}
        </tbody>
      </table>
    </div>
  );

  const groupTransactionsByDate = (txList) => {
    const groups = [];
    const indexByDate = {};
    txList.forEach((t) => {
      const dateLabel = format(new Date(t.date), "MMM dd, yyyy");
      if (indexByDate[dateLabel] === undefined) {
        indexByDate[dateLabel] = groups.length;
        groups.push({ dateLabel, items: [t] });
      } else {
        groups[indexByDate[dateLabel]].items.push(t);
      }
    });
    return groups;
  };

  const renderTransactionsMobile = (txList) => (
    <div className="md:hidden space-y-4 p-3 bg-slate-50/50 dark:bg-[#0D1117]/40">
      {groupTransactionsByDate(txList).map(({ dateLabel, items }) => (
        <div key={dateLabel}>
          <p className="text-xs font-semibold text-slate-500 dark:text-slate-400 text-left px-1 mb-1.5">
            {dateLabel}
          </p>
          <div className="bg-white dark:bg-[#161B22] rounded-2xl border border-slate-200/80 dark:border-[#272E3A] divide-y divide-slate-100 dark:divide-[#272E3A] overflow-hidden">
            {items.map((t) => (
              <div
                key={t.id}
                className="p-4 hover:bg-slate-50/70 dark:hover:bg-white/[0.03] transition-colors"
              >
                <div className="flex justify-between items-start gap-2 mb-2">
                  <div className="flex items-center gap-3 min-w-0">
                    <div
                      className={`p-2 rounded-xl shrink-0 ${t.type === "income"
                          ? "bg-emerald-50 dark:bg-emerald-500/15 text-emerald-700 dark:text-emerald-400"
                          : t.type === "expense"
                            ? "bg-red-50 dark:bg-red-500/15 text-red-600 dark:text-red-400"
                            : "bg-teal-50 dark:bg-teal-500/15 text-teal-700 dark:text-teal-400"
                        }`}
                    >
                      {t.type === "income" ? (
                        <ArrowUpRight className="w-5 h-5" />
                      ) : t.type === "expense" ? (
                        <ArrowDownRight className="w-5 h-5" />
                      ) : (
                        <RefreshCw className="w-5 h-5" />
                      )}
                    </div>
                    <div className="min-w-0">
                      <p className="font-semibold text-slate-900 dark:text-slate-100 truncate">
                        {t.category || "Transfer"}
                      </p>
                      <p className="text-xs text-slate-500 dark:text-slate-400 line-clamp-1">
                        {t.description ||
                          (t.type === "transfer"
                            ? `${getAccountName(t.fromAccountId)} -> ${getAccountName(t.toAccountId)}`
                            : "No description")}
                      </p>
                    </div>
                  </div>
                  <div className="text-right shrink-0">
                    <p
                      className={`font-bold font-display tabular-nums ${t.type === "income"
                          ? "text-emerald-700 dark:text-emerald-400"
                          : t.type === "expense"
                            ? "text-red-600 dark:text-red-400"
                            : "text-teal-700 dark:text-teal-400"
                        }`}
                    >
                      {t.type === "income" ? "+" : t.type === "expense" ? "−" : ""}
                      {currencySymbol}
                      {t.amount.toLocaleString("en-IN", {
                        minimumFractionDigits: 2,
                      })}
                    </p>
                    <p className="text-[11px] text-slate-400 font-medium">
                      {t.type === "transfer" && t.toAccountId
                        ? `${getAccountName(t.fromAccountId)} -> ${getAccountName(t.toAccountId)}`
                        : getAccountName(t.fromAccountId)}
                    </p>
                  </div>
                </div>

                <div className="flex justify-between items-center mt-3 pt-2.5 border-t border-slate-100 dark:border-[#272E3A]">
                  <div className="flex items-center gap-1.5 text-xs text-slate-500 dark:text-slate-400">
                    <Clock className="w-3.5 h-3.5" />
                    {t.createdAt?.toDate
                      ? format(t.createdAt.toDate(), "hh:mm a")
                      : t.date
                        ? format(new Date(t.date), "hh:mm a")
                        : "—"}
                  </div>
                  <div className="flex items-center gap-1">
                    <button
                      onClick={() => setEditingTransaction(t)}
                      title="Edit transaction"
                      className="p-1.5 text-blue-600 dark:text-blue-400 hover:bg-blue-50 dark:hover:bg-blue-500/10 rounded-lg transition"
                    >
                      <Edit2 className="w-4 h-4" />
                    </button>
                    <button
                      onClick={() => setPendingDeleteTx(t)}
                      title="Delete transaction"
                      className="p-1.5 text-red-500 dark:text-red-400 hover:bg-red-50 dark:hover:bg-red-500/10 rounded-lg transition"
                    >
                      <Trash2 className="w-4 h-4" />
                    </button>
                  </div>
                </div>
              </div>
            ))}
          </div>
        </div>
      ))}
    </div>
  );

  return (
    <div className="min-h-screen bg-[#F6F7F9] dark:bg-[#0D1117] p-4 sm:p-8 pb-24 md:pb-8 transition-colors">
      <div className="max-w-7xl mx-auto">
        {/* Top Header */}
        <div className="flex flex-col sm:flex-row justify-between items-start sm:items-center gap-3 mb-5">
          <div>
            <h1 className="text-2xl sm:text-3xl font-bold text-slate-900 dark:text-slate-100 tracking-tight">
              Transaction History
            </h1>
            <p className="text-slate-500 dark:text-slate-400 text-xs sm:text-sm mt-0.5">
              {isCustomDateFilterActive
                ? `Showing ${baseFilteredTransactions.length} transaction${baseFilteredTransactions.length === 1 ? "" : "s"
                } across ${sortedMonthGroups.length} month${sortedMonthGroups.length === 1 ? "" : "s"
                }`
                : `${currentMonthTransactions.length} of ${transactions.length} total transactions`}
            </p>
          </div>
          <div className="flex flex-wrap items-center gap-2">
            <button
              type="button"
              onClick={() => setShowCategoryModal(true)}
              className="flex items-center gap-1.5 px-3 py-2 text-xs sm:text-sm font-semibold text-blue-700 dark:text-blue-400 bg-blue-50 dark:bg-blue-500/15 border border-blue-200/80 dark:border-blue-500/30 rounded-xl hover:bg-blue-100 dark:hover:bg-blue-500/25 transition"
            >
              <PieChartIcon className="w-4 h-4" />
              <span>Categories</span>
            </button>
            {hasActiveFilters && (
              <button
                onClick={clearFilters}
                className="flex items-center gap-1.5 px-3 py-2 text-xs sm:text-sm text-slate-600 dark:text-slate-300 bg-white dark:bg-[#161B22] border border-slate-200 dark:border-[#272E3A] rounded-xl hover:bg-slate-50 dark:hover:bg-[#1E2530] transition shadow-xs"
              >
                <X className="w-4 h-4" />
                Clear Filters
              </button>
            )}
          </div>
        </div>

        {/* Search & Filters Card */}
        <div className="bg-white dark:bg-[#161B22] rounded-2xl shadow-xs border border-slate-200/80 dark:border-[#272E3A] mb-5 overflow-hidden">
          <div className="p-3.5 sm:p-4 flex flex-col sm:flex-row gap-3 items-stretch sm:items-center justify-between">
            <div className="relative flex-1">
              <Search className="absolute left-3.5 top-1/2 -translate-y-1/2 w-4 h-4 text-slate-400" />
              <input
                type="text"
                value={searchQuery}
                onChange={(e) => setSearchQuery(e.target.value)}
                placeholder="Search transactions by description or category..."
                className="w-full pl-10 pr-4 py-2.5 bg-slate-50 dark:bg-[#1E2530] border border-slate-200 dark:border-[#333D4D] rounded-xl text-sm text-slate-900 dark:text-slate-100 placeholder:text-slate-400 focus:outline-none focus:ring-2 focus:ring-blue-500 transition"
              />
            </div>

            <button
              onClick={() => setIsFilterOpen(!isFilterOpen)}
              className={`flex items-center justify-center gap-2 px-4 py-2.5 text-sm font-semibold rounded-xl border transition whitespace-nowrap ${isFilterOpen
                  ? "bg-blue-600 text-white border-blue-600 shadow-xs"
                  : hasActiveFilters
                    ? "bg-blue-50 dark:bg-blue-500/15 text-blue-700 dark:text-blue-400 border-blue-300 dark:border-blue-500/40"
                    : "bg-slate-50 dark:bg-[#1E2530] text-slate-700 dark:text-slate-200 border-slate-200 dark:border-[#333D4D] hover:bg-slate-100 dark:hover:bg-[#272E3A]"
                }`}
            >
              <Filter className="w-4 h-4" />
              Filters
              {!isFilterOpen && hasActiveFilters && (
                <span className="w-2 h-2 rounded-full bg-blue-600 dark:bg-blue-400" />
              )}
              {isFilterOpen ? (
                <ChevronUp className="w-4 h-4" />
              ) : (
                <ChevronDown className="w-4 h-4" />
              )}
            </button>
          </div>

          {isFilterOpen && (
            <div className="p-4 border-t border-slate-100 dark:border-[#272E3A] bg-slate-50/70 dark:bg-[#1E2530]/60">
              <div className="grid grid-cols-1 md:grid-cols-2 lg:grid-cols-4 gap-3.5">
                <div>
                  <label className="block text-xs font-semibold uppercase tracking-wider text-slate-500 dark:text-slate-400 mb-1">
                    Transaction Type
                  </label>
                  <select
                    value={filter.type}
                    onChange={(e) =>
                      setFilter({ ...filter, type: e.target.value })
                    }
                    className="w-full px-3 py-2 border border-slate-200 dark:border-[#333D4D] rounded-xl text-sm bg-white dark:bg-[#161B22] text-slate-900 dark:text-slate-100 focus:outline-none focus:ring-2 focus:ring-blue-500"
                  >
                    <option value="all">All Types</option>
                    <option value="income">Income</option>
                    <option value="expense">Expense</option>
                    <option value="transfer">Transfer</option>
                  </select>
                </div>

                <div>
                  <label className="block text-xs font-semibold uppercase tracking-wider text-slate-500 dark:text-slate-400 mb-1">
                    Account
                  </label>
                  <select
                    value={filter.accountId}
                    onChange={(e) =>
                      setFilter({ ...filter, accountId: e.target.value })
                    }
                    className="w-full px-3 py-2 border border-slate-200 dark:border-[#333D4D] rounded-xl text-sm bg-white dark:bg-[#161B22] text-slate-900 dark:text-slate-100 focus:outline-none focus:ring-2 focus:ring-blue-500"
                  >
                    <option value="">All Accounts</option>
                    {accounts.map((acc) => (
                      <option key={acc.id} value={acc.id}>
                        {acc.name}
                      </option>
                    ))}
                  </select>
                </div>

                <div>
                  <label className="block text-xs font-semibold uppercase tracking-wider text-slate-500 dark:text-slate-400 mb-1">
                    Start Date (From)
                  </label>
                  <input
                    type="date"
                    value={dateRange.start}
                    onChange={(e) =>
                      setDateRange({ ...dateRange, start: e.target.value })
                    }
                    className="w-full px-3 py-2 border border-slate-200 dark:border-[#333D4D] rounded-xl text-sm bg-white dark:bg-[#161B22] text-slate-900 dark:text-slate-100 focus:outline-none focus:ring-2 focus:ring-blue-500"
                  />
                </div>

                <div>
                  <label className="block text-xs font-semibold uppercase tracking-wider text-slate-500 dark:text-slate-400 mb-1">
                    End Date (To)
                  </label>
                  <input
                    type="date"
                    value={dateRange.end}
                    onChange={(e) =>
                      setDateRange({ ...dateRange, end: e.target.value })
                    }
                    className="w-full px-3 py-2 border border-slate-200 dark:border-[#333D4D] rounded-xl text-sm bg-white dark:bg-[#161B22] text-slate-900 dark:text-slate-100 focus:outline-none focus:ring-2 focus:ring-blue-500"
                  />
                </div>
              </div>

              {isCustomDateFilterActive && (
                <div className="mt-3 pt-3 border-t border-slate-200/70 dark:border-[#272E3A] flex flex-wrap items-center justify-between gap-2 text-xs text-blue-700 dark:text-blue-400">
                  <span>
                    Date filter active: Transactions are grouped and displayed by month.
                  </span>
                  <button
                    onClick={clearDateRangeOnly}
                    className="text-xs font-semibold underline"
                  >
                    Clear date range
                  </button>
                </div>
              )}
            </div>
          )}
        </div>

        {isCustomDateFilterActive ? (
          <div className="space-y-6">
            <div className="bg-blue-50 dark:bg-blue-500/10 border border-blue-200/70 dark:border-blue-500/30 rounded-2xl p-4 flex flex-col sm:flex-row items-start sm:items-center justify-between gap-3">
              <div className="flex items-center gap-3">
                <div className="p-2 bg-blue-600 text-white rounded-xl">
                  <Layers className="w-5 h-5" />
                </div>
                <div>
                  <p className="text-sm font-bold text-slate-900 dark:text-slate-100">
                    Custom Date Range Filter Active
                  </p>
                  <p className="text-xs text-slate-600 dark:text-slate-300">
                    {dateRange.start
                      ? format(new Date(dateRange.start), "MMM dd, yyyy")
                      : "Any"}{" "}
                    to{" "}
                    {dateRange.end
                      ? format(new Date(dateRange.end), "MMM dd, yyyy")
                      : "Any"}
                  </p>
                </div>
              </div>
              <button
                onClick={clearDateRangeOnly}
                className="px-3.5 py-1.5 text-xs font-semibold text-blue-700 dark:text-blue-400 bg-white dark:bg-[#161B22] border border-blue-200 dark:border-blue-500/30 rounded-lg transition"
              >
                Switch Back to Monthly Navigator
              </button>
            </div>

            {sortedMonthGroups.length > 0 ? (
              sortedMonthGroups.map((group) => {
                const groupStats = getMonthStats(group.transactions);
                return (
                  <div
                    key={group.key}
                    className="bg-white dark:bg-[#161B22] rounded-2xl shadow-xs border border-slate-200/80 dark:border-[#272E3A] overflow-hidden"
                  >
                    <div className="p-4 sm:p-5 bg-slate-50 dark:bg-[#1E2530] border-b border-slate-100 dark:border-[#272E3A] flex flex-col sm:flex-row items-start sm:items-center justify-between gap-2">
                      <div className="flex items-center gap-2.5">
                        <Calendar className="w-5 h-5 text-blue-600 dark:text-blue-400" />
                        <h2 className="text-lg font-bold text-slate-900 dark:text-slate-100">
                          {group.label}
                        </h2>
                        <span className="text-xs px-2.5 py-0.5 rounded-full bg-blue-100 dark:bg-blue-500/20 text-blue-800 dark:text-blue-300 font-semibold">
                          {group.transactions.length} txns
                        </span>
                      </div>
                      <div className="flex items-center gap-3 text-xs font-display tabular-nums">
                        <span className="text-emerald-700 dark:text-emerald-400 font-bold">
                          +{currencySymbol}
                          {groupStats.income.toLocaleString("en-IN", {
                            minimumFractionDigits: 2,
                          })}
                        </span>
                        <span className="text-slate-300 dark:text-slate-600">
                          •
                        </span>
                        <span className="text-red-600 dark:text-red-400 font-bold">
                          −{currencySymbol}
                          {groupStats.expense.toLocaleString("en-IN", {
                            minimumFractionDigits: 2,
                          })}
                        </span>
                      </div>
                    </div>
                    {renderTransactionsTable(group.transactions)}
                    {renderTransactionsMobile(group.transactions)}
                  </div>
                );
              })
            ) : (
              <div className="bg-white dark:bg-[#161B22] rounded-2xl border border-slate-200/80 dark:border-[#272E3A] p-12 text-center text-slate-400">
                <Search className="w-10 h-10 mx-auto mb-3 opacity-40" />
                <p className="font-semibold text-slate-700 dark:text-slate-200 text-base">
                  No transactions found in this date range
                </p>
                <button
                  onClick={clearDateRangeOnly}
                  className="mt-2 text-xs text-blue-600 dark:text-blue-400 font-semibold underline"
                >
                  Reset date filter
                </button>
              </div>
            )}
          </div>
        ) : (
          <div
            onTouchStart={onTouchStart}
            onTouchMove={onTouchMove}
            onTouchEnd={onTouchEnd}
            className="space-y-4"
          >
            {/* Month Navigator Bar */}
            <div className="bg-white dark:bg-[#161B22] rounded-2xl shadow-xs border border-slate-200/80 dark:border-[#272E3A] p-4 sm:p-5">
              <div className="flex items-center justify-between gap-2">
                <button
                  onClick={handlePrevMonth}
                  className="flex items-center gap-1 px-3 py-2 text-xs sm:text-sm font-semibold text-slate-700 dark:text-slate-200 bg-slate-50 dark:bg-[#1E2530] border border-slate-200 dark:border-[#333D4D] rounded-xl hover:bg-blue-50 dark:hover:bg-blue-500/10 hover:text-blue-600 dark:hover:text-blue-400 transition"
                  title="Previous Month"
                >
                  <ChevronLeft className="w-5 h-5" />
                  <span className="hidden sm:inline">Prev Month</span>
                </button>

                <div className="text-center min-w-0">
                  <div className="flex items-center justify-center gap-2">
                    <Calendar className="w-5 h-5 text-blue-600 dark:text-blue-400 shrink-0" />
                    <h2 className="text-lg sm:text-2xl font-bold text-slate-900 dark:text-slate-100 tracking-tight truncate">
                      {format(selectedMonth, "MMMM yyyy")}
                    </h2>
                  </div>
                  <div className="flex flex-wrap items-center justify-center gap-2 sm:gap-3 mt-1.5 text-xs font-display tabular-nums">
                    <span className="font-medium text-slate-600 dark:text-slate-300">
                      {currentMonthTransactions.length} transaction
                      {currentMonthTransactions.length === 1 ? "" : "s"}
                    </span>
                    <span className="text-slate-300 dark:text-slate-600">•</span>
                    <span className="text-emerald-700 dark:text-emerald-400 font-bold">
                      +{currencySymbol}
                      {currentMonthStats.income.toLocaleString("en-IN", {
                        minimumFractionDigits: 2,
                      })}
                    </span>
                    <span className="text-slate-300 dark:text-slate-600">•</span>
                    <span className="text-red-600 dark:text-red-400 font-bold">
                      −{currencySymbol}
                      {currentMonthStats.expense.toLocaleString("en-IN", {
                        minimumFractionDigits: 2,
                      })}
                    </span>
                  </div>
                </div>

                <button
                  onClick={handleNextMonth}
                  className="flex items-center gap-1 px-3 py-2 text-xs sm:text-sm font-semibold text-slate-700 dark:text-slate-200 bg-slate-50 dark:bg-[#1E2530] border border-slate-200 dark:border-[#333D4D] rounded-xl hover:bg-blue-50 dark:hover:bg-blue-500/10 hover:text-blue-600 dark:hover:text-blue-400 transition"
                  title="Next Month"
                >
                  <span className="hidden sm:inline">Next Month</span>
                  <ChevronRight className="w-5 h-5" />
                </button>
              </div>

              <div className="mt-3 pt-3 border-t border-slate-100 dark:border-[#272E3A] flex flex-col sm:flex-row items-center justify-between gap-2 text-xs text-slate-400">
                <span className="hidden sm:inline">
                  Swipe or use arrows to browse months
                </span>
                {!isSameMonth(selectedMonth, new Date()) ? (
                  <button
                    onClick={handleToday}
                    className="font-semibold text-blue-600 dark:text-blue-400 bg-blue-50 dark:bg-blue-500/15 hover:bg-blue-100 dark:hover:bg-blue-500/25 px-3 py-1 rounded-full border border-blue-200 dark:border-blue-500/30 transition"
                  >
                    Jump to Current Month ({format(new Date(), "MMMM yyyy")})
                  </button>
                ) : (
                  <span className="text-emerald-700 dark:text-emerald-400 font-medium px-2.5 py-0.5 rounded-full bg-emerald-50 dark:bg-emerald-500/15 border border-emerald-200 dark:border-emerald-500/30">
                    ● Current Month
                  </span>
                )}
              </div>
            </div>

            <div className="bg-white dark:bg-[#161B22] rounded-2xl shadow-xs border border-slate-200/80 dark:border-[#272E3A] overflow-hidden">
              {currentMonthTransactions.length > 0 ? (
                <>
                  {renderTransactionsTable(currentMonthTransactions)}
                  {renderTransactionsMobile(currentMonthTransactions)}
                </>
              ) : (
                <div className="text-center py-16 px-4 text-slate-400">
                  <Calendar className="w-12 h-12 mx-auto mb-3 opacity-40 text-blue-500" />
                  <p className="font-bold text-slate-700 dark:text-slate-200 text-lg">
                    No transactions in {format(selectedMonth, "MMMM yyyy")}
                  </p>
                  <p className="text-xs text-slate-500 dark:text-slate-400 mt-1 max-w-sm mx-auto">
                    Use the arrows or swipe to navigate months, or record new transactions from the Dashboard.
                  </p>
                  {!isSameMonth(selectedMonth, new Date()) && (
                    <button
                      onClick={handleToday}
                      className="mt-4 px-4 py-2 text-xs font-semibold text-blue-600 dark:text-blue-400 bg-blue-50 dark:bg-blue-500/15 border border-blue-200 dark:border-blue-500/30 rounded-xl transition"
                    >
                      Return to {format(new Date(), "MMMM yyyy")}
                    </button>
                  )}
                </div>
              )}
            </div>
          </div>
        )}
      </div>

      <Suspense fallback={null}>
        {editingTransaction && (
          <EditTransactionModal
            key={editingTransaction.id}
            isOpen={Boolean(editingTransaction)}
            transaction={editingTransaction}
            accounts={accounts}
            onClose={() => setEditingTransaction(null)}
            onSave={handleSaveEdit}
            onCategoriesSynced={fetchData}
          />
        )}

        {showCategoryModal && (
          <CategorySpendingModal
            isOpen={showCategoryModal}
            onClose={() => setShowCategoryModal(false)}
            transactions={transactions}
            currencySymbol={currencySymbol}
            initialMonth={selectedMonth}
          />
        )}
      </Suspense>

      <ConfirmModal
        isOpen={Boolean(pendingDeleteTx)}
        onClose={() => setPendingDeleteTx(null)}
        onConfirm={handleConfirmDelete}
        title="Delete Transaction?"
        message={
          pendingDeleteTx
            ? `Delete "${pendingDeleteTx.category || "Transaction"}" (${currencySymbol}${Number(
              pendingDeleteTx.amount || 0
            ).toLocaleString("en-IN", {
              minimumFractionDigits: 2,
            })}) and reverse its balance adjustment?`
            : ""
        }
        confirmLabel="Delete"
        tone="danger"
      />
    </div>
  );
};

export default Transactions;
