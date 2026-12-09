import { useState, useEffect } from "react";
import {
  createApiKey,
  getAllApiKeys,
  toggleApiKey,
  deleteApiKey,
  revokeAllApiKeys,
} from "../../firebase/adminService";
import { motion, AnimatePresence } from "framer-motion";
import {
  Key,
  Plus,
  Copy,
  Trash2,
  Power,
  PowerOff,
  Loader,
  RefreshCw,
  Shield,
  Clock,
  Check,
  Eye,
  EyeOff,
  Zap,
  Globe,
  X,
} from "lucide-react";
import toast from "react-hot-toast";
import ConfirmModal from "../../components/ConfirmModal";

const AdminApiKeys = () => {
  const [apiKeys, setApiKeys] = useState([]);
  const [loading, setLoading] = useState(true);
  const [showCreateModal, setShowCreateModal] = useState(false);
  const [showRevokeAll, setShowRevokeAll] = useState(false);
  const [pendingDeleteKey, setPendingDeleteKey] = useState(null);
  const [newKeyName, setNewKeyName] = useState("");
  const [newKeyDesc, setNewKeyDesc] = useState("");
  const [newKeyPerms, setNewKeyPerms] = useState(["read"]);
  const [newKeyRate, setNewKeyRate] = useState(100);
  const [creating, setCreating] = useState(false);
  const [createdKey, setCreatedKey] = useState(null);
  const [copiedId, setCopiedId] = useState(null);
  const [visibleKeys, setVisibleKeys] = useState({});
  const [showDocs, setShowDocs] = useState(false);

  const fetchKeys = async () => {
    try {
      const keys = await getAllApiKeys();
      setApiKeys(keys);
    } catch (error) {
      console.error("Error:", error);
    } finally {
      setLoading(false);
    }
  };

  useEffect(() => {
    const init = async () => {
      await fetchKeys();
    };
    init();
  }, []);

  const handleCreate = async () => {
    if (!newKeyName.trim()) {
      toast.error("Key name is required");
      return;
    }
    setCreating(true);
    try {
      const result = await createApiKey({
        name: newKeyName,
        description: newKeyDesc,
        permissions: newKeyPerms,
        rateLimit: newKeyRate,
      });
      setCreatedKey(result.key);
      toast.success("API key created!");
      await fetchKeys();
    } catch {
      toast.error("Failed to create API key");
    } finally {
      setCreating(false);
    }
  };

  const handleToggle = async (keyId, currentState) => {
    try {
      await toggleApiKey(keyId, !currentState);
      toast.success(currentState ? "Key deactivated" : "Key activated");
      await fetchKeys();
    } catch {
      toast.error("Failed to toggle key");
    }
  };

  const handleConfirmDelete = async () => {
    if (!pendingDeleteKey?.id) return;
    try {
      await deleteApiKey(pendingDeleteKey.id);
      toast.success("API key deleted");
      await fetchKeys();
    } catch {
      toast.error("Failed to delete key");
    }
  };

  const handleRevokeAll = async () => {
    try {
      await revokeAllApiKeys();
      toast.success("All keys revoked");
      await fetchKeys();
    } catch {
      toast.error("Failed to revoke keys");
    }
  };

  const copyToClipboard = (text, id) => {
    navigator.clipboard.writeText(text);
    setCopiedId(id);
    toast.success("Copied to clipboard!");
    setTimeout(() => setCopiedId(null), 2000);
  };

  const toggleKeyVisibility = (id) => {
    setVisibleKeys((prev) => ({ ...prev, [id]: !prev[id] }));
  };

  const maskKey = (key) => {
    if (!key) return "";
    return key.slice(0, 8) + "•".repeat(16) + key.slice(-4);
  };

  const resetCreateForm = () => {
    setShowCreateModal(false);
    setCreatedKey(null);
    setNewKeyName("");
    setNewKeyDesc("");
    setNewKeyPerms(["read"]);
    setNewKeyRate(100);
  };

  const availablePerms = [
    { key: "read", label: "Read", desc: "Read transactions & accounts", icon: Eye },
    { key: "write", label: "Write", desc: "Create transactions", icon: Zap },
    { key: "delete", label: "Delete", desc: "Delete records", icon: Trash2 },
    { key: "admin", label: "Admin", desc: "Full access", icon: Shield },
  ];

  if (loading) {
    return (
      <div className="flex items-center justify-center h-96">
        <Loader className="w-10 h-10 text-blue-600 dark:text-blue-400 animate-spin" />
      </div>
    );
  }

  return (
    <div className="space-y-6">
      <div className="flex flex-col sm:flex-row sm:items-center sm:justify-between gap-3">
        <div>
          <h1 className="text-2xl sm:text-3xl font-bold text-slate-900 dark:text-slate-100">
            API Keys
          </h1>
          <p className="text-slate-500 dark:text-slate-400 mt-0.5 text-xs sm:text-sm">
            Manage API access for AI integrations & external apps
          </p>
        </div>
        <div className="flex flex-wrap items-center gap-2.5 self-start sm:self-auto">
          <button
            onClick={() => setShowDocs(!showDocs)}
            className="flex items-center space-x-2 px-3.5 py-2.5 bg-white dark:bg-[#161B22] border border-slate-200 dark:border-[#272E3A] rounded-xl text-slate-700 dark:text-slate-200 hover:bg-slate-50 dark:hover:bg-[#1E2530] transition text-xs sm:text-sm font-semibold"
          >
            <Globe className="w-4 h-4" />
            <span>API Docs</span>
          </button>
          <button
            onClick={() => setShowCreateModal(true)}
            className="flex items-center space-x-2 px-4 py-2.5 bg-blue-600 hover:bg-blue-700 text-white rounded-xl transition text-xs sm:text-sm font-semibold shadow-xs"
          >
            <Plus className="w-4 h-4" />
            <span>Generate Key</span>
          </button>
        </div>
      </div>

      <AnimatePresence>
        {showDocs && (
          <motion.div
            initial={{ opacity: 0, height: 0 }}
            animate={{ opacity: 1, height: "auto" }}
            exit={{ opacity: 0, height: 0 }}
            className="overflow-hidden"
          >
            <div className="bg-white dark:bg-[#161B22] border border-slate-200 dark:border-[#272E3A] rounded-2xl p-5 sm:p-6 space-y-4">
              <div className="flex items-center justify-between">
                <h3 className="text-base sm:text-lg font-semibold text-slate-900 dark:text-slate-100 flex items-center space-x-2">
                  <Globe className="w-5 h-5 text-blue-600 dark:text-blue-400" />
                  <span>API Documentation</span>
                </h3>
                <button
                  onClick={() => setShowDocs(false)}
                  className="p-1.5 hover:bg-slate-100 dark:hover:bg-white/10 rounded-lg text-slate-400"
                >
                  <X className="w-4 h-4" />
                </button>
              </div>

              <div className="bg-slate-50 dark:bg-[#1E2530] rounded-xl p-4 border border-slate-200/70 dark:border-[#272E3A] overflow-x-auto">
                <p className="text-xs text-slate-400 mb-1.5 font-semibold">
                  BASE URL
                </p>
                <code className="text-xs sm:text-sm text-blue-600 dark:text-blue-400 font-mono break-all">
                  https://in-out-budget-manager.web.app/api/v1
                </code>
              </div>

              <div className="bg-slate-50 dark:bg-[#1E2530] rounded-xl p-4 border border-slate-200/70 dark:border-[#272E3A]">
                <p className="text-xs text-slate-400 mb-1.5 font-semibold">
                  AUTHENTICATION
                </p>
                <pre className="text-xs text-slate-800 dark:text-slate-200 font-mono bg-white dark:bg-[#0D1117] border border-slate-200 dark:border-[#272E3A] rounded-lg p-3 overflow-x-auto">
                  {`Authorization: Bearer iom_xxxx_xxxx_xxxx_xxxx`}
                </pre>
              </div>
            </div>
          </motion.div>
        )}
      </AnimatePresence>

      {apiKeys.filter((k) => k.isActive).length > 0 && (
        <button
          onClick={() => setShowRevokeAll(true)}
          className="flex items-center space-x-2 px-4 py-2 bg-amber-50 dark:bg-amber-500/15 border border-amber-200 dark:border-amber-500/30 rounded-xl text-amber-800 dark:text-amber-300 hover:bg-amber-100 dark:hover:bg-amber-500/25 transition text-xs sm:text-sm font-semibold"
        >
          <PowerOff className="w-4 h-4" />
          <span>Revoke All Active Keys</span>
        </button>
      )}

      <div className="space-y-3">
        <AnimatePresence mode="popLayout">
          {apiKeys.map((apiKey) => (
            <motion.div
              key={apiKey.id}
              initial={{ opacity: 0, y: 10 }}
              animate={{ opacity: 1, y: 0 }}
              exit={{ opacity: 0 }}
              className={`bg-white dark:bg-[#161B22] border rounded-2xl p-4 sm:p-5 shadow-xs transition-all ${
                apiKey.isActive
                  ? "border-slate-200/80 dark:border-[#272E3A]"
                  : "border-red-200 dark:border-red-500/20 opacity-70"
              }`}
            >
              <div className="flex flex-col sm:flex-row sm:items-start justify-between gap-3">
                <div className="flex items-start space-x-3.5 flex-1 min-w-0">
                  <div
                    className={`w-10 h-10 rounded-xl flex items-center justify-center shrink-0 ${
                      apiKey.isActive
                        ? "bg-blue-50 dark:bg-blue-500/15"
                        : "bg-slate-100 dark:bg-[#1E2530]"
                    }`}
                  >
                    <Key
                      className={`w-5 h-5 ${
                        apiKey.isActive
                          ? "text-blue-600 dark:text-blue-400"
                          : "text-slate-400"
                      }`}
                    />
                  </div>
                  <div className="min-w-0 flex-1">
                    <div className="flex flex-wrap items-center gap-2 mb-1">
                      <p className="text-sm font-bold text-slate-900 dark:text-slate-100">
                        {apiKey.name}
                      </p>
                      <span
                        className={`text-[10px] px-2 py-0.5 rounded-full font-semibold ${
                          apiKey.isActive
                            ? "bg-emerald-50 dark:bg-emerald-500/15 text-emerald-700 dark:text-emerald-400"
                            : "bg-red-50 dark:bg-red-500/15 text-red-600 dark:text-red-400"
                        }`}
                      >
                        {apiKey.isActive ? "Active" : "Revoked"}
                      </span>
                    </div>
                    {apiKey.description && (
                      <p className="text-xs text-slate-500 dark:text-slate-400 mb-2">
                        {apiKey.description}
                      </p>
                    )}

                    <div className="flex items-center space-x-1.5 mb-2">
                      <code className="text-xs font-mono text-slate-700 dark:text-slate-300 bg-slate-100 dark:bg-[#1E2530] px-3 py-1.5 rounded-lg flex-1 min-w-0 truncate">
                        {visibleKeys[apiKey.id]
                          ? apiKey.key
                          : maskKey(apiKey.key)}
                      </code>
                      <button
                        onClick={() => toggleKeyVisibility(apiKey.id)}
                        className="p-1.5 hover:bg-slate-100 dark:hover:bg-white/10 rounded-lg text-slate-500"
                        title="Toggle visibility"
                      >
                        {visibleKeys[apiKey.id] ? (
                          <EyeOff className="w-3.5 h-3.5" />
                        ) : (
                          <Eye className="w-3.5 h-3.5" />
                        )}
                      </button>
                      <button
                        onClick={() => copyToClipboard(apiKey.key, apiKey.id)}
                        className="p-1.5 hover:bg-slate-100 dark:hover:bg-white/10 rounded-lg text-slate-500"
                        title="Copy key"
                      >
                        {copiedId === apiKey.id ? (
                          <Check className="w-3.5 h-3.5 text-emerald-600 dark:text-emerald-400" />
                        ) : (
                          <Copy className="w-3.5 h-3.5" />
                        )}
                      </button>
                    </div>

                    <div className="flex flex-wrap items-center gap-x-4 gap-y-1 text-xs text-slate-500 dark:text-slate-400">
                      <span className="flex items-center space-x-1">
                        <Clock className="w-3 h-3" />
                        <span>
                          Created {apiKey.createdAt?.toLocaleDateString("en-IN")}
                        </span>
                      </span>
                      <span className="flex items-center space-x-1">
                        <Zap className="w-3 h-3" />
                        <span>{apiKey.rateLimit || 100} req/hr</span>
                      </span>
                      <span className="flex items-center space-x-1">
                        <Shield className="w-3 h-3" />
                        <span>
                          {(apiKey.permissions || ["read"]).join(", ")}
                        </span>
                      </span>
                    </div>
                  </div>
                </div>

                <div className="flex items-center space-x-1.5 self-end sm:self-auto shrink-0">
                  <button
                    onClick={() => handleToggle(apiKey.id, apiKey.isActive)}
                    className={`p-2 rounded-xl transition border ${
                      apiKey.isActive
                        ? "bg-amber-50 dark:bg-amber-500/10 border-amber-200 dark:border-amber-500/30 text-amber-700 dark:text-amber-400"
                        : "bg-emerald-50 dark:bg-emerald-500/10 border-emerald-200 dark:border-emerald-500/30 text-emerald-700 dark:text-emerald-400"
                    }`}
                    title={apiKey.isActive ? "Deactivate" : "Activate"}
                  >
                    {apiKey.isActive ? (
                      <PowerOff className="w-4 h-4" />
                    ) : (
                      <Power className="w-4 h-4" />
                    )}
                  </button>
                  <button
                    onClick={() => setPendingDeleteKey(apiKey)}
                    className="p-2 bg-red-50 dark:bg-red-500/10 border border-red-200 dark:border-red-500/30 rounded-xl text-red-600 dark:text-red-400 hover:bg-red-100 dark:hover:bg-red-500/20 transition"
                    title="Delete API key"
                  >
                    <Trash2 className="w-4 h-4" />
                  </button>
                </div>
              </div>
            </motion.div>
          ))}
        </AnimatePresence>

        {apiKeys.length === 0 && (
          <div className="bg-white dark:bg-[#161B22] border border-slate-200/80 dark:border-[#272E3A] rounded-2xl text-center py-16 px-4">
            <div className="w-16 h-16 mx-auto mb-3 bg-slate-100 dark:bg-[#1E2530] rounded-2xl flex items-center justify-center">
              <Key className="w-8 h-8 text-slate-400" />
            </div>
            <h3 className="text-base font-bold text-slate-800 dark:text-slate-200 mb-1">
              No API Keys
            </h3>
            <p className="text-xs text-slate-500 dark:text-slate-400 mb-4">
              Generate an API key to connect external apps & AI services
            </p>
            <button
              onClick={() => setShowCreateModal(true)}
              className="inline-flex items-center space-x-2 px-5 py-2.5 bg-blue-600 hover:bg-blue-700 text-white rounded-xl text-sm font-semibold"
            >
              <Plus className="w-4 h-4" />
              <span>Generate Your First Key</span>
            </button>
          </div>
        )}
      </div>

      {/* Create Key Modal */}
      <AnimatePresence>
        {showCreateModal && (
          <motion.div
            initial={{ opacity: 0 }}
            animate={{ opacity: 1 }}
            exit={{ opacity: 0 }}
            className="fixed inset-0 bg-black/60 backdrop-blur-xs z-50 flex items-center justify-center p-4"
            onClick={() => !createdKey && resetCreateForm()}
          >
            <motion.div
              initial={{ scale: 0.94, opacity: 0 }}
              animate={{ scale: 1, opacity: 1 }}
              exit={{ scale: 0.94, opacity: 0 }}
              className="bg-white dark:bg-[#161B22] border border-slate-200 dark:border-[#272E3A] rounded-2xl w-full max-w-lg max-h-[90vh] overflow-y-auto shadow-2xl"
              onClick={(e) => e.stopPropagation()}
            >
              {createdKey ? (
                <div className="p-6 text-center">
                  <div className="w-16 h-16 mx-auto mb-4 bg-emerald-50 dark:bg-emerald-500/20 rounded-2xl flex items-center justify-center">
                    <Check className="w-8 h-8 text-emerald-600 dark:text-emerald-400" />
                  </div>
                  <h3 className="text-xl font-bold text-slate-900 dark:text-slate-100 mb-2">
                    API Key Created!
                  </h3>
                  <p className="text-xs sm:text-sm text-slate-500 dark:text-slate-400 mb-5">
                    Copy this key now — you won't see the full key again.
                  </p>
                  <div className="flex items-center space-x-2 mb-6">
                    <code className="flex-1 text-xs sm:text-sm font-mono text-emerald-700 dark:text-emerald-400 bg-emerald-50 dark:bg-emerald-500/10 px-4 py-3 rounded-xl border border-emerald-200 dark:border-emerald-500/30 text-left break-all">
                      {createdKey}
                    </code>
                    <button
                      onClick={() => copyToClipboard(createdKey, "new")}
                      className="p-3 bg-slate-100 dark:bg-[#1E2530] rounded-xl text-slate-600 dark:text-slate-300 shrink-0"
                    >
                      {copiedId === "new" ? (
                        <Check className="w-5 h-5 text-emerald-600" />
                      ) : (
                        <Copy className="w-5 h-5" />
                      )}
                    </button>
                  </div>
                  <button
                    onClick={resetCreateForm}
                    className="w-full py-2.5 bg-blue-600 hover:bg-blue-700 text-white font-semibold rounded-xl text-sm"
                  >
                    Done
                  </button>
                </div>
              ) : (
                <>
                  <div className="p-5 sm:p-6 border-b border-slate-100 dark:border-[#272E3A]">
                    <h3 className="text-lg font-bold text-slate-900 dark:text-slate-100">
                      Generate New API Key
                    </h3>
                    <p className="text-xs sm:text-sm text-slate-500 dark:text-slate-400 mt-0.5">
                      Configure access permissions for the new key
                    </p>
                  </div>
                  <div className="p-5 sm:p-6 space-y-4">
                    <div>
                      <label className="block text-xs font-semibold uppercase tracking-wider text-slate-500 dark:text-slate-400 mb-1.5">
                        Key Name *
                      </label>
                      <input
                        type="text"
                        value={newKeyName}
                        onChange={(e) => setNewKeyName(e.target.value)}
                        placeholder="e.g. Integration Key"
                        className="w-full px-3.5 py-2.5 bg-slate-50 dark:bg-[#1E2530] border border-slate-200 dark:border-[#333D4D] rounded-xl text-sm text-slate-900 dark:text-slate-100 focus:outline-none focus:ring-2 focus:ring-blue-500"
                      />
                    </div>
                    <div>
                      <label className="block text-xs font-semibold uppercase tracking-wider text-slate-500 dark:text-slate-400 mb-1.5">
                        Description
                      </label>
                      <input
                        type="text"
                        value={newKeyDesc}
                        onChange={(e) => setNewKeyDesc(e.target.value)}
                        placeholder="What will this key be used for?"
                        className="w-full px-3.5 py-2.5 bg-slate-50 dark:bg-[#1E2530] border border-slate-200 dark:border-[#333D4D] rounded-xl text-sm text-slate-900 dark:text-slate-100 focus:outline-none focus:ring-2 focus:ring-blue-500"
                      />
                    </div>
                    <div>
                      <label className="block text-xs font-semibold uppercase tracking-wider text-slate-500 dark:text-slate-400 mb-1.5">
                        Permissions
                      </label>
                      <div className="grid grid-cols-1 sm:grid-cols-2 gap-2">
                        {availablePerms.map((perm) => {
                          const PermIcon = perm.icon;
                          const isSelected = newKeyPerms.includes(perm.key);
                          return (
                            <button
                              key={perm.key}
                              type="button"
                              onClick={() =>
                                setNewKeyPerms((prev) =>
                                  isSelected
                                    ? prev.filter((p) => p !== perm.key)
                                    : [...prev, perm.key]
                                )
                              }
                              className={`flex items-center space-x-2.5 p-3 rounded-xl border text-left text-xs transition ${
                                isSelected
                                  ? "bg-blue-50 dark:bg-blue-500/15 border-blue-300 dark:border-blue-500/40 text-blue-700 dark:text-blue-300"
                                  : "bg-slate-50 dark:bg-[#1E2530] border-slate-200 dark:border-[#272E3A] text-slate-600 dark:text-slate-300"
                              }`}
                            >
                              <PermIcon className="w-4 h-4 shrink-0" />
                              <div>
                                <p className="font-semibold">{perm.label}</p>
                                <p className="text-[10px] opacity-75">
                                  {perm.desc}
                                </p>
                              </div>
                            </button>
                          );
                        })}
                      </div>
                    </div>
                    <div>
                      <label className="block text-xs font-semibold uppercase tracking-wider text-slate-500 dark:text-slate-400 mb-1.5">
                        Rate Limit (requests/hour)
                      </label>
                      <input
                        type="number"
                        value={newKeyRate}
                        onChange={(e) => setNewKeyRate(Number(e.target.value))}
                        min={1}
                        max={10000}
                        className="w-full px-3.5 py-2.5 bg-slate-50 dark:bg-[#1E2530] border border-slate-200 dark:border-[#333D4D] rounded-xl text-sm text-slate-900 dark:text-slate-100 focus:outline-none focus:ring-2 focus:ring-blue-500"
                      />
                    </div>
                  </div>
                  <div className="p-5 sm:p-6 border-t border-slate-100 dark:border-[#272E3A] flex space-x-3">
                    <button
                      onClick={resetCreateForm}
                      className="flex-1 py-2.5 bg-slate-100 dark:bg-[#1E2530] rounded-xl text-slate-700 dark:text-slate-200 text-sm font-semibold"
                    >
                      Cancel
                    </button>
                    <button
                      onClick={handleCreate}
                      disabled={creating || !newKeyName.trim()}
                      className="flex-1 py-2.5 bg-blue-600 hover:bg-blue-700 text-white rounded-xl disabled:opacity-50 text-sm font-semibold flex items-center justify-center space-x-2"
                    >
                      {creating ? (
                        <RefreshCw className="w-4 h-4 animate-spin" />
                      ) : (
                        <>
                          <Key className="w-4 h-4" />
                          <span>Generate</span>
                        </>
                      )}
                    </button>
                  </div>
                </>
              )}
            </motion.div>
          </motion.div>
        )}
      </AnimatePresence>

      <ConfirmModal
        isOpen={Boolean(pendingDeleteKey)}
        onClose={() => setPendingDeleteKey(null)}
        onConfirm={handleConfirmDelete}
        title="Delete API Key?"
        message={
          pendingDeleteKey
            ? `Permanently delete API key "${pendingDeleteKey.name}"? External integrations using this key will stop working immediately.`
            : ""
        }
        confirmLabel="Delete"
        tone="danger"
      />

      <ConfirmModal
        isOpen={showRevokeAll}
        onClose={() => setShowRevokeAll(false)}
        onConfirm={handleRevokeAll}
        title="Revoke All Active Keys?"
        message="All active API keys will be deactivated immediately. You can re-activate keys individually later."
        confirmLabel="Revoke All"
        tone="warning"
      />
    </div>
  );
};

export default AdminApiKeys;
