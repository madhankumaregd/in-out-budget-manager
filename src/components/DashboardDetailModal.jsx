import { useState, useRef } from "react";
import { motion, AnimatePresence } from "framer-motion";
import { format } from "date-fns";
import { isInitialBalanceTx, isTransactionInMonth } from "../utils/budgetHelpers";
import {
  X,
  TrendingUp,
  TrendingDown,
  Wallet,
  ArrowRight,
  ChevronLeft,
  ChevronRight,
  Building,
  CreditCard,
  ArrowUpRight,
  ArrowDownRight,
  ArrowLeftRight,
} from "lucide-react";
import { useAuth } from "../contexts/AuthContext";

const TxRow = ({ t, getAccountName, currencySymbol }) => {
  const isIncome = t.type === "income";
  const isExpense = t.type === "expense";

  const TypeIcon = isIncome
    ? ArrowUpRight
    : isExpense
    ? ArrowDownRight
    : ArrowLeftRight;

  const colorClass = isIncome
    ? "text-emerald-700 dark:text-emerald-400"
    : isExpense
    ? "text-red-600 dark:text-red-400"
    : "text-teal-700 dark:text-teal-400";

  const bgClass = isIncome
    ? "bg-emerald-50 dark:bg-emerald-500/15"
    : isExpense
    ? "bg-red-50 dark:bg-red-500/15"
    : "bg-teal-50 dark:bg-teal-500/15";

  return (
    <motion.div
      initial={{ opacity: 0, y: 8 }}
      animate={{ opacity: 1, y: 0 }}
      className="flex items-center justify-between p-4 bg-white dark:bg-[#161B22] rounded-xl shadow-xs border border-slate-200/80 dark:border-[#272E3A] hover:shadow-md transition-shadow"
    >
      <div className="flex items-center gap-3 min-w-0">
        <div
          className={`w-9 h-9 rounded-full ${bgClass} flex items-center justify-center shrink-0`}
        >
          <TypeIcon className={`w-4 h-4 ${colorClass}`} />
        </div>
        <div className="min-w-0">
          <p className="text-sm font-semibold text-slate-900 dark:text-slate-100 truncate">
            {t.description || t.category || "—"}
          </p>
          <p className="text-xs text-slate-400 mt-0.5 truncate">
            {t.category && t.description ? `${t.category} · ` : ""}
            {getAccountName(t.fromAccountId)}
            {t.toAccountId ? ` -> ${getAccountName(t.toAccountId)}` : ""}
          </p>
        </div>
      </div>
      <div className="text-right shrink-0 ml-4">
        <p className={`text-sm font-bold font-display tabular-nums ${colorClass}`}>
          {isIncome ? "+" : isExpense ? "−" : ""}
          {currencySymbol}
          {t.amount.toLocaleString("en-IN", { minimumFractionDigits: 2 })}
        </p>
        <p className="text-xs text-slate-400 mt-0.5">
          {t.date ? format(new Date(t.date), "MMM dd, yyyy") : "—"}
          {t.createdAt?.toDate
            ? ` · ${format(t.createdAt.toDate(), "hh:mm a")}`
            : ""}
        </p>
      </div>
    </motion.div>
  );
};

const AccountTypeIcon = ({ type }) => {
  if (type === "bank")
    return <Building className="w-6 h-6 text-blue-600 dark:text-blue-400" />;
  if (type === "credit_card")
    return <CreditCard className="w-6 h-6 text-blue-600 dark:text-blue-400" />;
  return <Wallet className="w-6 h-6 text-blue-600 dark:text-blue-400" />;
};

const AccountCard = ({ account, onClick }) => {
  const { currencySymbol } = useAuth();

  return (
    <motion.button
      whileHover={{ scale: 1.01, y: -1 }}
      whileTap={{ scale: 0.99 }}
      onClick={() => onClick(account)}
      className="w-full text-left p-4 sm:p-5 bg-white dark:bg-[#161B22] rounded-2xl shadow-xs border border-slate-200/80 dark:border-[#272E3A] hover:shadow-md transition-all flex items-center justify-between group"
    >
      <div className="flex items-center gap-3.5 min-w-0">
        <div className="w-11 h-11 bg-blue-50 dark:bg-blue-500/15 rounded-xl flex items-center justify-center shrink-0">
          <AccountTypeIcon type={account.type} />
        </div>
        <div className="min-w-0">
          <p className="font-bold text-slate-900 dark:text-slate-100 truncate">
            {account.name}
          </p>
          <p className="text-xs sm:text-sm text-slate-500 dark:text-slate-400 capitalize mt-0.5">
            {account.type.replace("_", " ")}
          </p>
        </div>
      </div>
      <div className="flex items-center gap-3 shrink-0">
        <p className="text-lg sm:text-xl font-bold font-display tabular-nums text-blue-600 dark:text-blue-400">
          {currencySymbol}
          {account.balance?.toLocaleString("en-IN")}
        </p>
        <ArrowRight className="w-4 h-4 text-slate-400 group-hover:text-blue-600 dark:group-hover:text-blue-400 transition-colors" />
      </div>
    </motion.button>
  );
};

