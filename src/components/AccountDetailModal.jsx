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
import { getAccountBalanceHistory, isInitialBalanceTx } from "../utils/budgetHelpers";

const AccountIcon = ({ type }) => {
  if (type === "bank") return <Building className="w-6 h-6 text-violet-600" />;
  if (type === "credit_card") return <CreditCard className="w-6 h-6 text-violet-600" />;
  return <Wallet className="w-6 h-6 text-violet-600" />;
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
  const touchStart = useRef(null);
  const [selectedMonth, setSelectedMonth] = useState(() => new Date());

  if (!isOpen || !account) return null;

  const handleTouchStart = (e) => {
    touchStart.current = {
      x: e.targetTouches[0].clientX,
      y: e.targetTouches[0].clientY,
    };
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

  const prevMonth = () => {
    setSelectedMonth((prev) => new Date(prev.getFullYear(), prev.getMonth() - 1, 1));
  };

  const nextMonth = () => {
    setSelectedMonth((prev) => new Date(prev.getFullYear(), prev.getMonth() + 1, 1));
  };

  const jumpToCurrentMonth = () => {
    setSelectedMonth(new Date());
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
    const d = new Date(t.date);
    return isSameMonth(d, selectedMonth);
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

  return (
    <div
      className="fixed inset-0 z-50 bg-black/60 backdrop-blur-xs flex items-end sm:items-center justify-center p-0 sm:p-4"
      onClick={onClose}
    >
      <div
        onClick={(e) => e.stopPropagation()}
        onTouchStart={handleTouchStart}
        onTouchEnd={handleTouchEnd}
        className="bg-white rounded-t-3xl sm:rounded-2xl max-w-2xl w-full max-h-[90vh] overflow-y-auto p-5 sm:p-6 shadow-2xl border border-gray-100 flex flex-col"
      >
        {/* Swipe down handle (touch gesture indicator) */}
        <div className="w-full flex justify-center pb-2 cursor-grab active:cursor-grabbing">
          <div className="w-12 h-1.5 bg-gray-300 hover:bg-gray-400 rounded-full transition" />
        </div>

        {/* Modal Header */}
        <div className="flex items-start justify-between pb-4 border-b border-gray-100">
          <div className="flex items-center gap-3">
            <div className="w-12 h-12 bg-gradient-to-br from-indigo-100 to-purple-100 rounded-2xl flex items-center justify-center shrink-0">
              <AccountIcon type={account.type} />
            </div>
            <div>
              <h2 className="text-xl sm:text-2xl font-bold text-gray-800">
                {account.name}
              </h2>
              <p className="text-xs text-gray-500 capitalize">
                {account.type?.replace("_", " ")} Account
              </p>
            </div>
          </div>

          <div className="flex items-center gap-2">
            <button
              onClick={onClose}
              className="p-2 text-gray-400 hover:text-gray-600 hover:bg-gray-100 rounded-xl transition"
              title="Close"
            >
              <X className="w-5 h-5" />
            </button>
          </div>
        </div>

        {/* Account Value & Action Buttons */}
        <div className="py-4 flex flex-col sm:flex-row sm:items-center justify-between gap-3 bg-gradient-to-r from-gray-50 via-violet-50/20 to-gray-50 -mx-5 sm:-mx-6 px-5 sm:px-6 border-b border-gray-100">
          <div>
            <span className="text-xs font-semibold uppercase tracking-wider text-gray-500">
              Current Account Balance
            </span>
            <p className="text-2xl sm:text-3xl font-extrabold bg-gradient-to-r from-violet-600 to-purple-600 bg-clip-text text-transparent">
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
                  className="flex items-center gap-1.5 px-3.5 py-2 text-xs font-semibold text-violet-700 bg-violet-50 hover:bg-violet-100 rounded-xl transition border border-violet-200"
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
                  className="flex items-center gap-1.5 px-3.5 py-2 text-xs font-semibold text-red-600 bg-red-50 hover:bg-red-100 rounded-xl transition border border-red-200"
                >
                  <Trash2 className="w-3.5 h-3.5" />
                  Delete Account
                </button>
              )}
            </div>
          )}
        </div>

        {/* Month Navigator Header (Arrows, Month Name, Jump to Current Month) */}
        <div className="flex items-center justify-between py-2.5 px-3 bg-gray-50/80 rounded-xl my-3 border border-gray-100">
          <button
            onClick={prevMonth}
            className="p-1.5 hover:bg-gray-200/70 rounded-lg text-gray-600 transition"
            title="Previous Month"
          >
            <ChevronLeft className="w-5 h-5" />
          </button>
          <div className="flex flex-col items-center">
            <span className="text-sm font-bold text-gray-800">
              {format(selectedMonth, "MMMM yyyy")}
            </span>
            {!isCurrentMonth && (
              <button
                onClick={jumpToCurrentMonth}
                className="text-[10px] font-semibold text-violet-600 hover:text-violet-700 bg-violet-50 px-2 py-0.5 rounded-md mt-0.5"
              >
                Jump to Current Month
              </button>
            )}
          </div>
          <button
            onClick={nextMonth}
            className="p-1.5 hover:bg-gray-200/70 rounded-lg text-gray-600 transition"
            title="Next Month"
          >
            <ChevronRight className="w-5 h-5" />
          </button>
        </div>

        {/* Account Specific Income & Expense Cards (Matching Main Dashboard for Selected Month) */}
        <div className="grid grid-cols-2 gap-3 py-2 border-b border-gray-100">
          <div className="bg-gradient-to-br from-emerald-500 to-green-600 rounded-2xl p-4 text-white shadow-md shadow-emerald-500/20">
            <div className="flex items-center justify-between mb-2">
              <div className="w-8 h-8 rounded-lg bg-white/20 flex items-center justify-center">
                <ArrowUpRight className="w-5 h-5 text-white" />
              </div>
              <span className="text-xs font-medium text-emerald-100">Income</span>
            </div>
            <p className="text-xl sm:text-2xl font-bold truncate">
              +{currencySymbol}
              {monthIncome.toLocaleString("en-IN", {
                minimumFractionDigits: 2,
                maximumFractionDigits: 2,
              })}
            </p>
            <p className="text-[11px] text-emerald-100/90 mt-1">
              From {monthIncomeTxs.length} transactions
            </p>
          </div>

          <div className="bg-gradient-to-br from-rose-500 to-red-600 rounded-2xl p-4 text-white shadow-md shadow-rose-500/20">
            <div className="flex items-center justify-between mb-2">
              <div className="w-8 h-8 rounded-lg bg-white/20 flex items-center justify-center">
                <ArrowDownRight className="w-5 h-5 text-white" />
              </div>
              <span className="text-xs font-medium text-rose-100">Expense</span>
            </div>
            <p className="text-xl sm:text-2xl font-bold truncate">
              -{currencySymbol}
              {monthExpense.toLocaleString("en-IN", {
                minimumFractionDigits: 2,
                maximumFractionDigits: 2,
              })}
            </p>
            <p className="text-[11px] text-rose-100/90 mt-1">
              From {monthExpenseTxs.length} transactions
            </p>
          </div>
        </div>

        {/* Balance Trend Graph (Day-by-Day ending on Today at Right Edge) */}
        <div className="py-4 border-b border-gray-100">
          <div className="flex items-center justify-between mb-3">
            <h4 className="text-sm font-bold text-gray-700 flex items-center gap-2">
              <TrendingUp className="w-4 h-4 text-purple-600" />
              Balance Trend ({format(selectedMonth, "MMM yyyy")})
            </h4>
            <span className="text-[11px] text-gray-400 font-medium">
              {isCurrentMonth
                ? `Today (${format(now, "MMM d")}) at right`
                : `${format(new Date(selectedMonth.getFullYear(), selectedMonth.getMonth() + 1, 0), "MMM d")} at right`}
            </span>
          </div>

          <div className="w-full h-52 bg-white rounded-xl pt-2">
            <ResponsiveContainer width="100%" height="100%">
              <LineChart data={balanceHistory}>
                <XAxis
                  dataKey="date"
                  tickFormatter={(_val, idx) =>
                    balanceHistory[idx]?.label ||
                    (_val ? format(new Date(_val), "MM/dd") : "")
                  }
                  tick={{ fontSize: 11, fill: "#64748b" }}
                  axisLine={{ stroke: "#e2e8f0" }}
                  tickLine={false}
                />
                <YAxis
                  tickFormatter={formatYAxis}
                  width={60}
                  tick={{ fontSize: 11, fill: "#64748b" }}
                  axisLine={{ stroke: "#e2e8f0" }}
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
                    backgroundColor: "#1e1b4b",
                    borderRadius: "10px",
                    border: "none",
                    color: "#fff",
                    fontSize: "12px",
                  }}
                />
                <Line
                  type="monotone"
                  dataKey="balance"
                  stroke="#8B5CF6"
                  strokeWidth={2.5}
                  dot={{ r: 3, fill: "#8B5CF6" }}
                  activeDot={{ r: 6 }}
                />
              </LineChart>
            </ResponsiveContainer>
          </div>
        </div>

        {/* Recent Transactions Section */}
        <div className="pt-4">
          <div className="flex items-center justify-between mb-3">
            <h4 className="text-sm font-bold text-gray-700 flex items-center gap-2">
              <Clock className="w-4 h-4 text-violet-600" />
              Recent Transactions ({monthTransactions.length})
            </h4>
            <span className="text-xs text-gray-400">
              {format(selectedMonth, "MMMM yyyy")}
            </span>
          </div>

          <div className="space-y-2 max-h-64 overflow-y-auto pr-1">
            {monthTransactions.map((t) => {
              const isIncome = t.type === "income";
              const isTransferIn = t.type === "transfer" && t.toAccountId === account.id;
              const isPositive = isIncome || isTransferIn;

              return (
                <div
                  key={t.id}
                  className="flex items-center justify-between p-3 bg-gray-50 rounded-xl hover:bg-gray-100 transition"
                >
                  <div className="flex items-center gap-3">
                    <div
                      className={`p-2 rounded-lg shrink-0 ${
                        isPositive
                          ? "bg-green-100 text-green-600"
                          : "bg-red-100 text-red-600"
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
                    <div>
                      <p className="text-sm font-semibold text-gray-800">
                        {t.description || t.category || "Transaction"}
                      </p>
                      <p className="text-xs text-gray-400">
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
                    className={`text-sm font-bold whitespace-nowrap ${
                      isPositive ? "text-green-600" : "text-red-600"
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
              <div className="py-8 text-center text-gray-400 text-sm">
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

