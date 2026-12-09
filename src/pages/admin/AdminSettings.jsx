import { useState, useEffect } from "react";
import {
  getAdminSettings,
  updateAdminSettings,
  changeAdminPassword,
  deleteAllUsers,
} from "../../firebase/adminService";
import { useAdmin } from "../../contexts/AdminContext";
import { validatePassword } from "../../utils/passwordValidator";
import { motion, AnimatePresence } from "framer-motion";
import {
  Settings,
  Lock,
  Eye,
  EyeOff,
  AlertTriangle,
  Loader,
  Save,
  Shield,
  Trash2,
  RefreshCw,
  Info,
  ToggleLeft,
  ToggleRight,
  UserPlus,
  UserCheck,
  Crown,
  Mail,
} from "lucide-react";
import toast from "react-hot-toast";
import ConfirmModal from "../../components/ConfirmModal";

const AdminSettings = () => {
  const {
    adminEmail,
    primaryAdmin,
    adminEmails,
    isPrimaryAdmin,
    addNewAdmin,
    removeAdmin,
    refreshAdmins,
  } = useAdmin();

  const [loading, setLoading] = useState(true);
  const [saving, setSaving] = useState(false);

  const [newAdminInput, setNewAdminInput] = useState("");
  const [addingAdmin, setAddingAdmin] = useState(false);
  const [revokingEmail, setRevokingEmail] = useState(null);
  const [pendingRevokeEmail, setPendingRevokeEmail] = useState(null);

  const [appVersion, setAppVersion] = useState("");
  const [appName, setAppName] = useState("");
  const [maintenanceMode, setMaintenanceMode] = useState(false);

  const [currentPass, setCurrentPass] = useState("");
  const [newPass, setNewPass] = useState("");
  const [confirmPass, setConfirmPass] = useState("");
  const [showCurrentPass, setShowCurrentPass] = useState(false);
  const [showNewPass, setShowNewPass] = useState(false);
  const [changingPass, setChangingPass] = useState(false);

  const [deleteConfirmText, setDeleteConfirmText] = useState("");
  const [deleting, setDeleting] = useState(false);
  const [showDangerZone, setShowDangerZone] = useState(false);

  const fetchSettings = async () => {
    try {
      const data = await getAdminSettings();
      setAppVersion(data?.appVersion || "");
      setAppName(data?.appName || "");
      setMaintenanceMode(data?.maintenanceMode || false);
      if (refreshAdmins) await refreshAdmins();
    } catch (err) {
      console.error("Error loading settings:", err);
      toast.error("Failed to load settings");
    } finally {
      setLoading(false);
    }
  };

  useEffect(() => {
    const init = async () => {
      await fetchSettings();
    };
    init();
  }, []); // eslint-disable-line react-hooks/exhaustive-deps

  const handleAddNewAdmin = async (e) => {
    e.preventDefault();
    if (!newAdminInput.trim()) {
      toast.error("Please enter a valid email or user ID");
      return;
    }
    setAddingAdmin(true);
    try {
      await addNewAdmin(newAdminInput.trim());
      toast.success(`Admin access granted to "${newAdminInput.trim()}".`);
      setNewAdminInput("");
      await fetchSettings();
    } catch (err) {
      toast.error(err.message || "Failed to add administrator");
    } finally {
      setAddingAdmin(false);
    }
  };

  const handleConfirmRevokeAdmin = async () => {
    if (!pendingRevokeEmail) return;
    setRevokingEmail(pendingRevokeEmail);
    try {
      await removeAdmin(pendingRevokeEmail);
      toast.success(`Admin access revoked for "${pendingRevokeEmail}".`);
      await fetchSettings();
    } catch (err) {
      toast.error(err.message || "Failed to remove administrator");
    } finally {
      setRevokingEmail(null);
    }
  };

  const handleSaveSettings = async () => {
    setSaving(true);
    try {
      await updateAdminSettings({
        appVersion,
        appName,
        maintenanceMode,
      });
      toast.success("Settings saved successfully!");
      await fetchSettings();
    } catch {
      toast.error("Failed to save settings");
    } finally {
      setSaving(false);
    }
  };

  const handleChangePassword = async (e) => {
    e.preventDefault();
    const pwdErr = validatePassword(newPass);
    if (pwdErr) {
      toast.error(pwdErr);
      return;
    }
    if (newPass !== confirmPass) {
      toast.error("Passwords do not match");
      return;
    }

    setChangingPass(true);
    try {
      await changeAdminPassword(currentPass, newPass);
      toast.success("Password changed successfully!");
      setCurrentPass("");
      setNewPass("");
      setConfirmPass("");
    } catch (error) {
      toast.error(error.message || "Failed to change password");
    } finally {
      setChangingPass(false);
    }
  };

  const handleDeleteAll = async () => {
    setDeleting(true);
    try {
      await deleteAllUsers();
      toast.success("All user data has been deleted");
      setDeleteConfirmText("");
      setShowDangerZone(false);
    } catch {
      toast.error("Failed to delete all data");
    } finally {
      setDeleting(false);
    }
  };

  const getPasswordStrength = (pass) => {
    if (!pass) return { score: 0, label: "", color: "" };
    let score = 0;
    if (pass.length >= 8) score++;
    if (pass.length >= 12) score++;
    if (/[A-Z]/.test(pass)) score++;
    if (/[a-z]/.test(pass)) score++;
    if (/[0-9]/.test(pass)) score++;
    if (/[^A-Za-z0-9]/.test(pass)) score++;

    if (score <= 2) return { score: 1, label: "Weak", color: "bg-red-500" };
    if (score <= 4) return { score: 2, label: "Medium", color: "bg-amber-500" };
    return { score: 3, label: "Strong", color: "bg-emerald-500" };
  };

  const strength = getPasswordStrength(newPass);

  if (loading) {
    return (
      <div className="flex items-center justify-center h-96">
        <Loader className="w-10 h-10 text-blue-600 dark:text-blue-400 animate-spin" />
      </div>
    );
  }

  return (
    <div className="space-y-6 max-w-4xl">
      <div>
        <h1 className="text-2xl sm:text-3xl font-bold text-slate-900 dark:text-slate-100 tracking-tight">
          Admin Settings & Delegation
        </h1>
        <p className="text-slate-500 dark:text-slate-400 mt-1 text-xs sm:text-sm">
          Manage administrator roles, application configuration, and credentials
        </p>
      </div>

      {/* 1. Admin Access & Role Delegation */}
      <div className="bg-white dark:bg-[#161B22] border border-slate-200/80 dark:border-[#272E3A] rounded-2xl sm:rounded-3xl p-5 sm:p-7 shadow-xs">
        <div className="flex items-center space-x-3 mb-5 pb-4 border-b border-slate-100 dark:border-[#272E3A]">
          <div className="w-10 h-10 bg-blue-50 dark:bg-blue-500/15 rounded-xl flex items-center justify-center border border-blue-200 dark:border-blue-500/30 shrink-0">
            <Shield className="w-5 h-5 text-blue-600 dark:text-blue-400" />
          </div>
          <div>
            <h2 className="text-lg sm:text-xl font-bold text-slate-900 dark:text-slate-100">
              Administrator Access & Delegation
            </h2>
            <p className="text-xs text-slate-500 dark:text-slate-400">
              Control authorized administrator IDs
            </p>
          </div>
        </div>

        <div className="grid grid-cols-1 sm:grid-cols-2 gap-3 mb-5">
          <div className="bg-slate-50 dark:bg-[#1E2530] rounded-2xl p-4 border border-slate-200/70 dark:border-[#272E3A]">
            <div className="flex items-center space-x-2 text-xs font-semibold text-blue-600 dark:text-blue-400 mb-1">
              <Crown className="w-4 h-4 text-amber-500" />
              <span>PRIMARY ADMINISTRATOR</span>
            </div>
            <p className="text-sm font-bold text-slate-900 dark:text-slate-100 font-mono break-all">
              {primaryAdmin || "egdmadhankumar@gmail.com"}
            </p>
          </div>

          <div className="bg-slate-50 dark:bg-[#1E2530] rounded-2xl p-4 border border-slate-200/70 dark:border-[#272E3A]">
            <div className="flex items-center space-x-2 text-xs font-semibold text-slate-500 dark:text-slate-400 mb-1">
              <UserCheck className="w-4 h-4 text-emerald-700 dark:text-emerald-400" />
              <span>CURRENT SESSION</span>
            </div>
            <p className="text-sm font-bold text-slate-900 dark:text-slate-100 font-mono break-all">
              {adminEmail || "egdmadhankumar@gmail.com"}
            </p>
            <span
              className={`inline-block mt-1.5 text-[10px] px-2 py-0.5 rounded-full font-semibold ${
                isPrimaryAdmin
                  ? "bg-amber-50 dark:bg-amber-500/15 text-amber-700 dark:text-amber-300"
                  : "bg-blue-50 dark:bg-blue-500/15 text-blue-700 dark:text-blue-300"
              }`}
            >
              {isPrimaryAdmin ? "Primary Owner" : "Delegated Administrator"}
            </span>
          </div>
        </div>

        <div className="mb-5">
          <label className="block text-xs font-semibold uppercase tracking-wider text-slate-400 mb-2">
            Authorized Administrators ({adminEmails?.length || 1})
          </label>
          <div className="space-y-2">
            {adminEmails?.map((email) => {
              const isEmailPrimary =
                email.toLowerCase() === (primaryAdmin || "").toLowerCase();
              return (
                <div
                  key={email}
                  className="flex flex-wrap items-center justify-between gap-2 p-3.5 bg-slate-50 dark:bg-[#1E2530] border border-slate-200/70 dark:border-[#272E3A] rounded-xl"
                >
                  <div className="flex items-center space-x-3 min-w-0">
                    <div
                      className={`w-8 h-8 rounded-lg flex items-center justify-center shrink-0 ${
                        isEmailPrimary
                          ? "bg-amber-50 dark:bg-amber-500/20 text-amber-600 dark:text-amber-400"
                          : "bg-blue-50 dark:bg-blue-500/20 text-blue-600 dark:text-blue-400"
                      }`}
                    >
                      {isEmailPrimary ? (
                        <Crown className="w-4 h-4" />
                      ) : (
                        <Shield className="w-4 h-4" />
                      )}
                    </div>
                    <div className="min-w-0">
                      <p className="text-sm font-medium text-slate-900 dark:text-slate-100 truncate font-mono">
                        {email}
                      </p>
                      <p className="text-[11px] text-slate-500 dark:text-slate-400">
                        {isEmailPrimary ? "Primary Owner" : "Delegated Admin"}
                      </p>
                    </div>
                  </div>

                  {!isEmailPrimary && (
                    <button
                      onClick={() => setPendingRevokeEmail(email)}
                      disabled={revokingEmail === email}
                      className="px-2.5 py-1 text-xs font-semibold text-red-600 dark:text-red-400 bg-red-50 dark:bg-red-500/15 hover:bg-red-100 dark:hover:bg-red-500/25 rounded-lg transition border border-red-200 dark:border-red-500/30 disabled:opacity-50"
                    >
                      {revokingEmail === email ? "Revoking..." : "Revoke Access"}
                    </button>
                  )}
                </div>
              );
            })}
          </div>
        </div>

        <div className="p-4 bg-slate-50 dark:bg-[#1E2530] rounded-2xl border border-slate-200/70 dark:border-[#272E3A]">
          <h3 className="text-sm font-bold text-slate-900 dark:text-slate-100 mb-1 flex items-center space-x-2">
            <UserPlus className="w-4 h-4 text-blue-600 dark:text-blue-400" />
            <span>Add a New Admin</span>
          </h3>
          <p className="text-xs text-slate-500 dark:text-slate-400 mb-3">
            Grant administrative privileges to another user email or Firebase User ID
          </p>

          <form
            onSubmit={handleAddNewAdmin}
            className="flex flex-col sm:flex-row gap-2"
          >
            <div className="relative flex-1">
              <Mail className="absolute left-3.5 top-1/2 -translate-y-1/2 w-4 h-4 text-slate-400" />
              <input
                type="text"
                value={newAdminInput}
                onChange={(e) => setNewAdminInput(e.target.value)}
                placeholder="Enter email or User ID..."
                className="w-full pl-10 pr-4 py-2.5 bg-white dark:bg-[#161B22] border border-slate-200 dark:border-[#333D4D] rounded-xl text-slate-900 dark:text-slate-100 placeholder:text-slate-400 text-sm focus:outline-none focus:ring-2 focus:ring-blue-500"
                required
              />
            </div>
            <button
              type="submit"
              disabled={addingAdmin || !newAdminInput.trim()}
              className="px-5 py-2.5 bg-blue-600 hover:bg-blue-700 text-white rounded-xl text-sm font-semibold transition disabled:opacity-50 flex items-center justify-center space-x-2 shrink-0"
            >
              {addingAdmin ? (
                <RefreshCw className="w-4 h-4 animate-spin" />
              ) : (
                <>
                  <UserPlus className="w-4 h-4" />
                  <span>Grant Access</span>
                </>
              )}
            </button>
          </form>
        </div>
      </div>

      {/* 2. Application Settings */}
      <div className="bg-white dark:bg-[#161B22] border border-slate-200/80 dark:border-[#272E3A] rounded-2xl p-5 sm:p-6 shadow-xs">
        <div className="flex items-center space-x-3 mb-5">
          <div className="w-10 h-10 bg-blue-50 dark:bg-blue-500/15 rounded-xl flex items-center justify-center">
            <Settings className="w-5 h-5 text-blue-600 dark:text-blue-400" />
          </div>
          <div>
            <h2 className="text-lg font-bold text-slate-900 dark:text-slate-100">
              Application Settings
            </h2>
            <p className="text-xs text-slate-500 dark:text-slate-400">
              Version control & app configuration
            </p>
          </div>
        </div>

        <div className="space-y-4">
          <div>
            <label className="block text-xs font-semibold uppercase tracking-wider text-slate-500 dark:text-slate-400 mb-1.5">
              App Name
            </label>
            <input
              type="text"
              value={appName}
              onChange={(e) => setAppName(e.target.value)}
              className="w-full px-3.5 py-2.5 bg-slate-50 dark:bg-[#1E2530] border border-slate-200 dark:border-[#333D4D] rounded-xl text-sm text-slate-900 dark:text-slate-100 focus:outline-none focus:ring-2 focus:ring-blue-500"
            />
          </div>
          <div>
            <label className="block text-xs font-semibold uppercase tracking-wider text-slate-500 dark:text-slate-400 mb-1.5">
              Version
            </label>
            <input
              type="text"
              value={appVersion}
              onChange={(e) => setAppVersion(e.target.value)}
              placeholder="e.g. 1.0.0"
              className="w-full px-3.5 py-2.5 bg-slate-50 dark:bg-[#1E2530] border border-slate-200 dark:border-[#333D4D] rounded-xl text-sm text-slate-900 dark:text-slate-100 focus:outline-none focus:ring-2 focus:ring-blue-500"
            />
          </div>
          <div className="flex items-center justify-between p-4 bg-slate-50 dark:bg-[#1E2530] rounded-xl border border-slate-200/70 dark:border-[#272E3A]">
            <div className="flex items-center space-x-3">
              <Info className="w-5 h-5 text-amber-600 dark:text-amber-400" />
              <div>
                <p className="text-sm font-semibold text-slate-900 dark:text-slate-100">
                  Maintenance Mode
                </p>
                <p className="text-xs text-slate-500 dark:text-slate-400">
                  Disable user access temporarily
                </p>
              </div>
            </div>
            <button
              onClick={() => setMaintenanceMode(!maintenanceMode)}
              className="transition"
            >
              {maintenanceMode ? (
                <ToggleRight className="w-10 h-10 text-amber-600 dark:text-amber-400" />
              ) : (
                <ToggleLeft className="w-10 h-10 text-slate-400" />
              )}
            </button>
          </div>

          <button
            onClick={handleSaveSettings}
            disabled={saving}
            className="w-full py-3 bg-blue-600 hover:bg-blue-700 text-white font-semibold rounded-xl transition disabled:opacity-50 flex items-center justify-center space-x-2 text-sm"
          >
            {saving ? (
              <RefreshCw className="w-4 h-4 animate-spin" />
            ) : (
              <>
                <Save className="w-4 h-4" />
                <span>Save Settings</span>
              </>
            )}
          </button>
        </div>
      </div>

      {/* 3. Password Change Section */}
      <div className="bg-white dark:bg-[#161B22] border border-slate-200/80 dark:border-[#272E3A] rounded-2xl p-5 sm:p-6 shadow-xs">
        <div className="flex items-center space-x-3 mb-5">
          <div className="w-10 h-10 bg-teal-50 dark:bg-teal-500/15 rounded-xl flex items-center justify-center">
            <Lock className="w-5 h-5 text-teal-700 dark:text-teal-400" />
          </div>
          <div>
            <h2 className="text-lg font-bold text-slate-900 dark:text-slate-100">
              Change Admin Password
            </h2>
            <p className="text-xs text-slate-500 dark:text-slate-400">
              Update your account credentials
            </p>
          </div>
        </div>

        <form onSubmit={handleChangePassword} className="space-y-4">
          <div>
            <label className="block text-xs font-semibold uppercase tracking-wider text-slate-500 dark:text-slate-400 mb-1.5">
              Current Password
            </label>
            <div className="relative">
              <Lock className="absolute left-3.5 top-1/2 -translate-y-1/2 w-4 h-4 text-slate-400" />
              <input
                type={showCurrentPass ? "text" : "password"}
                value={currentPass}
                onChange={(e) => setCurrentPass(e.target.value)}
                className="w-full pl-10 pr-11 py-2.5 bg-slate-50 dark:bg-[#1E2530] border border-slate-200 dark:border-[#333D4D] rounded-xl text-sm text-slate-900 dark:text-slate-100 focus:outline-none focus:ring-2 focus:ring-blue-500"
                required
              />
              <button
                type="button"
                onClick={() => setShowCurrentPass(!showCurrentPass)}
                className="absolute right-3.5 top-1/2 -translate-y-1/2 text-slate-400"
              >
                {showCurrentPass ? (
                  <EyeOff className="w-4 h-4" />
                ) : (
                  <Eye className="w-4 h-4" />
                )}
              </button>
            </div>
          </div>

          <div>
            <label className="block text-xs font-semibold uppercase tracking-wider text-slate-500 dark:text-slate-400 mb-1.5">
              New Password
            </label>
            <div className="relative">
              <Shield className="absolute left-3.5 top-1/2 -translate-y-1/2 w-4 h-4 text-slate-400" />
              <input
                type={showNewPass ? "text" : "password"}
                value={newPass}
                onChange={(e) => setNewPass(e.target.value)}
                className="w-full pl-10 pr-11 py-2.5 bg-slate-50 dark:bg-[#1E2530] border border-slate-200 dark:border-[#333D4D] rounded-xl text-sm text-slate-900 dark:text-slate-100 focus:outline-none focus:ring-2 focus:ring-blue-500"
                required
                minLength={8}
              />
              <button
                type="button"
                onClick={() => setShowNewPass(!showNewPass)}
                className="absolute right-3.5 top-1/2 -translate-y-1/2 text-slate-400"
              >
                {showNewPass ? (
                  <EyeOff className="w-4 h-4" />
                ) : (
                  <Eye className="w-4 h-4" />
                )}
              </button>
            </div>
            {newPass && (
              <div className="mt-2">
                <div className="flex space-x-1 mb-1">
                  {[1, 2, 3].map((level) => (
                    <div
                      key={level}
                      className={`h-1.5 flex-1 rounded-full ${
                        strength.score >= level
                          ? strength.color
                          : "bg-slate-200 dark:bg-white/10"
                      }`}
                    />
                  ))}
                </div>
                <p
                  className={`text-xs ${
                    strength.score === 1
                      ? "text-red-600 dark:text-red-400"
                      : strength.score === 2
                      ? "text-amber-600 dark:text-amber-400"
                      : "text-emerald-700 dark:text-emerald-400"
                  }`}
                >
                  {strength.label}
                </p>
              </div>
            )}
          </div>

          <div>
            <label className="block text-xs font-semibold uppercase tracking-wider text-slate-500 dark:text-slate-400 mb-1.5">
              Confirm New Password
            </label>
            <input
              type="password"
              value={confirmPass}
              onChange={(e) => setConfirmPass(e.target.value)}
              className="w-full px-3.5 py-2.5 bg-slate-50 dark:bg-[#1E2530] border border-slate-200 dark:border-[#333D4D] rounded-xl text-sm text-slate-900 dark:text-slate-100 focus:outline-none focus:ring-2 focus:ring-blue-500"
              required
            />
          </div>

          <button
            type="submit"
            disabled={
              changingPass || !currentPass || !newPass || newPass !== confirmPass
            }
            className="w-full py-3 bg-blue-600 hover:bg-blue-700 text-white font-semibold rounded-xl transition disabled:opacity-50 flex items-center justify-center space-x-2 text-sm"
          >
            {changingPass ? (
              <RefreshCw className="w-4 h-4 animate-spin" />
            ) : (
              <>
                <Lock className="w-4 h-4" />
                <span>Update Password</span>
              </>
            )}
          </button>
        </form>
      </div>

      {/* 4. Danger Zone */}
      <div className="bg-red-50/60 dark:bg-red-500/[0.04] border border-red-200 dark:border-red-500/20 rounded-2xl p-5 sm:p-6">
        <div className="flex items-center justify-between gap-2 mb-3">
          <div className="flex items-center space-x-3">
            <div className="w-10 h-10 bg-red-100 dark:bg-red-500/20 rounded-xl flex items-center justify-center">
              <AlertTriangle className="w-5 h-5 text-red-600 dark:text-red-400" />
            </div>
            <div>
              <h2 className="text-base sm:text-lg font-bold text-red-700 dark:text-red-300">
                Danger Zone
              </h2>
              <p className="text-xs text-red-600/80 dark:text-red-400/70">
                Destructive actions — proceed with caution
              </p>
            </div>
          </div>
          <button
            onClick={() => setShowDangerZone(!showDangerZone)}
            className="text-xs font-semibold text-red-600 dark:text-red-400 border border-red-200 dark:border-red-500/30 px-3 py-1.5 rounded-lg"
          >
            {showDangerZone ? "Hide" : "Show"}
          </button>
        </div>

        <AnimatePresence>
          {showDangerZone && (
            <motion.div
              initial={{ height: 0, opacity: 0 }}
              animate={{ height: "auto", opacity: 1 }}
              exit={{ height: 0, opacity: 0 }}
              className="overflow-hidden"
            >
              <div className="pt-4 border-t border-red-200/70 dark:border-red-500/20 space-y-3">
                <p className="text-xs text-red-700 dark:text-red-300">
                  This will permanently delete ALL users, accounts, transactions,
                  and trash items. Type DELETE ALL to confirm:
                </p>
                <input
                  type="text"
                  value={deleteConfirmText}
                  onChange={(e) => setDeleteConfirmText(e.target.value)}
                  placeholder="Type DELETE ALL to confirm"
                  className="w-full px-3.5 py-2.5 bg-white dark:bg-[#161B22] border border-red-200 dark:border-red-500/30 rounded-xl text-slate-900 dark:text-slate-100 font-mono text-sm"
                />
                <button
                  onClick={handleDeleteAll}
                  disabled={deleteConfirmText !== "DELETE ALL" || deleting}
                  className="w-full py-2.5 bg-red-600 text-white rounded-xl hover:bg-red-700 transition disabled:opacity-30 text-sm font-semibold flex items-center justify-center space-x-2"
                >
                  {deleting ? (
                    <RefreshCw className="w-4 h-4 animate-spin" />
                  ) : (
                    <>
                      <Trash2 className="w-4 h-4" />
                      <span>Delete Everything</span>
                    </>
                  )}
                </button>
              </div>
            </motion.div>
          )}
        </AnimatePresence>
      </div>

      <ConfirmModal
        isOpen={Boolean(pendingRevokeEmail)}
        onClose={() => setPendingRevokeEmail(null)}
        onConfirm={handleConfirmRevokeAdmin}
        title="Revoke Administrator Access?"
        message={
          pendingRevokeEmail
            ? `Remove administrator permissions for "${pendingRevokeEmail}"?`
            : ""
        }
        confirmLabel="Revoke Access"
        tone="danger"
      />
    </div>
  );
};

export default AdminSettings;
