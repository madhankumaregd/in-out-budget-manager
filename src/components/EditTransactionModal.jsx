import { useState, useRef } from "react";
import { useAuth } from "../contexts/AuthContext";
import { format } from "date-fns";
import {
  X,
  ArrowUpRight,
  ArrowDownRight,
  RefreshCw,
  AlertCircle,
} from "lucide-react";
import { getEffectiveCategories } from "../firebase/firestoreService";
import CategoryField from "./CategoryField";

const EditTransactionModal = ({
  transaction,
  accounts,
  isOpen,
  onClose,
  onSave,
  onCategoriesSynced,
}) => {
  const { currencySymbol, userProfile } = useAuth();
  const touchStartY = useRef(null);

  const resolveInitialDate = (tx) => {
    if (!tx?.date) return new Date().toISOString().split("T")[0];
    try {
      const d =
        tx.date instanceof Date
          ? tx.date
          : tx.date?.toDate
          ? tx.date.toDate()
          : new Date(tx.date);
      return format(d, "yyyy-MM-dd");
    } catch {
      return new Date().toISOString().split("T")[0];
    }
  };

  const [type, setType] = useState(() => transaction?.type || "expense");
  const [amount, setAmount] = useState(() =>
    transaction?.amount !== undefined ? String(transaction.amount) : ""
  );
  const [category, setCategory] = useState(() => transaction?.category || "");
  const [fromAccountId, setFromAccountId] = useState(
    () => transaction?.fromAccountId || ""
  );
  const [toAccountId, setToAccountId] = useState(
    () => transaction?.toAccountId || ""
  );
  const [date, setDate] = useState(() => resolveInitialDate(transaction));
  const [description, setDescription] = useState(
    () => transaction?.description || ""
  );
  const [loading, setLoading] = useState(false);
  const [error, setError] = useState("");

  if (!isOpen || !transaction) return null;

  const handleSubmit = async (e) => {
    e.preventDefault();
    setError("");

    const parsedAmount = parseFloat(amount);
    if (isNaN(parsedAmount) || parsedAmount <= 0) {
      setError("Please enter a valid amount greater than 0");
      return;
    }

    if (!fromAccountId) {
      setError(
        type === "transfer"
          ? "Please select a source account"
          : "Please select an account"
      );
      return;
    }

    if (type === "transfer") {
      if (!toAccountId) {
        setError("Please select a destination account");
        return;
      }
      if (fromAccountId === toAccountId) {
        setError("Source and destination accounts must be different");
        return;
      }
    } else if (!category) {
      setError("Please select or enter a category");
      return;
    }

    setLoading(true);
    try {
      await onSave({
        type,
        amount: parsedAmount,
        category: type === "transfer" ? "Transfer" : category,
        fromAccountId,
        toAccountId: type === "transfer" ? toAccountId : null,
        date,
        description,
      });
      onClose();
    } catch (err) {
      setError(err.message || "Failed to update transaction");
    } finally {
      setLoading(false);
    }
  };

  return (
    <div
      className="fixed inset-0 bg-black/60 backdrop-blur-xs flex items-end sm:items-center justify-center z-50 p-0 sm:p-4"
      onClick={onClose}
    >
      <div
        className="bg-white dark:bg-[#161B22] rounded-t-3xl sm:rounded-2xl max-w-lg w-full p-6 shadow-2xl border border-slate-200 dark:border-[#272E3A] max-h-[92vh] overflow-y-auto"
        onClick={(e) => e.stopPropagation()}
        onTouchStart={(e) => {
          touchStartY.current = e.touches[0].clientY;
        }}
        onTouchEnd={(e) => {
          if (touchStartY.current === null) return;
          const deltaY = e.changedTouches[0].clientY - touchStartY.current;
          if (deltaY > 60) {
            onClose();
          }
          touchStartY.current = null;
        }}
      >
        <div className="w-full flex justify-center pb-2 cursor-grab">
          <div className="w-12 h-1.5 bg-slate-300 dark:bg-slate-600 rounded-full" />
        </div>

        <div className="flex justify-between items-center pb-4 mb-4 border-b border-slate-100 dark:border-[#272E3A]">
          <div className="flex items-center gap-2.5">
            <div
              className={`p-2 rounded-xl ${
                type === "income"
                  ? "bg-emerald-50 dark:bg-emerald-500/15 text-emerald-700 dark:text-emerald-400"
                  : type === "expense"
                  ? "bg-red-50 dark:bg-red-500/15 text-red-600 dark:text-red-400"
                  : "bg-teal-50 dark:bg-teal-500/15 text-teal-700 dark:text-teal-400"
              }`}
            >
              {type === "income" ? (
                <ArrowUpRight className="w-5 h-5" />
              ) : type === "expense" ? (
                <ArrowDownRight className="w-5 h-5" />
              ) : (
                <RefreshCw className="w-5 h-5" />
              )}
            </div>
            <div>
              <h2 className="text-xl font-bold text-slate-900 dark:text-slate-100">
                Edit Transaction
              </h2>
              <p className="text-xs text-slate-500 dark:text-slate-400">
                Update transaction details and balances
              </p>
            </div>
          </div>
          <button
            onClick={onClose}
            className="p-1.5 text-slate-400 hover:text-slate-600 dark:hover:text-slate-200 hover:bg-slate-100 dark:hover:bg-white/10 rounded-lg transition"
          >
            <X className="w-5 h-5" />
          </button>
        </div>

        {error && (
          <div className="mb-4 p-3 bg-red-50 dark:bg-red-500/10 border border-red-200 dark:border-red-500/30 rounded-xl flex items-center gap-2 text-sm text-red-700 dark:text-red-400">
            <AlertCircle className="w-4 h-4 shrink-0" />
            <span>{error}</span>
          </div>
        )}

        <form onSubmit={handleSubmit} className="space-y-4">
          <div>
            <label className="block text-xs font-semibold uppercase tracking-wider text-slate-500 dark:text-slate-400 mb-2">
              Transaction Type
            </label>
            <div className="grid grid-cols-3 gap-2 p-1 bg-slate-100 dark:bg-[#1E2530] rounded-xl border border-slate-200/70 dark:border-[#272E3A]">
              <button
                type="button"
                onClick={() => {
                  const cats = getEffectiveCategories("income", userProfile);
                  setType("income");
                  if (category === "Transfer" || !cats.includes(category)) {
                    setCategory(cats[0] || "Other");
                  }
                }}
                className={`flex items-center justify-center gap-1.5 py-2 px-2 rounded-lg text-xs font-semibold transition ${
                  type === "income"
                    ? "bg-white dark:bg-[#161B22] text-emerald-700 dark:text-emerald-400 shadow-xs"
                    : "text-slate-600 dark:text-slate-300"
                }`}
              >
                <ArrowUpRight className="w-3.5 h-3.5" />
                Income
              </button>
              <button
                type="button"
                onClick={() => {
                  const cats = getEffectiveCategories("expense", userProfile);
                  setType("expense");
                  if (category === "Transfer" || !cats.includes(category)) {
                    setCategory(cats[0] || "Other");
                  }
                }}
                className={`flex items-center justify-center gap-1.5 py-2 px-2 rounded-lg text-xs font-semibold transition ${
                  type === "expense"
                    ? "bg-white dark:bg-[#161B22] text-red-600 dark:text-red-400 shadow-xs"
                    : "text-slate-600 dark:text-slate-300"
                }`}
              >
                <ArrowDownRight className="w-3.5 h-3.5" />
                Expense
              </button>
              <button
                type="button"
                onClick={() => {
                  setType("transfer");
                  setCategory("Transfer");
                }}
                className={`flex items-center justify-center gap-1.5 py-2 px-2 rounded-lg text-xs font-semibold transition ${
                  type === "transfer"
                    ? "bg-white dark:bg-[#161B22] text-teal-700 dark:text-teal-400 shadow-xs"
                    : "text-slate-600 dark:text-slate-300"
                }`}
              >
                <RefreshCw className="w-3.5 h-3.5" />
                Transfer
              </button>
            </div>
          </div>

          <div>
            <label className="block text-xs font-semibold uppercase tracking-wider text-slate-500 dark:text-slate-400 mb-1.5">
              Amount ({currencySymbol})
            </label>
            <div className="relative">
              <span className="absolute left-3.5 top-1/2 -translate-y-1/2 text-slate-500 dark:text-slate-400 font-bold">
                {currencySymbol}
              </span>
              <input
                type="number"
                step="0.01"
                min="0.01"
                value={amount}
                onChange={(e) => setAmount(e.target.value)}
                placeholder="0.00"
                className="w-full pl-9 pr-4 py-2.5 bg-slate-50 dark:bg-[#1E2530] border border-slate-200 dark:border-[#333D4D] rounded-xl text-slate-900 dark:text-slate-100 font-bold focus:outline-none focus:ring-2 focus:ring-blue-500 text-base"
                required
              />
            </div>
          </div>

          {type === "transfer" ? (
            <div className="grid grid-cols-1 sm:grid-cols-2 gap-3">
              <div>
                <label className="block text-xs font-semibold uppercase tracking-wider text-slate-500 dark:text-slate-400 mb-1.5">
                  Transfer From
                </label>
                <select
                  value={fromAccountId}
                  onChange={(e) => setFromAccountId(e.target.value)}
                  className="w-full px-3 py-2.5 bg-slate-50 dark:bg-[#1E2530] border border-slate-200 dark:border-[#333D4D] rounded-xl text-sm text-slate-900 dark:text-slate-100 focus:outline-none focus:ring-2 focus:ring-blue-500"
                  required
                >
                  <option value="">Select source</option>
                  {accounts.map((acc) => (
                    <option key={acc.id} value={acc.id}>
                      {acc.name} ({currencySymbol}
                      {acc.balance?.toFixed(2)})
                    </option>
                  ))}
                </select>
              </div>

              <div>
                <label className="block text-xs font-semibold uppercase tracking-wider text-slate-500 dark:text-slate-400 mb-1.5">
                  Transfer To
                </label>
                <select
                  value={toAccountId}
                  onChange={(e) => setToAccountId(e.target.value)}
                  className="w-full px-3 py-2.5 bg-slate-50 dark:bg-[#1E2530] border border-slate-200 dark:border-[#333D4D] rounded-xl text-sm text-slate-900 dark:text-slate-100 focus:outline-none focus:ring-2 focus:ring-blue-500"
                  required
                >
                  <option value="">Select destination</option>
                  {accounts.map((acc) => (
                    <option
                      key={acc.id}
                      value={acc.id}
                      disabled={acc.id === fromAccountId}
                    >
                      {acc.name} ({currencySymbol}
                      {acc.balance?.toFixed(2)})
                    </option>
                  ))}
                </select>
              </div>
            </div>
          ) : (
            <div className="grid grid-cols-1 sm:grid-cols-2 gap-3">
              <div>
                <label className="block text-xs font-semibold uppercase tracking-wider text-slate-500 dark:text-slate-400 mb-1.5">
                  Category
                </label>
                <CategoryField
                  type={type}
                  value={category}
                  onChange={setCategory}
                  onCategoriesSynced={onCategoriesSynced}
                />
              </div>

              <div>
                <label className="block text-xs font-semibold uppercase tracking-wider text-slate-500 dark:text-slate-400 mb-1.5">
                  Account
                </label>
                <select
                  value={fromAccountId}
                  onChange={(e) => setFromAccountId(e.target.value)}
                  className="w-full px-3 py-2.5 bg-slate-50 dark:bg-[#1E2530] border border-slate-200 dark:border-[#333D4D] rounded-xl text-sm text-slate-900 dark:text-slate-100 focus:outline-none focus:ring-2 focus:ring-blue-500"
                  required
                >
                  <option value="">Select Account</option>
                  {accounts.map((acc) => (
                    <option key={acc.id} value={acc.id}>
                      {acc.name} ({currencySymbol}
                      {acc.balance?.toFixed(2)})
                    </option>
                  ))}
                </select>
              </div>
            </div>
          )}

          <div>
            <label className="block text-xs font-semibold uppercase tracking-wider text-slate-500 dark:text-slate-400 mb-1.5">
              Date
            </label>
            <input
              type="date"
              value={date}
              onChange={(e) => setDate(e.target.value)}
              className="w-full px-3.5 py-2.5 bg-slate-50 dark:bg-[#1E2530] border border-slate-200 dark:border-[#333D4D] rounded-xl text-sm text-slate-900 dark:text-slate-100 focus:outline-none focus:ring-2 focus:ring-blue-500"
              required
            />
          </div>

          <div>
            <label className="block text-xs font-semibold uppercase tracking-wider text-slate-500 dark:text-slate-400 mb-1.5">
              Description (Optional)
            </label>
            <input
              type="text"
              value={description}
              onChange={(e) => setDescription(e.target.value)}
              placeholder="e.g. Grocery shopping, Salary bonus..."
              className="w-full px-3.5 py-2.5 bg-slate-50 dark:bg-[#1E2530] border border-slate-200 dark:border-[#333D4D] rounded-xl text-sm text-slate-900 dark:text-slate-100 focus:outline-none focus:ring-2 focus:ring-blue-500"
            />
          </div>

          <div className="flex items-center gap-3 pt-3 border-t border-slate-100 dark:border-[#272E3A]">
            <button
              type="button"
              onClick={onClose}
              disabled={loading}
              className="flex-1 px-4 py-2.5 text-sm font-semibold text-slate-700 dark:text-slate-200 bg-slate-100 dark:bg-[#1E2530] hover:bg-slate-200 dark:hover:bg-[#272E3A] rounded-xl transition"
            >
              Cancel
            </button>
            <button
              type="submit"
              disabled={loading}
              className="flex-1 px-4 py-2.5 text-sm font-semibold text-white bg-blue-600 hover:bg-blue-700 rounded-xl transition shadow-md shadow-blue-600/20 disabled:opacity-50 flex items-center justify-center gap-2"
            >
              {loading ? (
                <>
                  <RefreshCw className="w-4 h-4 animate-spin" />
                  Saving...
                </>
              ) : (
                "Save Changes"
              )}
            </button>
          </div>
        </form>
      </div>
    </div>
  );
};

export default EditTransactionModal;
