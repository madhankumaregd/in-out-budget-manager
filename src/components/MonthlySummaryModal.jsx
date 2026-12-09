import { useRef, useState } from "react";
import { format, addMonths, subMonths } from "date-fns";
import {
  X,
  ChevronLeft,
  ChevronRight,
  BarChart2,
  TrendingUp,
  TrendingDown,
  PiggyBank,
} from "lucide-react";
import MonthlySummaryChart from "./MonthlySummaryChart";
import {
  isInitialBalanceTx,
  isTransactionInMonth,
} from "../utils/budgetHelpers";

const MonthlySummaryModal = ({
  isOpen,
  onClose,
  transactions = [],
  currencySymbol = "₹",
}) => {
  const [selectedMonth, setSelectedMonth] = useState(() => new Date());
  const touchStart = useRef(null);

  if (!isOpen) return null;

  const now = new Date();
  const isCurrentMonth =
    selectedMonth.getFullYear() === now.getFullYear() &&
    selectedMonth.getMonth() === now.getMonth();

  const handlePrevMonth = () => setSelectedMonth((m) => subMonths(m, 1));
  const handleNextMonth = () => setSelectedMonth((m) => addMonths(m, 1));
  const handleCurrentMonth = () => setSelectedMonth(new Date());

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
    if (Math.abs(dy) > Math.abs(dx) && dy > 65) {
      onClose();
    } else if (Math.abs(dx) > Math.abs(dy) && Math.abs(dx) > 50) {
      if (dx > 0) handlePrevMonth();
      else handleNextMonth();
    }
    touchStart.current = null;
  };

  const monthTxs = transactions.filter((t) =>
    isTransactionInMonth(t, selectedMonth)
  );
  const incomeTxs = monthTxs.filter(
    (t) => t.type === "income" && !isInitialBalanceTx(t)
  );
  const expenseTxs = monthTxs.filter((t) => t.type === "expense");

  const income = incomeTxs.reduce((sum, t) => sum + (Number(t.amount) || 0), 0);
  const expense = expenseTxs.reduce((sum, t) => sum + (Number(t.amount) || 0), 0);
  const netFlow = income - expense;
  const savingsRate =
    income > 0 ? Math.max(-999, Math.min(100, ((income - expense) / income) * 100)) : 0;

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
        <div className="w-full flex justify-center pb-2 cursor-grab">
          <div className="w-12 h-1.5 bg-slate-300 dark:bg-slate-600 rounded-full" />
        </div>

        <div className="flex items-start justify-between pb-4 border-b border-slate-100 dark:border-[#272E3A]">
          <div className="flex items-center gap-3">
            <div className="w-11 h-11 bg-blue-50 dark:bg-blue-500/15 rounded-2xl flex items-center justify-center shrink-0">
              <BarChart2 className="w-6 h-6 text-blue-600 dark:text-blue-400" />
            </div>
            <div>
              <h2 className="text-xl font-bold text-slate-900 dark:text-slate-100">
                Monthly Summary
              </h2>
              <p className="text-xs text-slate-500 dark:text-slate-400">
                Compare monthly income and expenses
              </p>
            </div>
          </div>
          <button
            onClick={onClose}
            className="p-2 text-slate-400 hover:text-slate-600 dark:hover:text-slate-200 hover:bg-slate-100 dark:hover:bg-white/10 rounded-xl transition"
            title="Close"
          >
            <X className="w-5 h-5" />
          </button>
        </div>

        <div className="flex items-center justify-between py-2.5 px-3 bg-slate-50 dark:bg-[#1E2530] rounded-xl my-4 border border-slate-200/80 dark:border-[#272E3A]">
          <button
            onClick={handlePrevMonth}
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
                onClick={handleCurrentMonth}
                className="text-[10px] font-semibold text-blue-600 dark:text-blue-400 bg-blue-50 dark:bg-blue-500/15 px-2 py-0.5 rounded-md mt-0.5"
              >
                Jump to Current Month
              </button>
            )}
          </div>
          <button
            onClick={handleNextMonth}
            className="p-1.5 hover:bg-slate-200/70 dark:hover:bg-white/10 rounded-lg text-slate-600 dark:text-slate-300 transition"
            title="Next Month"
          >
            <ChevronRight className="w-5 h-5" />
          </button>
        </div>

        <div className="grid grid-cols-3 gap-2.5 mb-4">
          <div className="bg-emerald-50 dark:bg-emerald-500/10 border border-emerald-200/70 dark:border-emerald-500/25 rounded-xl p-3">
            <div className="flex items-center gap-1 text-emerald-700 dark:text-emerald-400 text-[11px] font-bold">
              <TrendingUp className="w-3.5 h-3.5" />
              <span>Income</span>
            </div>
            <p className="text-sm sm:text-base font-extrabold font-display tabular-nums text-emerald-700 dark:text-emerald-400 truncate mt-1">
              +{currencySymbol}
              {income.toLocaleString("en-IN", { maximumFractionDigits: 2 })}
            </p>
            <p className="text-[10px] text-emerald-700/75 dark:text-emerald-300/70">
              {incomeTxs.length} txns
            </p>
          </div>

          <div className="bg-red-50 dark:bg-red-500/10 border border-red-200/70 dark:border-red-500/25 rounded-xl p-3">
            <div className="flex items-center gap-1 text-red-700 dark:text-red-400 text-[11px] font-bold">
              <TrendingDown className="w-3.5 h-3.5" />
              <span>Expense</span>
            </div>
            <p className="text-sm sm:text-base font-extrabold font-display tabular-nums text-red-600 dark:text-red-400 truncate mt-1">
              −{currencySymbol}
              {expense.toLocaleString("en-IN", { maximumFractionDigits: 2 })}
            </p>
            <p className="text-[10px] text-red-700/75 dark:text-red-300/70">
              {expenseTxs.length} txns
            </p>
          </div>

          <div
            className={`border rounded-xl p-3 ${
              netFlow >= 0
                ? "bg-emerald-50 dark:bg-emerald-500/10 border-emerald-200/70 dark:border-emerald-500/25"
                : "bg-red-50 dark:bg-red-500/10 border-red-200/70 dark:border-red-500/25"
            }`}
          >
            <div
              className={`flex items-center gap-1 text-[11px] font-bold ${
                netFlow >= 0
                  ? "text-emerald-700 dark:text-emerald-400"
                  : "text-red-700 dark:text-red-400"
              }`}
            >
              <PiggyBank className="w-3.5 h-3.5" />
              <span>Net Flow</span>
            </div>
            <p
              className={`text-sm sm:text-base font-extrabold font-display tabular-nums truncate mt-1 ${
                netFlow >= 0
                  ? "text-emerald-700 dark:text-emerald-400"
                  : "text-red-600 dark:text-red-400"
              }`}
            >
              {netFlow >= 0 ? "+" : "−"}
              {currencySymbol}
              {Math.abs(netFlow).toLocaleString("en-IN", {
                maximumFractionDigits: 2,
              })}
            </p>
            <p
              className={`text-[10px] ${
                netFlow >= 0
                  ? "text-emerald-700/75 dark:text-emerald-300/70"
                  : "text-red-700/75 dark:text-red-300/70"
              }`}
            >
              {income > 0 ? `${savingsRate.toFixed(0)}% saved` : "—"}
            </p>
          </div>
        </div>

        <div className="bg-slate-50 dark:bg-[#1E2530] border border-slate-200/70 dark:border-[#272E3A] rounded-2xl p-4">
          <div className="mb-2">
            <h3 className="text-sm font-bold text-slate-900 dark:text-slate-100">
              {format(selectedMonth, "MMMM yyyy")} Summary
            </h3>
            <p className="text-xs text-slate-400">Monthly cash flow comparison</p>
          </div>
          <MonthlySummaryChart
            monthShort={format(selectedMonth, "MMM")}
            income={income}
            expense={expense}
            currencySymbol={currencySymbol}
            height={280}
          />
        </div>
      </div>
    </div>
  );
};

export default MonthlySummaryModal;