const DashboardDetailModal = ({
  isOpen,
  onClose,
  mode,
  transactions,
  accounts,
  initialMonth = null,
}) => {
  const { currencySymbol } = useAuth();
  const touchStartY = useRef(null);
  const touchStartX = useRef(null);
  const now = new Date();
  const seedDate = initialMonth || now;
  const seedKey = `${isOpen}-${mode}-${seedDate.getFullYear()}-${seedDate.getMonth()}`;

  const [selectedAccount, setSelectedAccount] = useState(null);
  const [lastSeedKey, setLastSeedKey] = useState(seedKey);
  const [selectedMonth, setSelectedMonth] = useState(
    () => new Date(seedDate.getFullYear(), seedDate.getMonth(), 1)
  );

  if (seedKey !== lastSeedKey) {
    setLastSeedKey(seedKey);
    if (isOpen) {
      setSelectedMonth(new Date(seedDate.getFullYear(), seedDate.getMonth(), 1));
    }
  }

  const getAccountName = (accountId) => {
    const acc = accounts.find((a) => a.id === accountId);
    return acc ? acc.name : "N/A";
  };

  const isCurrentMonth =
    selectedMonth.getFullYear() === now.getFullYear() &&
    selectedMonth.getMonth() === now.getMonth();
  const selectedMonthLabel = format(selectedMonth, "MMMM yyyy");

  const goToPrevMonth = () =>
    setSelectedMonth((prev) => new Date(prev.getFullYear(), prev.getMonth() - 1, 1));
  const goToNextMonth = () =>
    setSelectedMonth((prev) => new Date(prev.getFullYear(), prev.getMonth() + 1, 1));
  const goToCurrentMonth = () =>
    setSelectedMonth(new Date(now.getFullYear(), now.getMonth(), 1));

  const filteredTx =
    mode === "accounts"
      ? selectedAccount
        ? transactions.filter(
            (t) =>
              t.fromAccountId === selectedAccount.id ||
              t.toAccountId === selectedAccount.id
          )
        : []
      : transactions.filter((t) => {
          if (!isTransactionInMonth(t, selectedMonth)) return false;
          if (mode === "income") {
            return t.type === "income" && !isInitialBalanceTx(t);
          }
          return t.type === mode;
        });

  const totalAmount = filteredTx.reduce((sum, t) => sum + (t.amount || 0), 0);

  const config = {
    income: {
      title: "Income History",
      subtitle: `${selectedMonthLabel} · ${filteredTx.length} income transactions`,
      gradient: "from-emerald-700 to-emerald-600 dark:from-emerald-900 dark:to-emerald-800",
      icon: TrendingUp,
      label: `Total Income (${format(selectedMonth, "MMM yyyy")})`,
    },
    expense: {
      title: "Expense History",
      subtitle: `${selectedMonthLabel} · ${filteredTx.length} expense transactions`,
      gradient: "from-red-700 to-red-600 dark:from-red-900 dark:to-red-800",
      icon: TrendingDown,
      label: `Total Spent (${format(selectedMonth, "MMM yyyy")})`,
    },
    accounts: {
      title: selectedAccount ? selectedAccount.name : "All Accounts",
      subtitle: selectedAccount
        ? `${filteredTx.length} transactions`
        : `${accounts.length} accounts`,
      gradient: "from-[#1D4ED8] to-[#2563EB] dark:from-[#172554] dark:to-[#1E3A8A]",
      icon: Wallet,
      label: selectedAccount ? "Account Balance" : "Total Balance",
    },
  };

  const cfg = config[mode] || config.income;
  const HeaderIcon = cfg.icon;

  const handleClose = () => {
    setSelectedAccount(null);
    onClose();
  };

  return (
    <AnimatePresence>
      {isOpen && (
        <>
          <motion.div
            key="bd"
            initial={{ opacity: 0 }}
            animate={{ opacity: 1 }}
            exit={{ opacity: 0 }}
            onClick={handleClose}
            className="fixed inset-0 z-40 bg-black/50 backdrop-blur-sm"
          />

          <motion.div
            key="panel"
            initial={{ opacity: 0, y: "100%" }}
            animate={{ opacity: 1, y: 0 }}
            exit={{ opacity: 0, y: "100%" }}
            transition={{ type: "spring", stiffness: 280, damping: 32 }}
            onTouchStart={(e) => {
              touchStartY.current = e.touches[0].clientY;
              touchStartX.current = e.touches[0].clientX;
            }}
            onTouchEnd={(e) => {
              if (touchStartY.current !== null && touchStartX.current !== null) {
                const deltaY = e.changedTouches[0].clientY - touchStartY.current;
                const deltaX = e.changedTouches[0].clientX - touchStartX.current;
                if (
                  mode !== "accounts" &&
                  Math.abs(deltaX) > 55 &&
                  Math.abs(deltaX) > Math.abs(deltaY) * 1.2
                ) {
                  if (deltaX > 0) goToPrevMonth();
                  else goToNextMonth();
                } else if (deltaY > 60 && Math.abs(deltaY) > Math.abs(deltaX)) {
                  handleClose();
                }
              }
              touchStartY.current = null;
              touchStartX.current = null;
            }}
            className="fixed inset-x-0 bottom-0 top-14 sm:top-16 z-50 flex flex-col bg-[#F6F7F9] dark:bg-[#0D1117] rounded-t-3xl overflow-hidden shadow-2xl"
          >
            <div className={`bg-gradient-to-r ${cfg.gradient} px-5 sm:px-6 pt-3 pb-7 text-white shrink-0`}>
              <div className="w-full flex justify-center pb-3 cursor-grab">
                <div className="w-12 h-1.5 bg-white/40 hover:bg-white/60 rounded-full transition" />
              </div>

              <div className="flex items-center justify-between mb-4">
                <div className="flex items-center gap-3">
                  {selectedAccount && mode === "accounts" ? (
                    <button
                      onClick={() => setSelectedAccount(null)}
                      className="w-9 h-9 rounded-full bg-white/20 flex items-center justify-center hover:bg-white/30 transition"
                    >
                      <ChevronLeft className="w-5 h-5" />
                    </button>
                  ) : (
                    <div className="w-9 h-9 rounded-full bg-white/20 flex items-center justify-center">
                      <HeaderIcon className="w-5 h-5" />
                    </div>
                  )}
                  <div>
                    <h2 className="text-xl font-bold">{cfg.title}</h2>
                    <p className="text-xs sm:text-sm opacity-85">{cfg.subtitle}</p>
                  </div>
                </div>
                <button
                  onClick={handleClose}
                  className="w-9 h-9 rounded-full bg-white/20 flex items-center justify-center hover:bg-white/30 transition"
                >
                  <X className="w-5 h-5" />
                </button>
              </div>

              {mode !== "accounts" && (
                <div className="flex items-center justify-between bg-white/15 rounded-xl px-3 py-2 mb-3">
                  <button
                    onClick={goToPrevMonth}
                    className="p-1.5 rounded-lg hover:bg-white/20 transition"
                    title="Previous Month"
                  >
                    <ChevronLeft className="w-5 h-5" />
                  </button>
                  <button
                    onClick={goToCurrentMonth}
                    className="flex flex-col items-center px-3 py-0.5 rounded-lg hover:bg-white/10 transition"
                  >
                    <span className="text-sm font-bold">{selectedMonthLabel}</span>
                    {!isCurrentMonth && (
                      <span className="text-[11px] opacity-90 underline">
                        Jump to Current Month
                      </span>
                    )}
                  </button>
                  <button
                    onClick={goToNextMonth}
                    className="p-1.5 rounded-lg hover:bg-white/20 transition"
                    title="Next Month"
                  >
                    <ChevronRight className="w-5 h-5" />
                  </button>
                </div>
              )}

              <div className="bg-white/15 rounded-2xl px-5 py-4">
                <p className="text-xs sm:text-sm opacity-85">{cfg.label}</p>
                {mode === "accounts" && !selectedAccount ? (
                  <p className="text-3xl font-bold font-display tabular-nums mt-1">
                    {currencySymbol}
                    {accounts
                      .reduce((s, a) => s + (a.balance || 0), 0)
                      .toLocaleString("en-IN")}
                  </p>
                ) : mode === "accounts" && selectedAccount ? (
                  <p className="text-3xl font-bold font-display tabular-nums mt-1">
                    {currencySymbol}
                    {selectedAccount.balance?.toLocaleString("en-IN")}
                  </p>
                ) : (
                  <p className="text-3xl font-bold font-display tabular-nums mt-1">
                    {currencySymbol}
                    {totalAmount.toLocaleString("en-IN", {
                      minimumFractionDigits: 2,
                    })}
                  </p>
                )}
              </div>
            </div>

            <div className="flex-1 overflow-y-auto px-4 sm:px-6 py-5">
              {mode === "accounts" && !selectedAccount && (
                <div className="space-y-3">
                  <p className="text-xs font-semibold text-slate-400 uppercase tracking-wider mb-3">
                    Tap an account to see its transaction history
                  </p>
                  {accounts.map((acc) => (
                    <AccountCard
                      key={acc.id}
                      account={acc}
                      onClick={setSelectedAccount}
                    />
                  ))}
                  {accounts.length === 0 && (
                    <div className="text-center py-16 text-slate-400">
                      <Wallet className="w-10 h-10 mx-auto mb-3 opacity-50" />
                      <p>No accounts yet</p>
                    </div>
                  )}
                </div>
              )}

              {(mode !== "accounts" || selectedAccount) && (
                <div className="space-y-3">
                  {filteredTx.length === 0 && (
                    <div className="text-center py-20 text-slate-400">
                      <TrendingUp className="w-10 h-10 mx-auto mb-3 opacity-40" />
                      <p className="font-medium">No transactions found</p>
                    </div>
                  )}
                  {filteredTx.map((t) => (
                    <TxRow
                      key={t.id}
                      t={t}
                      getAccountName={getAccountName}
                      currencySymbol={currencySymbol}
                    />
                  ))}
                </div>
              )}
            </div>
          </motion.div>
        </>
      )}
    </AnimatePresence>
  );
};

export default DashboardDetailModal;
