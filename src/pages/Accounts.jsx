import { useState, useEffect, useCallback, lazy, Suspense } from "react";
import { useAuth } from "../contexts/AuthContext";
import { useTheme } from "../contexts/ThemeContext";
import {
  THEME_OPTIONS,
  TEXT_SCALE_OPTIONS,
} from "../utils/themeConstants";
import { useNavigate } from "react-router-dom";
import {
  getUserAccounts,
  createAccount,
  updateAccount,
  deleteAccount,
  getUserTransactions,
  getUserProfile,
  updateUserProfile,
} from "../firebase/firestoreService";
import { evaluateAndSyncNotifications } from "../firebase/notificationService";
import { motion, AnimatePresence } from "framer-motion";
import {
  User,
  Mail,
  Edit2,
  X,
  Wallet,
  CreditCard,
  Building,
  Phone,
  LogOut,
  ChevronRight,
  TrendingUp,
  Trash2,
  Plus,
  Sun,
  Moon,
  Monitor,
  Palette,
} from "lucide-react";
import toast from "react-hot-toast";
import ConfirmModal from "../components/ConfirmModal";

const AccountDetailModal = lazy(() => import("../components/AccountDetailModal"));
const EditProfileModal = lazy(() => import("../components/EditProfileModal"));
const AddAccountModal = lazy(() => import("../components/AddAccountModal"));

