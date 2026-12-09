import { useState, useRef } from "react";
import { useAuth } from "../contexts/AuthContext";
import { createSplitTransfer } from "../firebase/firestoreService";
import toast from "react-hot-toast";
import { Plus, Trash2, X } from "lucide-react";

const TransferModal = ({ accounts, onClose, onSave, onCompleted }) => {
  const { currentUser, currencySymbol } = useAuth();
  const [toAccountId, setToAccountId] = useState("");
  const [description, setDescription] = useState("");
  const [date, setDate] = useState(new Date().toISOString().split("T")[0]);
  const [loading, setLoading] = useState(false);
  const [splits, setSplits] = useState([{ fromAccountId: "", amount: "" }]);
  const [isSplitMode, setIsSplitMode] = useState(false);

  const [singleFromAccountId, setSingleFromAccountId] = useState("");
  const [singleAmount, setSingleAmount] = useState("");

  const totalSplitAmount = splits.reduce(
    (sum, s) => sum + (parseFloat(s.amount) || 0),
    0
  );

  const addSplit = () => {
    setSplits([...splits, { fromAccountId: "", amount: "" }]);
  };

  const removeSplit = (index) => {
    setSplits(splits.filter((_, i) => i !== index));
  };

  const updateSplit = (index, field, value) => {
    setSplits(
      splits.map((s, i) => (i === index ? { ...s, [field]: value } : s))
    );
  };

  const getAccountBalance = (accountId) => {
    const acc = accounts.find((a) => a.id === accountId);
    return acc ? acc.balance || 0 : 0;
  };

  const getAccountName = (accountId) => {
    const acc = accounts.find((a) => a.id === accountId);
    return acc ? acc.name : "";
  };

  const handleSubmit = async (e) => {
    e.preventDefault();
    setLoading(true);

    try {
      if (isSplitMode) {
        if (splits.some((s) => !s.fromAccountId || !s.amount)) {
          toast.error("Please fill in all split entries.");
          setLoading(false);
          return;
        }
        if (splits.some((s) => s.fromAccountId === toAccountId)) {
          toast.error("Source account cannot be the same as destination.");
          setLoading(false);
          return;
        }
        const demanded = {};
        for (const s of splits) {
          const amt = parseFloat(s.amount);
          if (!amt || amt <= 0) {
            toast.error("Split amounts must be greater than 0.");
            setLoading(false);
            return;
          }
          demanded[s.fromAccountId] = (demanded[s.fromAccountId] || 0) + amt;
        }
        for (const [accId, totalNeeded] of Object.entries(demanded)) {
          const bal = getAccountBalance(accId);
          if (bal < totalNeeded) {
            toast.error(
              `Insufficient balance in "${getAccountName(accId)}"! Has ${currencySymbol}${bal.toFixed(2)} but needs ${currencySymbol}${totalNeeded.toFixed(2)}.`
            );
            setLoading(false);
            return;
          }
        }
        await createSplitTransfer(currentUser.uid, {
          splits,
          toAccountId,
          date,
          description,
        });
        toast.success("Split transfer completed!");
        onCompleted?.();
        onClose();
      } else {
        const amount = parseFloat(singleAmount);
        if (!singleFromAccountId || !amount || amount <= 0) {
          toast.error("Please fill in all fields.");
          setLoading(false);
          return;
        }
        if (singleFromAccountId === toAccountId) {
          toast.error("Source and destination accounts must be different.");
          setLoading(false);
          return;
        }
        const bal = getAccountBalance(singleFromAccountId);
        if (bal < amount) {
          toast.error(
            `Insufficient balance! "${getAccountName(singleFromAccountId)}" has ${currencySymbol}${bal.toFixed(2)} but you tried to transfer ${currencySymbol}${amount.toFixed(2)}.`
          );
          setLoading(false);
          return;
        }
        await onSave({
          type: "transfer",
          amount,
          fromAccountId: singleFromAccountId,
          toAccountId,
          date,
          description,
          category: "Transfer",
        });
        onClose();
      }
    } catch (err) {
      toast.error(err.message || "Transfer failed");
    } finally {
      setLoading(false);
    }
  };

  const touchStartY = useRef(null);

  const handleTouchStart = (e) => {
    touchStartY.current = e.targetTouches[0].clientY;
  };

  const handleTouchEnd = (e) => {
    if (touchStartY.current === null) return;
    const deltaY = e.changedTouches[0].clientY - touchStartY.current;
    if (deltaY > 60) {
      onClose();
    }
    touchStartY.current = null;
  };

  return (
    <div
      className="fixed inset-0 bg-black/60 backdrop-blur-xs flex items-end sm:items-center justify-center z-50 p-0 sm:p-4 overflow-y-auto"
      onClick={onClose}
    >
      <div
        className="bg-white dark:bg-[#161B22] rounded-t-3xl sm:rounded-2xl max-w-lg w-full max-h-[92vh] overflow-y-auto p-5 sm:p-6 shadow-2xl border border-slate-200 dark:border-[#272E3A]"
        onClick={(e) => e.stopPropagation()}
        onTouchStart={handleTouchStart}
        onTouchEnd={handleTouchEnd}
      >
        <div className="w-full flex justify-center pb-2 cursor-grab active:cursor-grabbing">
          <div className="w-12 h-1.5 bg-slate-300 dark:bg-slate-600 rounded-full" />
        </div>

        <div className="flex justify-between items-start mb-2">
          <div>
            <h2 className="text-xl sm:text-2xl font-bold text-slate-900 dark:text-slate-100 mb-1">
              Transfer Funds
            </h2>
            <p className="text-xs text-slate-500 dark:text-slate-400">
              Move money from one or multiple accounts to a destination account.
            </p>
          </div>
          <button
            onClick={onClose}
            className="p-1.5 text-slate-400 hover:text-slate-600 dark:hover:text-slate-200 hover:bg-slate-100 dark:hover:bg-white/10 rounded-lg transition shrink-0"
            title="Close"
          >
            <X className="w-5 h-5" />
          </button>
        </div>

        {/* Mode toggle (Ocean Teal matching Mobile Transfer color) */}
        <div className="flex gap-2 my-4 p-1 bg-slate-100 dark:bg-[#1E2530] rounded-xl border border-slate-200/70 dark:border-[#272E3A]">
          <button
            type="button"
            onClick={() => setIsSplitMode(false)}
            className={`flex-1 py-2 rounded-lg text-xs sm:text-sm font-semibold transition ${
              !isSplitMode
                ? "bg-teal-700 text-white shadow-xs"
                : "text-slate-600 dark:text-slate-300 hover:text-slate-900 dark:hover:text-white"
            }`}
          >
            Single Account
          </button>
          <button
            type="button"
            onClick={() => setIsSplitMode(true)}
            className={`flex-1 py-2 rounded-lg text-xs sm:text-sm font-semibold transition ${
              isSplitMode
                ? "bg-teal-700 text-white shadow-xs"
                : "text-slate-600 dark:text-slate-300 hover:text-slate-900 dark:hover:text-white"
            }`}
          >
            Split (Multiple)
          </button>
        </div>

        <form onSubmit={handleSubmit} className="space-y-4">
          <div>
            <label className="block text-xs font-semibold uppercase tracking-wider text-slate-500 dark:text-slate-400 mb-1.5">
              To Account (Destination)
            </label>
            <select
              value={toAccountId}
              onChange={(e) => setToAccountId(e.target.value)}
              className="w-full px-3.5 py-2.5 bg-slate-50 dark:bg-[#1E2530] border border-slate-200 dark:border-[#333D4D] rounded-xl text-sm text-slate-900 dark:text-slate-100 focus:outline-none focus:ring-2 focus:ring-teal-600"
              required
            >
              <option value="">Select destination account</option>
              {accounts.map((acc) => (
                <option key={acc.id} value={acc.id}>
                  {acc.name} ({currencySymbol}
                  {acc.balance?.toFixed(2)})
                </option>
              ))}
            </select>
          </div>

          {!isSplitMode ? (
            <>
              <div>
                <label className="block text-xs font-semibold uppercase tracking-wider text-slate-500 dark:text-slate-400 mb-1.5">
                  From Account (Source)
                </label>
                <select
                  value={singleFromAccountId}
                  onChange={(e) => setSingleFromAccountId(e.target.value)}
                  className="w-full px-3.5 py-2.5 bg-slate-50 dark:bg-[#1E2530] border border-slate-200 dark:border-[#333D4D] rounded-xl text-sm text-slate-900 dark:text-slate-100 focus:outline-none focus:ring-2 focus:ring-teal-600"
                  required
                >
                  <option value="">Select source account</option>
                  {accounts
                    .filter((a) => a.id !== toAccountId)
                    .map((acc) => (
                      <option key={acc.id} value={acc.id}>
                        {acc.name} ({currencySymbol}
                        {acc.balance?.toFixed(2)})
                      </option>
                    ))}
                </select>
                {singleFromAccountId &&
                  singleAmount &&
                  (() => {
                    const bal = getAccountBalance(singleFromAccountId);
                    if (bal < parseFloat(singleAmount || 0)) {
                      return (
                        <p className="mt-1 text-xs text-red-600 dark:text-red-400 font-medium">
                          Insufficient balance ({currencySymbol}
                          {bal.toFixed(2)} available)
                        </p>
                      );
                    }
                    return null;
                  })()}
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
                    value={singleAmount}
                    onChange={(e) => setSingleAmount(e.target.value)}
                    placeholder="0.00"
                    className="w-full pl-9 pr-3 py-2.5 bg-slate-50 dark:bg-[#1E2530] border border-slate-200 dark:border-[#333D4D] rounded-xl text-base font-bold text-slate-900 dark:text-slate-100 focus:outline-none focus:ring-2 focus:ring-teal-600"
                    required
                  />
                </div>
              </div>
            </>
          ) : (
            <div>
              <label className="block text-xs font-semibold uppercase tracking-wider text-slate-500 dark:text-slate-400 mb-2">
                From Accounts (Sources)
              </label>
              <div className="space-y-2.5">
                {splits.map((split, index) => (
                  <div
                    key={index}
                    className="flex flex-col sm:flex-row gap-2 items-stretch sm:items-start p-3 bg-slate-50 dark:bg-[#1E2530] rounded-xl border border-slate-200/70 dark:border-[#272E3A]"
                  >
                    <div className="flex-1 min-w-0">
                      <select
                        value={split.fromAccountId}
                        onChange={(e) =>
                          updateSplit(index, "fromAccountId", e.target.value)
                        }
                        className="w-full px-2.5 py-2 bg-white dark:bg-[#161B22] border border-slate-200 dark:border-[#333D4D] rounded-lg text-sm text-slate-900 dark:text-slate-100 focus:outline-none focus:ring-2 focus:ring-teal-600"
                        required
                      >
                        <option value="">Select source account</option>
                        {accounts
                          .filter((a) => a.id !== toAccountId)
                          .map((acc) => (
                            <option key={acc.id} value={acc.id}>
                              {acc.name} ({currencySymbol}
                              {acc.balance?.toFixed(2)})
                            </option>
                          ))}
                      </select>
                      {split.fromAccountId &&
                        split.amount &&
                        (() => {
                          const bal = getAccountBalance(split.fromAccountId);
                          if (bal < parseFloat(split.amount || 0)) {
                            return (
                              <p className="mt-1 text-xs text-red-600 dark:text-red-400">
                                Insufficient ({currencySymbol}
                                {bal.toFixed(2)} available)
                              </p>
                            );
                          }
                          return null;
                        })()}
                    </div>
                    <div className="flex items-center gap-2">
                      <div className="relative flex-1 sm:w-32">
                        <span className="absolute left-2.5 top-1/2 -translate-y-1/2 text-slate-500 text-sm">
                          {currencySymbol}
                        </span>
                        <input
                          type="number"
                          step="0.01"
                          min="0.01"
                          placeholder="Amount"
                          value={split.amount}
                          onChange={(e) =>
                            updateSplit(index, "amount", e.target.value)
                          }
                          className="w-full pl-6 pr-2 py-2 bg-white dark:bg-[#161B22] border border-slate-200 dark:border-[#333D4D] rounded-lg text-sm font-semibold text-slate-900 dark:text-slate-100 focus:outline-none focus:ring-2 focus:ring-teal-600"
                          required
                        />
                      </div>
                      {splits.length > 1 && (
                        <button
                          type="button"
                          onClick={() => removeSplit(index)}
                          className="p-2 text-red-500 dark:text-red-400 hover:bg-red-50 dark:hover:bg-red-500/10 rounded-lg transition shrink-0"
                        >
                          <Trash2 className="w-4 h-4" />
                        </button>
                      )}
                    </div>
                  </div>
                ))}
              </div>
              <button
                type="button"
                onClick={addSplit}
                className="mt-2.5 flex items-center gap-1.5 text-teal-700 dark:text-teal-400 text-sm font-semibold hover:opacity-80"
              >
                <Plus className="w-4 h-4" />
                Add another account
              </button>
              {totalSplitAmount > 0 && (
                <div className="mt-3 p-3 bg-teal-50 dark:bg-teal-500/15 border border-teal-200 dark:border-teal-500/30 rounded-xl flex justify-between items-center">
                  <span className="text-xs font-semibold text-teal-800 dark:text-teal-300">
                    Total Split Transfer
                  </span>
                  <span className="text-sm font-bold font-display tabular-nums text-teal-800 dark:text-teal-300">
                    {currencySymbol}
                    {totalSplitAmount.toFixed(2)}
                  </span>
                </div>
              )}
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
              className="w-full px-3.5 py-2.5 bg-slate-50 dark:bg-[#1E2530] border border-slate-200 dark:border-[#333D4D] rounded-xl text-sm text-slate-900 dark:text-slate-100 focus:outline-none focus:ring-2 focus:ring-teal-600"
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
              className="w-full px-3.5 py-2.5 bg-slate-50 dark:bg-[#1E2530] border border-slate-200 dark:border-[#333D4D] rounded-xl text-sm text-slate-900 dark:text-slate-100 focus:outline-none focus:ring-2 focus:ring-teal-600"
              placeholder="e.g. Monthly savings transfer"
            />
          </div>

          <div className="flex gap-3 pt-2 border-t border-slate-100 dark:border-[#272E3A]">
            <button
              type="button"
              onClick={onClose}
              className="flex-1 bg-slate-100 dark:bg-[#1E2530] text-slate-700 dark:text-slate-200 py-2.5 rounded-xl text-sm font-semibold hover:bg-slate-200 dark:hover:bg-[#272E3A] transition"
            >
              Cancel
            </button>
            <button
              type="submit"
              disabled={loading}
              className="flex-1 bg-teal-700 hover:bg-teal-800 text-white py-2.5 rounded-xl text-sm font-semibold disabled:opacity-50 transition shadow-sm"
            >
              {loading
                ? "Processing..."
                : isSplitMode
                ? "Execute Split Transfer"
                : "Execute Transfer"}
            </button>
          </div>
        </form>
      </div>
    </div>
  );
};

export default TransferModal;
