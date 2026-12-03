import { useRef, useState } from "react";
import { PieChart, Pie, Cell, ResponsiveContainer, Tooltip } from "recharts";
import { format, addMonths, subMonths } from "date-fns";
import { X, ChevronLeft, ChevronRight, PieChart as PieChartIcon, Flame } from "lucide-react";
import {
  CATEGORY_CHART_COLORS,
  isTransactionInMonth,
} from "../utils/budgetHelpers";

const CategorySpendingModal = ({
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
      // Consistent with mobile app: drag left-to-right -> prev month, right-to-left -> next month
      if (dx > 0) handlePrevMonth();
      else handleNextMonth();
    }
    touchStart.current = null;
  };

  const monthExpenses = transactions.filter(
    (t) => t.type === "expense" && isTransactionInMonth(t, selectedMonth)
  );

  const catMap = {};
  const catCounts = {};
  let totalSpent = 0;

  monthExpenses.forEach((t) => {
    const cat = t.category || "General";
    const amt = Number(t.amount) || 0;
    catMap[cat] = (catMap[cat] || 0) + amt;
    catCounts[cat] = (catCounts[cat] || 0) + 1;
    totalSpent += amt;
  });

  const sortedCategories = Object.entries(catMap)
    .map(([name, value]) => ({ name, value }))
    .sort((a, b) => b.value - a.value);

  const dominant = sortedCategories[0] || null;
  const dominantPct =
    dominant && totalSpent > 0 ? ((dominant.value / totalSpent) * 100).toFixed(1) : 0;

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
            <div className="w-11 h-11 bg-red-50 rounded-2xl flex items-center justify-center shrink-0">
              <PieChartIcon className="w-6 h-6 text-red-500" />
            </div>
            <div>
              <h2 className="text-xl font-bold text-gray-800">Spending by Category</h2>
              <p className="text-xs text-gray-500">
                Browse category spending across months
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

        {/* Total Spent Banner */}
        <div className="bg-red-50 border border-red-100 rounded-2xl p-4 flex items-center justify-between mb-4">
          <div>
            <p className="text-[11px] font-bold uppercase tracking-wider text-red-600">
              Total Spent · {format(selectedMonth, "MMMM yyyy")}
            </p>
            <p className="text-2xl font-extrabold text-red-600 mt-0.5">
              -{currencySymbol}
              {totalSpent.toLocaleString("en-IN", { minimumFractionDigits: 2 })}
            </p>
          </div>
          <div className="text-right text-xs text-gray-600">
            <p className="font-bold">{monthExpenses.length} txns</p>
            <p className="text-gray-400">{sortedCategories.length} categories</p>
          </div>
        </div>

        {sortedCategories.length === 0 ? (
          <div className="py-12 text-center bg-gray-50 rounded-2xl border border-gray-100">
            <PieChartIcon className="w-12 h-12 text-gray-300 mx-auto mb-2" />
            <p className="text-sm font-semibold text-gray-600">
              No spending recorded in {format(selectedMonth, "MMMM yyyy")}
            </p>
            <p className="text-xs text-gray-400 mt-1">
              Use arrows or swipe left / right to browse other months
            </p>
          </div>
        ) : (
          <>
            {dominant && (
              <div className="bg-gradient-to-r from-red-50 to-rose-50 border border-red-200/60 rounded-2xl p-3.5 flex items-center gap-3 mb-4">
                <div className="w-10 h-10 rounded-full bg-red-500/15 flex items-center justify-center shrink-0">
                  <Flame className="w-5 h-5 text-red-600" />
                </div>
                <div>
                  <p className="text-[10px] font-extrabold uppercase tracking-wider text-red-600">
                    Top Spending Category
                  </p>
                  <p className="text-sm font-bold text-gray-800">
                    {dominant.name} · {dominantPct}%
                  </p>
                  <p className="text-xs text-gray-500">
                    {currencySymbol}
                    {dominant.value.toLocaleString("en-IN", {
                      minimumFractionDigits: 2,
                    })}{" "}
                    across {catCounts[dominant.name] || 1} txn(s)
                  </p>
                </div>
              </div>
            )}

            <div className="bg-gray-50 border border-gray-100 rounded-2xl p-4">
              <div className="w-full h-56">
                <ResponsiveContainer width="100%" height="100%">
                  <PieChart>
                    <Pie
                      data={sortedCategories}
                      cx="50%"
                      cy="50%"
                      innerRadius={48}
                      outerRadius={80}
                      paddingAngle={2}
                      dataKey="value"
                    >
                      {sortedCategories.map((entry, idx) => (
                        <Cell
                          key={entry.name}
                          fill={CATEGORY_CHART_COLORS[idx % CATEGORY_CHART_COLORS.length]}
                        />
                      ))}
                    </Pie>
                    <Tooltip
                      formatter={(value) =>
                        `${currencySymbol}${Number(value).toLocaleString("en-IN", {
                          minimumFractionDigits: 2,
                        })}`
                      }
                    />
                  </PieChart>
                </ResponsiveContainer>
              </div>

              <div className="border-t border-gray-200 pt-4 mt-2 space-y-3">
                {sortedCategories.map((cat, idx) => {
                  const color = CATEGORY_CHART_COLORS[idx % CATEGORY_CHART_COLORS.length];
                  const pct = totalSpent > 0 ? (cat.value / totalSpent) * 100 : 0;
                  return (
                    <div key={cat.name}>
                      <div className="flex items-center justify-between text-xs mb-1">
                        <div className="flex items-center gap-2 min-w-0">
                          <span
                            className="w-2.5 h-2.5 rounded-full shrink-0"
                            style={{ backgroundColor: color }}
                          />
                          <span className="font-bold text-gray-800 truncate">
                            {cat.name}
                          </span>
                        </div>
                        <div className="flex items-center gap-2 shrink-0">
                          <span className="text-gray-400">
                            {catCounts[cat.name] || 1} tx · {pct.toFixed(1)}%
                          </span>
                          <span className="font-bold text-gray-800">
                            {currencySymbol}
                            {cat.value.toLocaleString("en-IN", {
                              minimumFractionDigits: 2,
                            })}
                          </span>
                        </div>
                      </div>
                      <div className="w-full h-1.5 bg-gray-200 rounded-full overflow-hidden">
                        <div
                          className="h-full rounded-full"
                          style={{
                            width: `${Math.min(100, pct)}%`,
                            backgroundColor: color,
                          }}
                        />
                      </div>
                    </div>
                  );
                })}
              </div>
            </div>
          </>
        )}
      </div>
    </div>
  );
};

export default CategorySpendingModal;