const Accounts = () => {
  const { currentUser, userProfile, setUserProfile, currencySymbol, logout } =
    useAuth();
  const { themeMode, textScale, setThemeMode, setTextScale } = useTheme();
  const navigate = useNavigate();

  const [accounts, setAccounts] = useState([]);
  const [transactions, setTransactions] = useState([]);
  const [loading, setLoading] = useState(true);
  const [editingAccount, setEditingAccount] = useState(null);
  const [selectedDetailAccount, setSelectedDetailAccount] = useState(null);
  const [showEditProfileModal, setShowEditProfileModal] = useState(false);
  const [showAddAccountModal, setShowAddAccountModal] = useState(false);
  const [confirmState, setConfirmState] = useState(null);

  const fetchData = useCallback(async () => {
    if (!currentUser) return;
    try {
      const [accountsData, transactionsData, profileData] = await Promise.all([
        getUserAccounts(currentUser.uid),
        getUserTransactions(currentUser.uid),
        getUserProfile(currentUser.uid),
      ]);
      setAccounts(accountsData);
      setTransactions(transactionsData);
      evaluateAndSyncNotifications(
        currentUser.uid,
        accountsData || [],
        transactionsData || [],
        currencySymbol
      );
      if (profileData) {
        setUserProfile(profileData);
      }
    } catch (err) {
      console.error("Error loading data:", err);
      toast.error("Failed to load data");
    } finally {
      setLoading(false);
    }
  }, [currentUser, currencySymbol, setUserProfile]);

  useEffect(() => {
    const init = async () => {
      await fetchData();
    };
    init();
  }, [fetchData]);

  const handleAddAccount = async (accountData) => {
    try {
      await createAccount(currentUser.uid, accountData);
      await fetchData();
      toast.success("Account created successfully!");
    } catch (err) {
      console.error("Error creating account:", err);
      toast.error(err.message || "Failed to create account");
      throw err;
    }
  };

  const handleUpdateAccount = async (accountId, updates) => {
    try {
      await updateAccount(currentUser.uid, accountId, updates);
      await fetchData();
      setEditingAccount(null);
      toast.success("Account updated successfully!");
    } catch (err) {
      console.error("Error updating account:", err);
      toast.error("Failed to update account");
    }
  };

  const requestDeleteAccount = (accountId) => {
    const account = accounts.find((a) => a.id === accountId);
    if (!account) return;
    if (account.balance !== 0) {
      toast.error(
        `Cannot delete "${account.name}". Account has a balance of ${currencySymbol}${account.balance.toFixed(2)}. Transfer or adjust funds to 0 first.`
      );
      return;
    }

    setConfirmState({
      title: "Delete Account?",
      message: `Are you sure you want to delete "${account.name}"? This will move the account to Trash.`,
      confirmLabel: "Delete",
      tone: "danger",
      onConfirm: async () => {
        try {
          await deleteAccount(currentUser.uid, accountId);
          await fetchData();
          toast.success("Account deleted");
          if (selectedDetailAccount?.id === accountId) {
            setSelectedDetailAccount(null);
          }
        } catch (err) {
          console.error("Error deleting account:", err);
          toast.error(err.message || "Failed to delete account");
        }
      },
    });
  };

  const handleUpdateProfile = async (updatedProfile) => {
    try {
      const currencyMap = { INR: "₹", USD: "$", EUR: "€", GBP: "£" };
      const payload = {
        ...updatedProfile,
        ...(updatedProfile.currency
          ? { currencySymbol: currencyMap[updatedProfile.currency] || "₹" }
          : {}),
      };
      await updateUserProfile(currentUser.uid, payload);
      setUserProfile((prev) => ({ ...(prev || {}), ...payload }));
      toast.success("Profile updated successfully!");
    } catch (err) {
      console.error("Error updating profile:", err);
      toast.error(err.message || "Failed to update profile");
      throw err;
    }
  };

  const getAccountIcon = (type) => {
    switch (type) {
      case "bank":
        return Building;
      case "credit_card":
        return CreditCard;
      default:
        return Wallet;
    }
  };

  const getThemeIcon = (id) => {
    if (id === "light") return Sun;
    if (id === "dark") return Moon;
    return Monitor;
  };

  if (loading) {
    return (
      <div className="flex items-center justify-center min-h-[70vh]">
        <div className="animate-spin rounded-full h-10 w-10 border-b-2 border-blue-600 dark:border-blue-400" />
      </div>
    );
  }

  const currentEditingAccountObj = accounts.find((a) => a.id === editingAccount);

  return (
    <div className="min-h-screen bg-[#F6F7F9] dark:bg-[#0D1117] py-5 sm:py-8 pb-24 md:pb-8 transition-colors">
      <div className="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8 space-y-6">
        {/* Profile Settings Section */}
        <motion.div
          initial={{ opacity: 0, y: -12 }}
          animate={{ opacity: 1, y: 0 }}
          className="bg-white dark:bg-[#161B22] rounded-2xl shadow-xs border border-slate-200/80 dark:border-[#272E3A] p-5 sm:p-6"
        >
          <div className="flex justify-between items-start gap-3 mb-5">
            <div>
              <h1 className="text-xl sm:text-2xl font-bold text-slate-900 dark:text-slate-100">
                Profile & Preferences
              </h1>
              <p className="text-slate-500 dark:text-slate-400 text-xs sm:text-sm mt-0.5">
                Manage your personal information and reading comfort
              </p>
            </div>
            <button
              onClick={() => setShowEditProfileModal(true)}
              className="bg-blue-600 hover:bg-blue-700 text-white px-3.5 py-2 rounded-xl text-xs sm:text-sm font-semibold flex items-center space-x-1.5 transition shadow-xs shrink-0"
            >
              <Edit2 className="w-3.5 h-3.5" />
              <span>Edit Profile</span>
            </button>
          </div>

          <div className="grid grid-cols-1 sm:grid-cols-2 lg:grid-cols-4 gap-3">
            <div className="flex items-center space-x-3 p-3.5 bg-slate-50 dark:bg-[#1E2530] rounded-xl border border-slate-100 dark:border-[#272E3A]">
              <User className="w-4 h-4 text-blue-600 dark:text-blue-400 shrink-0" />
              <div className="truncate">
                <p className="text-[11px] text-slate-400 font-medium">
                  Full Name
                </p>
                <p className="text-sm font-semibold text-slate-900 dark:text-slate-100 truncate">
                  {userProfile?.displayName || "Not set"}
                </p>
              </div>
            </div>
            <div className="flex items-center space-x-3 p-3.5 bg-slate-50 dark:bg-[#1E2530] rounded-xl border border-slate-100 dark:border-[#272E3A]">
              <Mail className="w-4 h-4 text-blue-600 dark:text-blue-400 shrink-0" />
              <div className="truncate">
                <p className="text-[11px] text-slate-400 font-medium">Email</p>
                <p className="text-sm font-semibold text-slate-900 dark:text-slate-100 truncate">
                  {userProfile?.email || currentUser?.email}
                </p>
              </div>
            </div>
            <div className="flex items-center space-x-3 p-3.5 bg-slate-50 dark:bg-[#1E2530] rounded-xl border border-slate-100 dark:border-[#272E3A]">
              <Phone className="w-4 h-4 text-blue-600 dark:text-blue-400 shrink-0" />
              <div className="truncate">
                <p className="text-[11px] text-slate-400 font-medium">Phone</p>
                <p className="text-sm font-semibold text-slate-900 dark:text-slate-100 truncate">
                  {userProfile?.phone || "Not set"}
                </p>
              </div>
            </div>
            <div className="flex items-center space-x-3 p-3.5 bg-slate-50 dark:bg-[#1E2530] rounded-xl border border-slate-100 dark:border-[#272E3A]">
              <CreditCard className="w-4 h-4 text-blue-600 dark:text-blue-400 shrink-0" />
              <div className="truncate">
                <p className="text-[11px] text-slate-400 font-medium">
                  Currency
                </p>
                <p className="text-sm font-semibold text-slate-900 dark:text-slate-100 truncate">
                  {userProfile?.currency || "INR"} ({currencySymbol})
                </p>
              </div>
            </div>
          </div>
        </motion.div>

        {/* Appearance & Text Size Section (matches Mobile App AccountsScreen card) */}
        <motion.div
          initial={{ opacity: 0, y: 12 }}
          animate={{ opacity: 1, y: 0 }}
          className="bg-white dark:bg-[#161B22] rounded-2xl shadow-xs border border-slate-200/80 dark:border-[#272E3A] p-5 sm:p-6 space-y-5"
        >
          <div className="flex items-center gap-3">
            <div className="w-10 h-10 rounded-xl bg-blue-50 dark:bg-blue-500/15 flex items-center justify-center shrink-0">
              <Palette className="w-5 h-5 text-blue-600 dark:text-blue-400" />
            </div>
            <div>
              <h2 className="text-base sm:text-lg font-bold text-slate-900 dark:text-slate-100">
                Appearance & Text Size
              </h2>
              <p className="text-xs text-slate-500 dark:text-slate-400">
                Matches your device theme or stays fixed to Light / Dark
              </p>
            </div>
          </div>

          <div className="grid grid-cols-1 lg:grid-cols-2 gap-5">
            {/* Theme Switcher */}
            <div>
              <p className="text-xs font-semibold uppercase tracking-wider text-slate-500 dark:text-slate-400 mb-2">
                Theme Mode
              </p>
              <div className="grid grid-cols-3 gap-2 p-1.5 bg-slate-100 dark:bg-[#1E2530] rounded-xl border border-slate-200/70 dark:border-[#272E3A]">
                {THEME_OPTIONS.map((opt) => {
                  const ThemeIcon = getThemeIcon(opt.id);
                  const active = themeMode === opt.id;
                  return (
                    <button
                      key={opt.id}
                      type="button"
                      onClick={() => setThemeMode(opt.id)}
                      className={`flex items-center justify-center gap-1.5 py-2.5 px-3 rounded-lg text-xs sm:text-sm font-semibold transition ${
                        active
                          ? "bg-blue-600 text-white shadow-xs"
                          : "text-slate-600 dark:text-slate-300 hover:bg-white/60 dark:hover:bg-white/5"
                      }`}
                    >
                      <ThemeIcon className="w-4 h-4" />
                      <span>{opt.label}</span>
                    </button>
                  );
                })}
              </div>
            </div>

            {/* Text Scale Switcher */}
            <div>
              <p className="text-xs font-semibold uppercase tracking-wider text-slate-500 dark:text-slate-400 mb-2">
                Reading Comfort Scale
              </p>
              <div className="grid grid-cols-4 gap-1.5 p-1.5 bg-slate-100 dark:bg-[#1E2530] rounded-xl border border-slate-200/70 dark:border-[#272E3A]">
                {TEXT_SCALE_OPTIONS.map((opt) => {
                  const active = textScale === opt.value;
                  return (
                    <button
                      key={opt.value}
                      type="button"
                      onClick={() => setTextScale(opt.value)}
                      className={`py-2 px-1 rounded-lg text-center transition ${
                        active
                          ? "bg-white dark:bg-[#161B22] text-blue-600 dark:text-blue-400 shadow-xs font-bold"
                          : "text-slate-600 dark:text-slate-300 font-medium hover:text-slate-900 dark:hover:text-white"
                      }`}
                    >
                      <div className="text-xs sm:text-sm leading-tight">
                        {opt.label}
                      </div>
                      <div className="text-[10px] opacity-75">{opt.pct}</div>
                    </button>
                  );
                })}
              </div>
            </div>
          </div>

          <div className="p-3.5 rounded-xl bg-slate-50 dark:bg-[#1E2530] border border-slate-200/70 dark:border-[#272E3A] flex flex-wrap items-center justify-between gap-2">
            <span className="text-xs text-slate-500 dark:text-slate-400">
              Live text preview
            </span>
            <span className="text-sm font-bold font-display tabular-nums text-slate-900 dark:text-slate-100">
              The quick {currencySymbol}1,250.00 balance
            </span>
          </div>
        </motion.div>

        {/* Accounts Section */}
        <div>
          <div className="flex items-center justify-between gap-3 mb-4">
            <div>
              <h2 className="text-xl sm:text-2xl font-bold text-slate-900 dark:text-slate-100">
                Your Accounts
              </h2>
              <p className="text-xs text-slate-500 dark:text-slate-400 mt-0.5">
                Tap any account to view balance trend and recent activity
              </p>
            </div>
            <div className="flex items-center space-x-2 shrink-0">
              <span className="hidden sm:inline-block text-xs px-2.5 py-1 rounded-full bg-blue-50 dark:bg-blue-500/15 text-blue-700 dark:text-blue-400 font-semibold border border-blue-200 dark:border-blue-500/30">
                {accounts.length} Account{accounts.length === 1 ? "" : "s"}
              </span>
              <button
                onClick={() => setShowAddAccountModal(true)}
                className="flex items-center space-x-1.5 bg-blue-600 hover:bg-blue-700 text-white px-3.5 py-2 rounded-xl text-xs font-semibold shadow-xs transition"
              >
                <Plus className="w-4 h-4" />
                <span>Add Account</span>
              </button>
            </div>
          </div>

          <div className="grid grid-cols-1 gap-3.5">
            <AnimatePresence>
              {accounts.map((account) => {
                const Icon = getAccountIcon(account.type);
                return (
                  <motion.div
                    key={account.id}
                    initial={{ opacity: 0, y: 10 }}
                    animate={{ opacity: 1, y: 0 }}
                    exit={{ opacity: 0, scale: 0.96 }}
                    className="bg-white dark:bg-[#161B22] rounded-2xl shadow-xs border border-slate-200/80 dark:border-[#272E3A] hover:shadow-md hover:border-blue-300 dark:hover:border-blue-500/40 transition-all overflow-hidden"
                  >
                    {/* Mobile Compact Row (matches Mobile App) */}
                    <div
                      onClick={() => setSelectedDetailAccount(account)}
                      className="md:hidden p-4 flex items-center justify-between gap-3 cursor-pointer active:bg-slate-50 dark:active:bg-white/5 transition-colors"
                    >
                      <div className="flex items-center space-x-3.5 min-w-0">
                        <div className="w-11 h-11 bg-blue-50 dark:bg-blue-500/15 rounded-xl flex items-center justify-center shrink-0">
                          <Icon className="w-5 h-5 text-blue-600 dark:text-blue-400" />
                        </div>
                        <div className="min-w-0">
                          <h3 className="font-semibold text-slate-900 dark:text-slate-100 text-base truncate">
                            {account.name}
                          </h3>
                          <p className="text-xs text-slate-500 dark:text-slate-400 capitalize">
                            {account.type?.replace("_", " ")}
                          </p>
                        </div>
                      </div>

                      <div className="flex items-center space-x-2 shrink-0">
                        <p className="text-lg font-bold font-display tabular-nums text-slate-900 dark:text-slate-100">
                          {currencySymbol}
                          {account.balance?.toLocaleString("en-IN", {
                            minimumFractionDigits: 2,
                          })}
                        </p>
                        <ChevronRight className="w-4 h-4 text-slate-400" />
                      </div>
                    </div>

                    {/* Desktop Row */}
                    <div
                      onClick={() => setSelectedDetailAccount(account)}
                      className="hidden md:flex items-center justify-between p-5 cursor-pointer hover:bg-slate-50/70 dark:hover:bg-white/5 transition-colors"
                    >
                      <div className="flex items-center space-x-4">
                        <div className="w-12 h-12 bg-blue-50 dark:bg-blue-500/15 rounded-2xl flex items-center justify-center shrink-0">
                          <Icon className="w-6 h-6 text-blue-600 dark:text-blue-400" />
                        </div>
                        <div>
                          <div className="flex items-center gap-2">
                            <h3 className="text-lg font-bold text-slate-900 dark:text-slate-100">
                              {account.name}
                            </h3>
                            <span className="text-[11px] px-2 py-0.5 rounded-full bg-slate-100 dark:bg-[#1E2530] text-slate-600 dark:text-slate-300 capitalize font-medium">
                              {account.type?.replace("_", " ")}
                            </span>
                          </div>
                          <p className="text-xs text-slate-400 mt-0.5">
                            Click to view balance graph and recent activity
                          </p>
                        </div>
                      </div>

                      <div className="flex items-center space-x-6">
                        <div className="text-right">
                          <p className="text-2xl font-extrabold font-display tabular-nums text-blue-600 dark:text-blue-400">
                            {currencySymbol}
                            {account.balance?.toLocaleString("en-IN", {
                              minimumFractionDigits: 2,
                            })}
                          </p>
                          <span className="text-xs text-slate-400 font-medium">
                            Current Balance
                          </span>
                        </div>

                        <div
                          className="flex items-center gap-2"
                          onClick={(e) => e.stopPropagation()}
                        >
                          <button
                            onClick={() => setSelectedDetailAccount(account)}
                            className="flex items-center gap-1.5 px-3 py-1.5 text-xs font-semibold text-blue-700 dark:text-blue-400 bg-blue-50 dark:bg-blue-500/15 hover:bg-blue-100 dark:hover:bg-blue-500/25 rounded-xl transition border border-blue-200/70 dark:border-blue-500/30"
                            title="View graph and transactions popup"
                          >
                            <TrendingUp className="w-3.5 h-3.5" />
                            <span>View Details</span>
                          </button>
                          <button
                            onClick={() => setEditingAccount(account.id)}
                            className="p-2 text-slate-500 dark:text-slate-400 hover:text-blue-600 dark:hover:text-blue-400 hover:bg-blue-50 dark:hover:bg-blue-500/10 rounded-xl transition"
                            title="Edit Account"
                          >
                            <Edit2 className="w-4 h-4" />
                          </button>
                          <button
                            onClick={() => requestDeleteAccount(account.id)}
                            className="p-2 text-slate-400 hover:text-red-600 dark:hover:text-red-400 hover:bg-red-50 dark:hover:bg-red-500/10 rounded-xl transition"
                            title="Delete Account"
                          >
                            <Trash2 className="w-4 h-4" />
                          </button>
                        </div>
                      </div>
                    </div>
                  </motion.div>
                );
              })}
            </AnimatePresence>
          </div>

          {accounts.length === 0 && (
            <div className="bg-white dark:bg-[#161B22] rounded-2xl shadow-xs border border-slate-200/80 dark:border-[#272E3A] p-12 text-center">
              <Wallet className="w-14 h-14 text-slate-300 dark:text-slate-600 mx-auto mb-3" />
              <p className="text-slate-800 dark:text-slate-200 font-semibold text-base">
                No accounts found
              </p>
              <p className="text-slate-400 text-xs mt-1">
                Create your first account from the Dashboard to start tracking.
              </p>
            </div>
          )}
        </div>

        {/* Confirmed Sign Out Button */}
        <div className="pt-4 flex justify-center">
          <button
            onClick={() =>
              setConfirmState({
                title: "Sign Out?",
                message:
                  "Are you sure you want to sign out of IN & OUT Budget Manager?",
                confirmLabel: "Sign Out",
                tone: "primary",
                onConfirm: async () => {
                  await logout();
                  navigate("/login");
                },
              })
            }
            className="flex items-center gap-2.5 bg-white dark:bg-[#161B22] text-red-600 dark:text-red-400 border border-red-200 dark:border-red-500/30 px-6 py-2.5 rounded-xl font-semibold hover:bg-red-50 dark:hover:bg-red-500/10 transition shadow-xs text-sm"
          >
            <LogOut className="w-4 h-4" />
            <span>Sign Out</span>
          </button>
        </div>
      </div>

      {/* Account Detail Modal */}
      <Suspense fallback={null}>
        {selectedDetailAccount && (
          <AccountDetailModal
            key={selectedDetailAccount.id}
            account={selectedDetailAccount}
            isOpen={Boolean(selectedDetailAccount)}
            onClose={() => setSelectedDetailAccount(null)}
            transactions={transactions}
            currencySymbol={currencySymbol}
            onEdit={(accId) => setEditingAccount(accId)}
            onDelete={(accId) => requestDeleteAccount(accId)}
          />
        )}

        {showEditProfileModal && (
          <EditProfileModal
            initialProfile={userProfile}
            fallbackEmail={currentUser?.email}
            onClose={() => setShowEditProfileModal(false)}
            onSave={handleUpdateProfile}
          />
        )}

        {showAddAccountModal && (
          <AddAccountModal
            onClose={() => setShowAddAccountModal(false)}
            onSave={handleAddAccount}
          />
        )}
      </Suspense>

      {/* Edit Account Modal */}
      {currentEditingAccountObj && (
        <div
          className="fixed inset-0 z-50 bg-black/60 backdrop-blur-xs flex items-center justify-center p-4"
          onClick={() => setEditingAccount(null)}
        >
          <div
            onClick={(e) => e.stopPropagation()}
            onTouchStart={(e) => {
              e.currentTarget._touchStartY = e.touches[0].clientY;
            }}
            onTouchEnd={(e) => {
              if (!e.currentTarget._touchStartY) return;
              const delta = e.changedTouches[0].clientY - e.currentTarget._touchStartY;
              if (delta > 60) setEditingAccount(null);
            }}
            className="bg-white dark:bg-[#161B22] rounded-2xl max-w-md w-full p-6 shadow-2xl border border-slate-200 dark:border-[#272E3A]"
          >
            <div className="w-full flex justify-center pb-2 cursor-grab">
              <div className="w-12 h-1.5 bg-slate-300 dark:bg-slate-600 rounded-full" />
            </div>

            <div className="flex justify-between items-center pb-4 mb-4 border-b border-slate-100 dark:border-[#272E3A]">
              <h3 className="text-lg font-bold text-slate-900 dark:text-slate-100">
                Edit Account: {currentEditingAccountObj.name}
              </h3>
              <button
                onClick={() => setEditingAccount(null)}
                className="p-1.5 text-slate-400 hover:text-slate-600 dark:hover:text-slate-200 hover:bg-slate-100 dark:hover:bg-white/10 rounded-lg transition"
              >
                <X className="w-5 h-5" />
              </button>
            </div>

            <form
              onSubmit={(e) => {
                e.preventDefault();
                const name = e.target.accountName.value;
                const balance = parseFloat(e.target.accountBalance.value);
                const type = e.target.accountType.value;
                handleUpdateAccount(currentEditingAccountObj.id, {
                  name,
                  balance,
                  type,
                });
              }}
              className="space-y-4"
            >
              <div>
                <label className="block text-xs font-semibold uppercase tracking-wider text-slate-500 dark:text-slate-400 mb-1">
                  Account Name
                </label>
                <input
                  name="accountName"
                  type="text"
                  defaultValue={currentEditingAccountObj.name}
                  className="w-full px-3.5 py-2.5 bg-slate-50 dark:bg-[#1E2530] border border-slate-200 dark:border-[#333D4D] rounded-xl text-sm text-slate-900 dark:text-slate-100 focus:outline-none focus:ring-2 focus:ring-blue-500"
                  required
                />
              </div>

              <div>
                <label className="block text-xs font-semibold uppercase tracking-wider text-slate-500 dark:text-slate-400 mb-1">
                  Balance ({currencySymbol})
                </label>
                <input
                  name="accountBalance"
                  type="number"
                  step="0.01"
                  defaultValue={currentEditingAccountObj.balance}
                  className="w-full px-3.5 py-2.5 bg-slate-50 dark:bg-[#1E2530] border border-slate-200 dark:border-[#333D4D] rounded-xl text-sm text-slate-900 dark:text-slate-100 focus:outline-none focus:ring-2 focus:ring-blue-500"
                  required
                />
              </div>

              <div>
                <label className="block text-xs font-semibold uppercase tracking-wider text-slate-500 dark:text-slate-400 mb-1">
                  Account Type
                </label>
                <select
                  name="accountType"
                  defaultValue={currentEditingAccountObj.type}
                  className="w-full px-3.5 py-2.5 bg-slate-50 dark:bg-[#1E2530] border border-slate-200 dark:border-[#333D4D] rounded-xl text-sm text-slate-900 dark:text-slate-100 focus:outline-none focus:ring-2 focus:ring-blue-500"
                >
                  <option value="bank">Bank Account</option>
                  <option value="savings">Savings Account</option>
                  <option value="credit_card">Credit Card</option>
                  <option value="other">Other</option>
                </select>
              </div>

              <div className="flex gap-3 pt-3 border-t border-slate-100 dark:border-[#272E3A]">
                <button
                  type="button"
                  onClick={() => setEditingAccount(null)}
                  className="flex-1 px-4 py-2.5 text-sm font-medium text-slate-700 dark:text-slate-200 bg-slate-100 dark:bg-[#1E2530] hover:bg-slate-200 dark:hover:bg-[#272E3A] rounded-xl transition"
                >
                  Cancel
                </button>
                <button
                  type="submit"
                  className="flex-1 px-4 py-2.5 text-sm font-semibold text-white bg-blue-600 hover:bg-blue-700 rounded-xl transition shadow-xs"
                >
                  Save Changes
                </button>
              </div>
            </form>
          </div>
        </div>
      )}

      <ConfirmModal
        isOpen={Boolean(confirmState)}
        onClose={() => setConfirmState(null)}
        onConfirm={confirmState?.onConfirm || (() => {})}
        title={confirmState?.title}
        message={confirmState?.message}
        confirmLabel={confirmState?.confirmLabel || "Delete"}
        tone={confirmState?.tone || "danger"}
      />
    </div>
  );
};

export default Accounts;
