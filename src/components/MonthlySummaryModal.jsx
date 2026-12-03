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
        className="bg-white rounded-t-3xl sm:rounded-2xl max-w-2xl w-full max-h-[90vh] overflow-y-auto p-5 sm:p-6 shadow-2xl border border-gray-100 flex flex-col"
      >
        <div className="w-full flex justify-center pb-2 cursor-grab">
          <div className="w-12 h-1.5 bg-gray-300 rounded-full" />
        </div>

        {/* Header */}
        <div className="flex items-start justify-between pb-4 border-b border-gray-100">
          <div className="flex items-center gap-3">
            <div className="w-11 h-11 bg-indigo-50 rounded-2xl flex items-center justify-center shrink-0">
              <BarChart2 className="w-6 h-6 text-indigo-600" />
            </div>
            <div>
              <h2 className="text-xl font-bold text-gray-800">Monthly Summary</h2>
              <p className="text-xs text-gray-500">
                Compare monthly income and expenses
              </p>
            </div>
          </div>
          <button
            onClick={onClose}
            className="p-2 text-gray-400 hover:text-gray-600 hover:bg-gray-100 rounded-xl transition"
            title="Close"
          >
            <X className="w-5 h-5" />
          </button>
        </div>

        {/* Month Navigator */}
        <div className="flex items-center justify-between py-2.5 px-3 bg-gray-50 rounded-xl my-4 border border-gray-100">
          <button
            onClick={handlePrevMonth}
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
                onClick={handleCurrentMonth}
                className="text-[10px] font-semibold text-violet-600 hover:text-violet-700 bg-violet-50 px-2 py-0.5 rounded-md mt-0.5"
              >
                Jump to Current Month
              </button>
            )}
          </div>
          <button
            onClick={handleNextMonth}
            className="p-1.5 hover:bg-gray-200/70 rounded-lg text-gray-600 transition"
            title="Next Month"
          >
            <ChevronRight className="w-5 h-5" />
          </button>
        </div>

        {/* Summary Stat Pills */}
        <div className="grid grid-cols-3 gap-2.5 mb-4">
          <div className="bg-emerald-50 border border-emerald-100 rounded-xl p-3">
            <div className="flex items-center gap-1 text-emerald-700 text-[11px] font-bold">
              <TrendingUp className="w-3.5 h-3.5" />
              <span>Income</span>
            </div>
            <p className="text-sm sm:text-base font-extrabold text-emerald-600 truncate mt-1">
              +{currencySymbol}
              {income.toLocaleString("en-IN", { maximumFractionDigits: 2 })}
            </p>
            <p className="text-[10px] text-emerald-700/75">{incomeTxs.length} txns</p>
          </div>

          <div className="bg-red-50 border border-red-100 rounded-xl p-3">
            <div className="flex items-center gap-1 text-red-700 text-[11px] font-bold">
              <TrendingDown className="w-3.5 h-3.5" />
              <span>Expense</span>
            </div>
            <p className="text-sm sm:text-base font-extrabold text-red-600 truncate mt-1">
              -{currencySymbol}
              {expense.toLocaleString("en-IN", { maximumFractionDigits: 2 })}
            </p>
            <p className="text-[10px] text-red-700/75">{expenseTxs.length} txns</p>
          </div>

          <div
            className={`border rounded-xl p-3 ${
              netFlow >= 0
                ? "bg-emerald-50 border-emerald-100"
                : "bg-red-50 border-red-100"
            }`}
          >
            <div
              className={`flex items-center gap-1 text-[11px] font-bold ${
                netFlow >= 0 ? "text-emerald-700" : "text-red-700"
              }`}
            >
              <PiggyBank className="w-3.5 h-3.5" />
              <span>Net Flow</span>
            </div>
            <p
              className={`text-sm sm:text-base font-extrabold truncate mt-1 ${
                netFlow >= 0 ? "text-emerald-600" : "text-red-600"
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
                netFlow >= 0 ? "text-emerald-700/75" : "text-red-700/75"
              }`}
            >
              {income > 0 ? `${savingsRate.toFixed(0)}% saved` : "—"}
            </p>
          </div>
        </div>

        {/* Bar Chart */}
        <div className="bg-gray-50 border border-gray-100 rounded-2xl p-4">
          <div className="mb-2">
            <h3 className="text-sm font-bold text-gray-800">
              {format(selectedMonth, "MMMM yyyy")} Summary
            </h3>
            <p className="text-xs text-gray-400">Monthly cash flow comparison</p>
          </div>
          <MonthlySummaryChart
            monthShort={format(selectedMonth, "MMM")}
            income={income}
            expense={expense}
            currencySymbol={currencySymbol}
            height={300}
          />
        </div>
      </div>
    </div>
  );
};

export default MonthlySummaryModal;
