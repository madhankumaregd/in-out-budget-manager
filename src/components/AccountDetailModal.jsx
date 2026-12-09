import { useRef, useState } from "react";
import {
  LineChart,
  Line,
  XAxis,
  YAxis,
  Tooltip,
  ResponsiveContainer,
} from "recharts";
import { format } from "date-fns";
import {
  X,
  Edit2,
  Trash2,
  Building,
  CreditCard,
  Wallet,
  ArrowUpRight,
  ArrowDownRight,
  ArrowLeftRight,
  TrendingUp,
  Clock,
  ChevronLeft,
  ChevronRight,
} from "lucide-react";
import {
  getAccountBalanceHistory,
  isInitialBalanceTx,
} from "../utils/budgetHelpers";
import { useTheme } from "../contexts/ThemeContext";

const AccountIcon = ({ type }) => {
  if (type === "bank")
    return <Building className="w-6 h-6 text-blue-600 dark:text-blue-400" />;
  if (type === "credit_card")
    return <CreditCard className="w-6 h-6 text-blue-600 dark:text-blue-400" />;
  return <Wallet className="w-6 h-6 text-blue-600 dark:text-blue-400" />;
};

const AccountDetailModal = ({
  account,
  isOpen,
  onClose,
  transactions = [],
  currencySymbol = "₹",
  onEdit,
  onDelete,
}) => {
  const { isDark } = useTheme();
  const touchStart = useRef(null);
  const [selectedMonth, setSelectedMonth] = useState(() => new Date());

  if (!isOpen || !account) return null;

  const handleTouchStart = (e) => {
    touchStart.current = {
      x: e.targetTouches[0].clientX,
      y: e.targetTouches[0].clientY,
    };
  };

  const prevMonth = () => {
    setSelectedMonth(
      (prev) => new Date(prev.getFullYear(), prev.getMonth() - 1, 1)
    );
  };

  const nextMonth = () => {
    setSelectedMonth(
      (prev) => new Date(prev.getFullYear(), prev.getMonth() + 1, 1)
    );
  };

  const jumpToCurrentMonth = () => {
    setSelectedMonth(new Date());
  };

  const handleTouchEnd = (e) => {
    if (!touchStart.current) return;
    const dx = e.changedTouches[0].clientX - touchStart.current.x;
    const dy = e.changedTouches[0].clientY - touchStart.current.y;
    if (Math.abs(dy) > Math.abs(dx) && dy > 60) {
      onClose();
    } else if (Math.abs(dx) > Math.abs(dy) && Math.abs(dx) > 50) {
      if (dx > 0) prevMonth();
      else nextMonth();
    }
    touchStart.current = null;
  };

  const now = new Date();
  const isCurrentMonth =
    selectedMonth.getFullYear() === now.getFullYear() &&
    selectedMonth.getMonth() === now.getMonth();

  const isSameMonth = (d1, d2) =>
    d1.getFullYear() === d2.getFullYear() && d1.getMonth() === d2.getMonth();

  const accountTransactions = transactions.filter(
    (t) => t.fromAccountId === account.id || t.toAccountId === account.id
  );

  const monthTransactions = accountTransactions.filter((t) => {
    if (!t.date) return false;
    return isSameMonth(new Date(t.date), selectedMonth);
  });

  const monthIncomeTxs = monthTransactions.filter(
    (t) => t.type === "income" && !isInitialBalanceTx(t)
  );
  const monthExpenseTxs = monthTransactions.filter(
    (t) => t.type === "expense"
  );
  const monthIncome = monthIncomeTxs.reduce(
    (sum, t) => sum + (Number(t.amount) || 0),
    0
  );
  const monthExpense = monthExpenseTxs.reduce(
    (sum, t) => sum + (Number(t.amount) || 0),
    0
  );

  const formatYAxis = (value) => {
    const locale = currencySymbol === "₹" ? "en-IN" : "en-US";
    return new Intl.NumberFormat(locale, {
      notation: "compact",
      compactDisplay: "short",
      maximumFractionDigits: 1,
    }).format(value);
  };

  const balanceHistory = getAccountBalanceHistory(
    account.id,
    account.balance || 0,
    transactions,
    selectedMonth
  );

  const axisColor = isDark ? "#333D4D" : "#E2E8F0";
  const tickColor = isDark ? "#94A3B8" : "#64748B";
  const lineColor = isDark ? "#60A5FA" : "#2563EB";

  return (
    <div
      className="fixed inset-0 z-50 bg-black/60 backdrop-blur-xs flex items-end sm:items-center justify-center p-0 sm:p-4"
      onClick={onClose}
    >
      <div
        onClick={(e) => e.stopPropagation()}
        onTouchStart={handleTouchStart}
        onTouchEnd={handleTouchEnd}
        className="bg-white dark:bg-[#161B22] rounded-t-3xl sm:rounded-2xl max-w-2xl w-full max-h-[90vh] overflow-y-auto p-5 sm:p-6 shadow-2xl border border-slate-200 dark:border-[#272E3A] flex flex-col"
      >
        <div className="w-full flex justify-center pb-2 cursor-grab active:cursor-grabbing">
          <div className="w-12 h-1.5 bg-slate-300 dark:bg-slate-600 rounded-full transition" />
        </div>

        {/* Header */}
        <div className="flex items-start justify-between pb-4 border-b border-slate-100 dark:border-[#272E3A]">
          <div className="flex items-center gap-3 min-w-0">
            <div className="w-12 h-12 bg-blue-50 dark:bg-blue-500/15 rounded-2xl flex items-center justify-center shrink-0">
              <AccountIcon type={account.type} />
            </div>
            <div className="min-w-0">
              <h2 className="text-xl sm:text-2xl font-bold text-slate-900 dark:text-slate-100 truncate">
                {account.name}
              </h2>
              <p className="text-xs text-slate-500 dark:text-slate-400 capitalize">
                {account.type?.replace("_", " ")} Account
              </p>
            </div>
          </div>

          <button
            onClick={onClose}
            className="p-2 text-slate-400 hover:text-slate-600 dark:hover:text-slate-200 hover:bg-slate-100 dark:hover:bg-white/10 rounded-xl transition shrink-0"
            title="Close"
          >
            <X className="w-5 h-5" />
          </button>
        </div>

        {/* Balance + Single Edit & Confirmed Delete Buttons */}
        <div className="py-4 flex flex-col sm:flex-row sm:items-center justify-between gap-3 bg-slate-50 dark:bg-[#1E2530] -mx-5 sm:-mx-6 px-5 sm:px-6 border-b border-slate-100 dark:border-[#272E3A]">
          <div>
            <span className="text-xs font-semibold uppercase tracking-wider text-slate-500 dark:text-slate-400">
              Current Account Balance
            </span>
            <p className="text-2xl sm:text-3xl font-extrabold font-display tabular-nums text-blue-600 dark:text-blue-400">
              {currencySymbol}
              {account.balance?.toLocaleString("en-IN", {
                minimumFractionDigits: 2,
              })}
            </p>
          </div>

          {(onEdit || onDelete) && (
            <div className="flex items-center gap-2">
              {onEdit && (
                <button
                  onClick={() => {
                    onClose();
                    onEdit(account.id);
                  }}
                  className="flex items-center gap-1.5 px-3.5 py-2 text-xs font-semibold text-blue-700 dark:text-blue-400 bg-blue-50 dark:bg-blue-500/15 hover:bg-blue-100 dark:hover:bg-blue-500/25 rounded-xl transition border border-blue-200 dark:border-blue-500/30"
                >
                  <Edit2 className="w-3.5 h-3.5" />
                  Edit Account
                </button>
              )}
              {onDelete && (
                <button
                  onClick={() => {
                    onClose();
                    onDelete(account.id);
                  }}
                  className="flex items-center gap-1.5 px-3.5 py-2 text-xs font-semibold text-red-600 dark:text-red-400 bg-red-50 dark:bg-red-500/15 hover:bg-red-100 dark:hover:bg-red-500/25 rounded-xl transition border border-red-200 dark:border-red-500/30"
                >
                  <Trash2 className="w-3.5 h-3.5" />
                  Delete Account
                </button>
              )}
            </div>
          )}
        </div>

        {/* Month Navigator */}
        <div className="flex items-center justify-between py-2.5 px-3 bg-slate-50 dark:bg-[#1E2530] rounded-xl my-3 border border-slate-200/70 dark:border-[#272E3A]">
          <button
            onClick={prevMonth}
            className="p-1.5 hover:bg-slate-200/70 dark:hover:bg-white/10 rounded-lg text-slate-600 dark:text-slate-300 transition"
            title="Previous Month"
          >
            <ChevronLeft className="w-5 h-5" />
          </button>
          <div className="flex flex-col items-center">
            <span className="text-sm font-bold text-slate-900 dark:text-slate-100">
              {format(selectedMonth, "MMMM yyyy")}
            </span>
            {!isCurrentMonth && (
              <button
                onClick={jumpToCurrentMonth}
                className="text-[10px] font-semibold text-blue-600 dark:text-blue-400 bg-blue-50 dark:bg-blue-500/15 px-2 py-0.5 rounded-md mt-0.5"
              >
                Jump to Current Month
              </button>
            )}
          </div>
          <button
            onClick={nextMonth}
            className="p-1.5 hover:bg-slate-200/70 dark:hover:bg-white/10 rounded-lg text-slate-600 dark:text-slate-300 transition"
            title="Next Month"
          >
            <ChevronRight className="w-5 h-5" />
          </button>
        </div>

        {/* Income & Expense Summary */}
        <div className="grid grid-cols-2 gap-3 py-2 border-b border-slate-100 dark:border-[#272E3A]">
          <div className="bg-emerald-50 dark:bg-emerald-500/15 border border-emerald-200/80 dark:border-emerald-500/30 rounded-2xl p-4">
            <div className="flex items-center justify-between mb-1.5">
              <div className="w-8 h-8 rounded-lg bg-emerald-100 dark:bg-emerald-500/20 flex items-center justify-center">
                <ArrowUpRight className="w-4 h-4 text-emerald-700 dark:text-emerald-400" />
              </div>
              <span className="text-xs font-semibold text-emerald-800 dark:text-emerald-300">
                Income
              </span>
            </div>
            <p className="text-lg sm:text-2xl font-bold font-display tabular-nums text-emerald-700 dark:text-emerald-400 truncate">
              +{currencySymbol}
              {monthIncome.toLocaleString("en-IN", {
                minimumFractionDigits: 2,
                maximumFractionDigits: 2,
              })}
            </p>
            <p className="text-[11px] text-emerald-700/80 dark:text-emerald-300/75 mt-1">
              From {monthIncomeTxs.length} txns
            </p>
          </div>

          <div className="bg-red-50 dark:bg-red-500/15 border border-red-200/80 dark:border-red-500/30 rounded-2xl p-4">
            <div className="flex items-center justify-between mb-1.5">
              <div className="w-8 h-8 rounded-lg bg-red-100 dark:bg-red-500/20 flex items-center justify-center">
                <ArrowDownRight className="w-4 h-4 text-red-600 dark:text-red-400" />
              </div>
              <span className="text-xs font-semibold text-red-800 dark:text-red-300">
                Expense
              </span>
            </div>
            <p className="text-lg sm:text-2xl font-bold font-display tabular-nums text-red-600 dark:text-red-400 truncate">
              −{currencySymbol}
              {monthExpense.toLocaleString("en-IN", {
                minimumFractionDigits: 2,
                maximumFractionDigits: 2,
              })}
            </p>
            <p className="text-[11px] text-red-700/80 dark:text-red-300/75 mt-1">
              From {monthExpenseTxs.length} txns
            </p>
          </div>
        </div>

        {/* Balance Trend Graph */}
        <div className="py-4 border-b border-slate-100 dark:border-[#272E3A]">
          <div className="flex items-center justify-between mb-3 gap-2">
            <h4 className="text-sm font-bold text-slate-800 dark:text-slate-200 flex items-center gap-2">
              <TrendingUp className="w-4 h-4 text-blue-600 dark:text-blue-400" />
              Balance Trend ({format(selectedMonth, "MMM yyyy")})
            </h4>
            <span className="text-[11px] text-slate-400 font-medium">
              {isCurrentMonth
                ? `Today (${format(now, "MMM d")})`
                : format(
                    new Date(
                      selectedMonth.getFullYear(),
                      selectedMonth.getMonth() + 1,
                      0
                    ),
                    "MMM d"
                  )}
            </span>
          </div>

          <div className="w-full h-52 rounded-xl pt-2">
            <ResponsiveContainer width="100%" height="100%">
              <LineChart data={balanceHistory}>
                <XAxis
                  dataKey="date"
                  tickFormatter={(_val, idx) =>
                    balanceHistory[idx]?.label ||
                    (_val ? format(new Date(_val), "MM/dd") : "")
                  }
                  tick={{ fontSize: 11, fill: tickColor }}
                  axisLine={{ stroke: axisColor }}
                  tickLine={false}
                />
                <YAxis
                  tickFormatter={formatYAxis}
                  width={58}
                  tick={{ fontSize: 11, fill: tickColor }}
                  axisLine={{ stroke: axisColor }}
                  tickLine={false}
                />
                <Tooltip
                  labelFormatter={(date) =>
                    format(new Date(date), "MMM dd, yyyy")
                  }
                  formatter={(value) => [
                    `${currencySymbol}${value.toLocaleString("en-IN", {
                      minimumFractionDigits: 2,
                    })}`,
                    "Balance",
                  ]}
                  contentStyle={{
                    backgroundColor: isDark ? "#0D1117" : "#0F172A",
                    borderRadius: "10px",
                    border: isDark ? "1px solid #272E3A" : "none",
                    color: "#fff",
                    fontSize: "12px",
                  }}
                />
                <Line
                  type="monotone"
                  dataKey="balance"
                  stroke={lineColor}
                  strokeWidth={2.5}
                  dot={{ r: 3, fill: lineColor }}
                  activeDot={{ r: 6 }}
                />
              </LineChart>
            </ResponsiveContainer>
          </div>
        </div>

        {/* Recent Transactions */}
        <div className="pt-4">
          <div className="flex items-center justify-between mb-3">
            <h4 className="text-sm font-bold text-slate-800 dark:text-slate-200 flex items-center gap-2">
              <Clock className="w-4 h-4 text-blue-600 dark:text-blue-400" />
              Recent Transactions ({monthTransactions.length})
            </h4>
            <span className="text-xs text-slate-400">
              {format(selectedMonth, "MMMM yyyy")}
            </span>
          </div>

          <div className="space-y-2 max-h-64 overflow-y-auto pr-1">
            {monthTransactions.map((t) => {
              const isIncome = t.type === "income";
              const isTransferIn =
                t.type === "transfer" && t.toAccountId === account.id;
              const isPositive = isIncome || isTransferIn;

              return (
                <div
                  key={t.id}
                  className="flex items-center justify-between p-3 bg-slate-50 dark:bg-[#1E2530] rounded-xl"
                >
                  <div className="flex items-center gap-3 min-w-0">
                    <div
                      className={`p-2 rounded-lg shrink-0 ${
                        t.type === "transfer"
                          ? "bg-teal-50 dark:bg-teal-500/15 text-teal-700 dark:text-teal-400"
                          : isPositive
                          ? "bg-emerald-50 dark:bg-emerald-500/15 text-emerald-700 dark:text-emerald-400"
                          : "bg-red-50 dark:bg-red-500/15 text-red-600 dark:text-red-400"
                      }`}
                    >
                      {t.type === "transfer" ? (
                        <ArrowLeftRight className="w-4 h-4" />
                      ) : isPositive ? (
                        <ArrowUpRight className="w-4 h-4" />
                      ) : (
                        <ArrowDownRight className="w-4 h-4" />
                      )}
                    </div>
                    <div className="min-w-0">
                      <p className="text-sm font-semibold text-slate-900 dark:text-slate-100 truncate">
                        {t.description || t.category || "Transaction"}
                      </p>
                      <p className="text-xs text-slate-400">
                        {format(new Date(t.date), "MMM dd, yyyy")}
                        {t.type === "transfer"
                          ? isTransferIn
                            ? " · Transfer In"
                            : " · Transfer Out"
                          : ` · ${t.category || ""}`}
                      </p>
                    </div>
                  </div>

                  <p
                    className={`text-sm font-bold font-display tabular-nums whitespace-nowrap ml-2 ${
                      isPositive
                        ? "text-emerald-700 dark:text-emerald-400"
                        : "text-red-600 dark:text-red-400"
                    }`}
                  >
                    {isPositive ? "+" : "−"}
                    {currencySymbol}
                    {t.amount.toLocaleString("en-IN", {
                      minimumFractionDigits: 2,
                    })}
                  </p>
                </div>
              );
            })}

            {monthTransactions.length === 0 && (
              <div className="py-8 text-center text-slate-400 text-sm">
                No transactions recorded for {format(selectedMonth, "MMMM yyyy")}.
              </div>
            )}
          </div>
        </div>
      </div>
    </div>
  );
};

export default AccountDetailModal;
