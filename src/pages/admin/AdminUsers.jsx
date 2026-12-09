import { useState, useEffect } from "react";
import {
  getAllUsers,
  getUserDetailsById,
  deleteAllUserData,
  toggleUserStatus,
} from "../../firebase/adminService";
import { motion, AnimatePresence } from "framer-motion";
import {
  Users,
  Search,
  Eye,
  Trash2,
  X,
  Mail,
  Phone,
  Calendar,
  Wallet,
  ArrowUpDown,
  Loader,
  ChevronDown,
  ChevronUp,
  AlertTriangle,
  Copy,
  Check,
  Shield,
  ShieldCheck,
  ShieldAlert,
  UserX,
  UserCheck,
} from "lucide-react";
import toast from "react-hot-toast";

const SortIcon = ({ field, sortField, sortAsc }) => {
  if (sortField !== field) return null;
  return sortAsc ? (
    <ChevronUp className="w-3.5 h-3.5 inline ml-1" />
  ) : (
    <ChevronDown className="w-3.5 h-3.5 inline ml-1" />
  );
};

const AdminUsers = () => {
  const [users, setUsers] = useState([]);
  const [loading, setLoading] = useState(true);
  const [searchQuery, setSearchQuery] = useState("");
  const [statusFilter, setStatusFilter] = useState("all");
  const [selectedUser, setSelectedUser] = useState(null);
  const [detailLoading, setDetailLoading] = useState(false);
  const [deleteConfirm, setDeleteConfirm] = useState(null);
  const [deleteText, setDeleteText] = useState("");
  const [sortField, setSortField] = useState("createdAt");
  const [sortAsc, setSortAsc] = useState(false);
  const [copiedId, setCopiedId] = useState(null);
  const [togglingId, setTogglingId] = useState(null);

  const fetchUsers = async () => {
    try {
      const data = await getAllUsers();
      setUsers(data);
    } catch (error) {
      console.error("Error fetching users:", error);
      toast.error("Failed to load users");
    } finally {
      setLoading(false);
    }
  };

  useEffect(() => {
    const init = async () => {
      await fetchUsers();
    };
    init();
  }, []);

  const handleCopyId = (userId, e) => {
    e?.stopPropagation();
    navigator.clipboard.writeText(userId);
    setCopiedId(userId);
    toast.success("User ID copied to clipboard!");
    setTimeout(() => setCopiedId(null), 2500);
  };

  const handleToggleStatus = async (user, e) => {
    e?.stopPropagation();
    if (user.email?.toLowerCase().trim() === "egdmadhankumar@gmail.com") {
      toast.error(
        "Primary administrator (egdmadhankumar@gmail.com) is the source root and cannot be disabled."
      );
      return;
    }
    const currentStatus = user.status || "active";
    const nextStatus = currentStatus === "disabled" ? "active" : "disabled";
    setTogglingId(user.id);

    try {
      await toggleUserStatus(user.id, currentStatus);
      setUsers((prev) =>
        prev.map((u) =>
          u.id === user.id
            ? { ...u, status: nextStatus, disabled: nextStatus === "disabled" }
            : u
        )
      );
      if (selectedUser && selectedUser.id === user.id) {
        setSelectedUser((prev) => ({
          ...prev,
          status: nextStatus,
          disabled: nextStatus === "disabled",
        }));
      }
      toast.success(
        nextStatus === "active"
          ? `User "${user.displayName || user.email}" is now ACTIVE.`
          : `User "${user.displayName || user.email}" has been DISABLED.`
      );
    } catch (err) {
      console.error("Failed to toggle user status:", err);
      toast.error("Failed to update user status");
    } finally {
      setTogglingId(null);
    }
  };

  const handleViewUser = async (userId) => {
    setDetailLoading(true);
    try {
      const details = await getUserDetailsById(userId);
      setSelectedUser(details);
    } catch (error) {
      console.error("Error fetching user details:", error);
      toast.error("Failed to load user details");
    } finally {
      setDetailLoading(false);
    }
  };

  const handleDeleteUser = async (userId) => {
    try {
      await deleteAllUserData(userId);
      toast.success("User deleted successfully");
      setDeleteConfirm(null);
      setDeleteText("");
      setSelectedUser(null);
      await fetchUsers();
    } catch (error) {
      console.error("Error deleting user:", error);
      toast.error("Failed to delete user");
    }
  };

  const totalUserCount = users.length;
  const activeUserCount = users.filter(
    (u) => (u.status || "active") !== "disabled"
  ).length;
  const disabledUserCount = users.filter(
    (u) => (u.status || "active") === "disabled"
  ).length;

  const filteredUsers = users
    .filter((u) => {
      const userStatus = u.status || "active";
      if (statusFilter !== "all" && userStatus !== statusFilter) return false;
      const q = searchQuery.toLowerCase();
      return (
        u.id?.toLowerCase().includes(q) ||
        u.displayName?.toLowerCase().includes(q) ||
        u.email?.toLowerCase().includes(q) ||
        u.phone?.toLowerCase().includes(q)
      );
    })
    .sort((a, b) => {
      let aVal, bVal;
      if (sortField === "createdAt") {
        aVal = a.createdAt?.toDate?.() || a.createdAt || new Date(0);
        bVal = b.createdAt?.toDate?.() || b.createdAt || new Date(0);
      } else if (sortField === "totalBalance") {
        aVal = a.totalBalance || 0;
        bVal = b.totalBalance || 0;
      } else if (sortField === "transactionCount") {
        aVal = a.transactionCount || 0;
        bVal = b.transactionCount || 0;
      } else {
        aVal = a[sortField] || "";
        bVal = b[sortField] || "";
      }
      if (sortAsc) return aVal > bVal ? 1 : -1;
      return aVal < bVal ? 1 : -1;
    });

  const toggleSort = (field) => {
    if (sortField === field) setSortAsc(!sortAsc);
    else {
      setSortField(field);
      setSortAsc(false);
    }
  };

  const formatDate = (date) => {
    if (!date) return "N/A";
    const d = date?.toDate?.() || new Date(date);
    return d.toLocaleDateString("en-IN", {
      day: "2-digit",
      month: "short",
      year: "numeric",
    });
  };

  if (loading) {
    return (
      <div className="flex items-center justify-center h-96">
        <Loader className="w-10 h-10 text-blue-600 dark:text-blue-400 animate-spin" />
      </div>
    );
  }

  return (
    <div className="space-y-5">
      <div>
        <h1 className="text-2xl sm:text-3xl font-bold text-slate-900 dark:text-slate-100 tracking-tight">
          User Management & Access Control
        </h1>
        <p className="text-slate-500 dark:text-slate-400 mt-1 text-xs sm:text-sm">
          Inspect registered user IDs and control active/disabled access modes
        </p>
      </div>

      {/* Summary Metric Cards */}
      <div className="grid grid-cols-1 sm:grid-cols-3 gap-3.5">
        <div
          onClick={() => setStatusFilter("all")}
          className={`p-4 sm:p-5 rounded-2xl border transition cursor-pointer ${
            statusFilter === "all"
              ? "bg-blue-50 dark:bg-blue-500/15 border-blue-300 dark:border-blue-500/40"
              : "bg-white dark:bg-[#161B22] border-slate-200/80 dark:border-[#272E3A]"
          }`}
        >
          <div className="flex items-center justify-between mb-1.5">
            <span className="text-xs font-semibold uppercase tracking-wider text-slate-500 dark:text-slate-400">
              Total Users
            </span>
            <Users className="w-5 h-5 text-blue-600 dark:text-blue-400" />
          </div>
          <p className="text-2xl sm:text-3xl font-extrabold text-slate-900 dark:text-slate-100">
            {totalUserCount}
          </p>
        </div>

        <div
          onClick={() => setStatusFilter("active")}
          className={`p-4 sm:p-5 rounded-2xl border transition cursor-pointer ${
            statusFilter === "active"
              ? "bg-emerald-50 dark:bg-emerald-500/15 border-emerald-300 dark:border-emerald-500/40"
              : "bg-white dark:bg-[#161B22] border-slate-200/80 dark:border-[#272E3A]"
          }`}
        >
          <div className="flex items-center justify-between mb-1.5">
            <span className="text-xs font-semibold uppercase tracking-wider text-slate-500 dark:text-slate-400">
              Active Accounts
            </span>
            <ShieldCheck className="w-5 h-5 text-emerald-700 dark:text-emerald-400" />
          </div>
          <p className="text-2xl sm:text-3xl font-extrabold text-emerald-700 dark:text-emerald-400">
            {activeUserCount}
          </p>
        </div>

        <div
          onClick={() => setStatusFilter("disabled")}
          className={`p-4 sm:p-5 rounded-2xl border transition cursor-pointer ${
            statusFilter === "disabled"
              ? "bg-red-50 dark:bg-red-500/15 border-red-300 dark:border-red-500/40"
              : "bg-white dark:bg-[#161B22] border-slate-200/80 dark:border-[#272E3A]"
          }`}
        >
          <div className="flex items-center justify-between mb-1.5">
            <span className="text-xs font-semibold uppercase tracking-wider text-slate-500 dark:text-slate-400">
              Disabled Accounts
            </span>
            <ShieldAlert className="w-5 h-5 text-red-600 dark:text-red-400" />
          </div>
          <p className="text-2xl sm:text-3xl font-extrabold text-red-600 dark:text-red-400">
            {disabledUserCount}
          </p>
        </div>
      </div>

      {/* Search & Status Filters */}
      <div className="flex flex-col md:flex-row gap-3 items-stretch md:items-center justify-between">
        <div className="relative flex-1">
          <Search className="absolute left-3.5 top-1/2 -translate-y-1/2 w-4 h-4 text-slate-400" />
          <input
            type="text"
            value={searchQuery}
            onChange={(e) => setSearchQuery(e.target.value)}
            spellCheck="false"
            autoCorrect="off"
            autoComplete="off"
            placeholder="Search by UID, Name, Email, or Phone..."
            className="w-full pl-10 pr-4 py-2.5 bg-white dark:bg-[#161B22] border border-slate-200 dark:border-[#272E3A] rounded-xl text-sm text-slate-900 dark:text-slate-100 placeholder:text-slate-400 focus:outline-none focus:ring-2 focus:ring-blue-500"
          />
        </div>

        <div className="flex items-center bg-slate-100 dark:bg-[#161B22] p-1 rounded-xl border border-slate-200 dark:border-[#272E3A] overflow-x-auto">
          <button
            onClick={() => setStatusFilter("all")}
            className={`px-3 py-1.5 rounded-lg text-xs font-semibold transition whitespace-nowrap ${
              statusFilter === "all"
                ? "bg-blue-600 text-white"
                : "text-slate-600 dark:text-slate-300"
            }`}
          >
            All ({totalUserCount})
          </button>
          <button
            onClick={() => setStatusFilter("active")}
            className={`px-3 py-1.5 rounded-lg text-xs font-semibold transition whitespace-nowrap ${
              statusFilter === "active"
                ? "bg-emerald-700 text-white"
                : "text-slate-600 dark:text-slate-300"
            }`}
          >
            Active ({activeUserCount})
          </button>
          <button
            onClick={() => setStatusFilter("disabled")}
            className={`px-3 py-1.5 rounded-lg text-xs font-semibold transition whitespace-nowrap ${
              statusFilter === "disabled"
                ? "bg-red-600 text-white"
                : "text-slate-600 dark:text-slate-300"
            }`}
          >
            Disabled ({disabledUserCount})
          </button>
        </div>
      </div>

      {/* Mobile Cards (< md) */}
      <div className="md:hidden space-y-3">
        {filteredUsers.map((user) => {
          const isUserDisabled = (user.status || "active") === "disabled";
          const isRoot =
            user.email?.toLowerCase().trim() === "egdmadhankumar@gmail.com";
          return (
            <div
              key={user.id}
              className="bg-white dark:bg-[#161B22] border border-slate-200/80 dark:border-[#272E3A] rounded-2xl p-4 shadow-xs space-y-3"
            >
              <div className="flex items-start justify-between gap-2">
                <div className="flex items-center gap-3 min-w-0">
                  <div
                    className={`w-10 h-10 rounded-full flex items-center justify-center shrink-0 font-bold text-sm ${
                      isUserDisabled
                        ? "bg-red-50 dark:bg-red-500/15 text-red-600 dark:text-red-400"
                        : "bg-blue-50 dark:bg-blue-500/15 text-blue-600 dark:text-blue-400"
                    }`}
                  >
                    {(user.displayName || user.email || "?")[0]?.toUpperCase()}
                  </div>
                  <div className="min-w-0">
                    <p className="text-sm font-bold text-slate-900 dark:text-slate-100 truncate">
                      {user.displayName || "No Name"}
                    </p>
                    <p className="text-xs text-slate-500 dark:text-slate-400 truncate">
                      {user.email}
                    </p>
                  </div>
                </div>
                <span
                  className={`px-2 py-0.5 rounded-full text-[10px] font-semibold shrink-0 ${
                    isUserDisabled
                      ? "bg-red-50 dark:bg-red-500/15 text-red-600 dark:text-red-400"
                      : "bg-emerald-50 dark:bg-emerald-500/15 text-emerald-700 dark:text-emerald-400"
                  }`}
                >
                  {isUserDisabled ? "Disabled" : "Active"}
                </span>
              </div>

              <div className="flex items-center justify-between text-xs bg-slate-50 dark:bg-[#1E2530] px-3 py-2 rounded-xl">
                <span className="font-mono text-slate-500 dark:text-slate-400 truncate mr-2">
                  ID: {user.id}
                </span>
                <button
                  onClick={(e) => handleCopyId(user.id, e)}
                  className="text-blue-600 dark:text-blue-400 shrink-0"
                >
                  {copiedId === user.id ? (
                    <Check className="w-3.5 h-3.5 text-emerald-600" />
                  ) : (
                    <Copy className="w-3.5 h-3.5" />
                  )}
                </button>
              </div>

              <div className="flex items-center justify-between text-xs text-slate-500 dark:text-slate-400">
                <span>
                  Balance:{" "}
                  <strong className="text-emerald-700 dark:text-emerald-400 font-display">
                    ₹{(user.totalBalance || 0).toLocaleString("en-IN")}
                  </strong>
                </span>
                <span>{user.transactionCount || 0} txns</span>
              </div>

              <div className="flex items-center justify-between gap-2 pt-2 border-t border-slate-100 dark:border-[#272E3A]">
                {!isRoot ? (
                  <button
                    onClick={(e) => handleToggleStatus(user, e)}
                    disabled={togglingId === user.id}
                    className={`flex-1 py-2 rounded-xl text-xs font-semibold border transition ${
                      isUserDisabled
                        ? "bg-emerald-50 dark:bg-emerald-500/15 text-emerald-700 dark:text-emerald-400 border-emerald-200 dark:border-emerald-500/30"
                        : "bg-red-50 dark:bg-red-500/15 text-red-600 dark:text-red-400 border-red-200 dark:border-red-500/30"
                    }`}
                  >
                    {togglingId === user.id
                      ? "Updating..."
                      : isUserDisabled
                      ? "Activate"
                      : "Disable"}
                  </button>
                ) : (
                  <span className="text-xs font-semibold text-blue-600 dark:text-blue-400">
                    Root Admin
                  </span>
                )}
                <button
                  onClick={() => handleViewUser(user.id)}
                  className="px-3 py-2 bg-slate-100 dark:bg-[#1E2530] rounded-xl text-slate-700 dark:text-slate-200 text-xs font-semibold flex items-center gap-1"
                >
                  <Eye className="w-3.5 h-3.5" />
                  Details
                </button>
                <button
                  onClick={() => setDeleteConfirm(user)}
                  className="p-2 bg-red-50 dark:bg-red-500/15 rounded-xl text-red-600 dark:text-red-400"
                >
                  <Trash2 className="w-4 h-4" />
                </button>
              </div>
            </div>
          );
        })}
      </div>

      {/* Desktop Table (md+) */}
      <div className="hidden md:block bg-white dark:bg-[#161B22] border border-slate-200/80 dark:border-[#272E3A] rounded-2xl overflow-hidden shadow-xs">
        <div className="overflow-x-auto">
          <table className="w-full">
            <thead>
              <tr className="border-b border-slate-200 dark:border-[#272E3A] bg-slate-50 dark:bg-[#1E2530]">
                <th className="text-left px-6 py-3.5 text-xs font-semibold text-slate-500 dark:text-slate-400 uppercase tracking-wider">
                  User & ID
                </th>
                <th className="text-center px-4 py-3.5 text-xs font-semibold text-slate-500 dark:text-slate-400 uppercase tracking-wider">
                  Access Mode
                </th>
                <th
                  className="text-left px-5 py-3.5 text-xs font-semibold text-slate-500 dark:text-slate-400 uppercase tracking-wider cursor-pointer"
                  onClick={() => toggleSort("createdAt")}
                >
                  Joined{" "}
                  <SortIcon
                    field="createdAt"
                    sortField={sortField}
                    sortAsc={sortAsc}
                  />
                </th>
                <th
                  className="text-right px-5 py-3.5 text-xs font-semibold text-slate-500 dark:text-slate-400 uppercase tracking-wider cursor-pointer"
                  onClick={() => toggleSort("totalBalance")}
                >
                  Balance{" "}
                  <SortIcon
                    field="totalBalance"
                    sortField={sortField}
                    sortAsc={sortAsc}
                  />
                </th>
                <th
                  className="text-right px-5 py-3.5 text-xs font-semibold text-slate-500 dark:text-slate-400 uppercase tracking-wider cursor-pointer"
                  onClick={() => toggleSort("transactionCount")}
                >
                  Txns{" "}
                  <SortIcon
                    field="transactionCount"
                    sortField={sortField}
                    sortAsc={sortAsc}
                  />
                </th>
                <th className="text-right px-6 py-3.5 text-xs font-semibold text-slate-500 dark:text-slate-400 uppercase tracking-wider">
                  Actions
                </th>
              </tr>
            </thead>
            <tbody className="divide-y divide-slate-100 dark:divide-[#272E3A]">
              {filteredUsers.map((user) => {
                const isUserDisabled = (user.status || "active") === "disabled";
                return (
                  <tr
                    key={user.id}
                    className="hover:bg-slate-50/70 dark:hover:bg-white/[0.02] transition-colors"
                  >
                    <td className="px-6 py-4">
                      <div className="flex items-start space-x-3">
                        <div
                          className={`w-10 h-10 rounded-full flex items-center justify-center shrink-0 mt-0.5 font-bold text-sm ${
                            isUserDisabled
                              ? "bg-red-50 dark:bg-red-500/15 text-red-600 dark:text-red-400"
                              : "bg-blue-50 dark:bg-blue-500/15 text-blue-600 dark:text-blue-400"
                          }`}
                        >
                          {(user.displayName || user.email || "?")[0]?.toUpperCase()}
                        </div>
                        <div className="min-w-0 max-w-xs">
                          <div className="flex items-center gap-2">
                            <p className="text-sm font-semibold text-slate-900 dark:text-slate-100 truncate">
                              {user.displayName || "No Name"}
                            </p>
                            {isUserDisabled && (
                              <span className="text-[10px] px-1.5 py-0.5 rounded bg-red-50 dark:bg-red-500/15 text-red-600 dark:text-red-400 font-semibold">
                                Disabled
                              </span>
                            )}
                          </div>
                          <p className="text-xs text-slate-500 dark:text-slate-400 truncate mt-0.5">
                            {user.email}
                          </p>
                          <div className="flex items-center gap-1.5 mt-1">
                            <span className="text-[11px] font-mono text-slate-400 truncate max-w-[170px]">
                              ID: {user.id}
                            </span>
                            <button
                              onClick={(e) => handleCopyId(user.id, e)}
                              className="p-1 hover:bg-slate-100 dark:hover:bg-white/10 rounded text-slate-400 hover:text-blue-600 transition"
                              title="Copy User ID"
                            >
                              {copiedId === user.id ? (
                                <Check className="w-3 h-3 text-emerald-600" />
                              ) : (
                                <Copy className="w-3 h-3" />
                              )}
                            </button>
                          </div>
                        </div>
                      </div>
                    </td>

                    <td className="px-4 py-4 text-center whitespace-nowrap">
                      {user.email?.toLowerCase().trim() ===
                      "egdmadhankumar@gmail.com" ? (
                        <span className="px-3 py-1 rounded-xl text-xs font-bold bg-blue-50 dark:bg-blue-500/15 text-blue-700 dark:text-blue-400 border border-blue-200 dark:border-blue-500/30 inline-flex items-center gap-1.5">
                          <Shield className="w-3.5 h-3.5" />
                          Root Admin
                        </span>
                      ) : (
                        <div className="inline-flex flex-col items-center gap-1.5">
                          <span
                            className={`px-2.5 py-0.5 rounded-full text-xs font-semibold flex items-center gap-1 ${
                              isUserDisabled
                                ? "bg-red-50 dark:bg-red-500/15 text-red-600 dark:text-red-400"
                                : "bg-emerald-50 dark:bg-emerald-500/15 text-emerald-700 dark:text-emerald-400"
                            }`}
                          >
                            {isUserDisabled ? (
                              <UserX className="w-3 h-3" />
                            ) : (
                              <UserCheck className="w-3 h-3" />
                            )}
                            {isUserDisabled ? "Disabled" : "Active"}
                          </span>

                          <button
                            onClick={(e) => handleToggleStatus(user, e)}
                            disabled={togglingId === user.id}
                            className={`px-3 py-1 rounded-lg text-xs font-semibold transition border ${
                              isUserDisabled
                                ? "bg-emerald-50 dark:bg-emerald-500/15 text-emerald-700 dark:text-emerald-400 border-emerald-200 dark:border-emerald-500/30"
                                : "bg-red-50 dark:bg-red-500/15 text-red-600 dark:text-red-400 border-red-200 dark:border-red-500/30"
                            } disabled:opacity-50`}
                          >
                            {togglingId === user.id
                              ? "Updating..."
                              : isUserDisabled
                              ? "Activate"
                              : "Disable"}
                          </button>
                        </div>
                      )}
                    </td>

                    <td className="px-5 py-4 text-sm text-slate-500 dark:text-slate-400 whitespace-nowrap">
                      {formatDate(user.createdAt)}
                    </td>

                    <td className="px-5 py-4 text-right whitespace-nowrap">
                      <span className="text-sm font-bold font-display tabular-nums text-emerald-700 dark:text-emerald-400">
                        ₹
                        {(user.totalBalance || 0).toLocaleString("en-IN", {
                          minimumFractionDigits: 2,
                        })}
                      </span>
                    </td>

                    <td className="px-5 py-4 text-right whitespace-nowrap text-sm text-slate-700 dark:text-slate-300">
                      {user.transactionCount || 0}
                    </td>

                    <td className="px-6 py-4 text-right whitespace-nowrap">
                      <div className="flex items-center justify-end space-x-1.5">
                        <button
                          onClick={() => handleViewUser(user.id)}
                          className="p-2 hover:bg-blue-50 dark:hover:bg-blue-500/10 rounded-lg text-slate-500 hover:text-blue-600 transition"
                          title="View User Details"
                        >
                          <Eye className="w-4 h-4" />
                        </button>
                        <button
                          onClick={() => setDeleteConfirm(user)}
                          className="p-2 hover:bg-red-50 dark:hover:bg-red-500/10 rounded-lg text-slate-500 hover:text-red-600 transition"
                          title="Delete User"
                        >
                          <Trash2 className="w-4 h-4" />
                        </button>
                      </div>
                    </td>
                  </tr>
                );
              })}
            </tbody>
          </table>
        </div>

        {filteredUsers.length === 0 && (
          <div className="text-center py-14 text-slate-400">
            <Users className="w-12 h-12 mx-auto mb-2 opacity-40" />
            <p className="font-medium text-slate-600 dark:text-slate-300">
              {searchQuery ? "No user IDs match your search" : "No users found"}
            </p>
          </div>
        )}
      </div>

      {/* User Detail Modal */}
      <AnimatePresence>
        {selectedUser && (
          <motion.div
            initial={{ opacity: 0 }}
            animate={{ opacity: 1 }}
            exit={{ opacity: 0 }}
            className="fixed inset-0 bg-black/60 backdrop-blur-xs z-50 flex items-end sm:items-center justify-center p-0 sm:p-4"
            onClick={() => setSelectedUser(null)}
          >
            <motion.div
              initial={{ scale: 0.96, opacity: 0, y: 16 }}
              animate={{ scale: 1, opacity: 1, y: 0 }}
              exit={{ scale: 0.96, opacity: 0, y: 16 }}
              className="bg-white dark:bg-[#161B22] border border-slate-200 dark:border-[#272E3A] rounded-t-3xl sm:rounded-3xl w-full max-w-2xl max-h-[90vh] overflow-y-auto shadow-2xl"
              onClick={(e) => e.stopPropagation()}
            >
              {detailLoading ? (
                <div className="flex items-center justify-center p-12">
                  <Loader className="w-8 h-8 text-blue-600 dark:text-blue-400 animate-spin" />
                </div>
              ) : (
                <>
                  <div className="p-5 sm:p-6 border-b border-slate-100 dark:border-[#272E3A] flex items-start justify-between gap-2">
                    <div className="min-w-0">
                      <div className="flex flex-wrap items-center gap-2">
                        <h2 className="text-xl font-bold text-slate-900 dark:text-slate-100 truncate">
                          {selectedUser.displayName || "User Details"}
                        </h2>
                        <span
                          className={`px-2 py-0.5 text-xs rounded-full font-semibold ${
                            selectedUser.status === "disabled"
                              ? "bg-red-50 dark:bg-red-500/15 text-red-600 dark:text-red-400"
                              : "bg-emerald-50 dark:bg-emerald-500/15 text-emerald-700 dark:text-emerald-400"
                          }`}
                        >
                          {selectedUser.status === "disabled"
                            ? "Disabled"
                            : "Active"}
                        </span>
                      </div>
                      <div className="flex items-center gap-2 mt-1.5">
                        <span className="text-xs font-mono text-blue-700 dark:text-blue-300 bg-blue-50 dark:bg-blue-500/15 px-2.5 py-1 rounded-lg truncate max-w-[230px] sm:max-w-none">
                          UID: {selectedUser.id}
                        </span>
                        <button
                          onClick={(e) => handleCopyId(selectedUser.id, e)}
                          className="p-1 hover:bg-slate-100 dark:hover:bg-white/10 rounded text-slate-400"
                        >
                          <Copy className="w-3.5 h-3.5" />
                        </button>
                      </div>
                    </div>
                    <button
                      onClick={() => setSelectedUser(null)}
                      className="p-2 text-slate-400 hover:text-slate-600 dark:hover:text-slate-200 rounded-lg shrink-0"
                    >
                      <X className="w-5 h-5" />
                    </button>
                  </div>

                  {selectedUser.email?.toLowerCase().trim() !==
                    "egdmadhankumar@gmail.com" && (
                    <div className="px-5 sm:px-6 py-3 bg-slate-50 dark:bg-[#1E2530] border-b border-slate-100 dark:border-[#272E3A] flex flex-wrap items-center justify-between gap-2">
                      <span className="text-xs text-slate-500 dark:text-slate-400 font-medium">
                        Access Control Mode
                      </span>
                      <button
                        onClick={(e) => handleToggleStatus(selectedUser, e)}
                        className={`px-3 py-1.5 rounded-xl text-xs font-semibold transition border ${
                          selectedUser.status === "disabled"
                            ? "bg-emerald-50 dark:bg-emerald-500/15 text-emerald-700 dark:text-emerald-400 border-emerald-200 dark:border-emerald-500/30"
                            : "bg-red-50 dark:bg-red-500/15 text-red-600 dark:text-red-400 border-red-200 dark:border-red-500/30"
                        }`}
                      >
                        {selectedUser.status === "disabled"
                          ? "Switch to Active"
                          : "Switch to Disabled"}
                      </button>
                    </div>
                  )}

                  <div className="p-5 sm:p-6 space-y-5">
                    <div className="grid grid-cols-1 sm:grid-cols-2 gap-3">
                      <div className="bg-slate-50 dark:bg-[#1E2530] rounded-xl p-3.5 flex items-center space-x-3">
                        <Mail className="w-4 h-4 text-blue-600 dark:text-blue-400 shrink-0" />
                        <div className="min-w-0">
                          <p className="text-[11px] text-slate-400">Email</p>
                          <p className="text-sm text-slate-900 dark:text-slate-100 truncate">
                            {selectedUser.email || "N/A"}
                          </p>
                        </div>
                      </div>
                      <div className="bg-slate-50 dark:bg-[#1E2530] rounded-xl p-3.5 flex items-center space-x-3">
                        <Phone className="w-4 h-4 text-teal-600 dark:text-teal-400 shrink-0" />
                        <div>
                          <p className="text-[11px] text-slate-400">Phone</p>
                          <p className="text-sm text-slate-900 dark:text-slate-100">
                            {selectedUser.phone || "Not set"}
                          </p>
                        </div>
                      </div>
                      <div className="bg-slate-50 dark:bg-[#1E2530] rounded-xl p-3.5 flex items-center space-x-3">
                        <Calendar className="w-4 h-4 text-amber-600 dark:text-amber-400 shrink-0" />
                        <div>
                          <p className="text-[11px] text-slate-400">Joined</p>
                          <p className="text-sm text-slate-900 dark:text-slate-100">
                            {formatDate(selectedUser.createdAt)}
                          </p>
                        </div>
                      </div>
                      <div className="bg-slate-50 dark:bg-[#1E2530] rounded-xl p-3.5 flex items-center space-x-3">
                        <Wallet className="w-4 h-4 text-emerald-700 dark:text-emerald-400 shrink-0" />
                        <div>
                          <p className="text-[11px] text-slate-400">Currency</p>
                          <p className="text-sm text-slate-900 dark:text-slate-100">
                            {selectedUser.currency || "INR"} (
                            {selectedUser.currencySymbol || "₹"})
                          </p>
                        </div>
                      </div>
                    </div>

                    <div>
                      <h3 className="text-sm font-bold text-slate-800 dark:text-slate-200 mb-2.5 flex items-center space-x-2">
                        <Wallet className="w-4 h-4 text-blue-600 dark:text-blue-400" />
                        <span>
                          Accounts ({selectedUser.accounts?.length || 0})
                        </span>
                      </h3>
                      <div className="space-y-2">
                        {selectedUser.accounts?.map((acc) => (
                          <div
                            key={acc.id}
                            className="flex items-center justify-between bg-slate-50 dark:bg-[#1E2530] rounded-xl p-3"
                          >
                            <div>
                              <p className="text-sm font-semibold text-slate-900 dark:text-slate-100">
                                {acc.name}
                              </p>
                              <p className="text-xs text-slate-400 capitalize">
                                {acc.type}
                              </p>
                            </div>
                            <p className="text-sm font-bold font-display tabular-nums text-emerald-700 dark:text-emerald-400">
                              ₹
                              {(acc.balance || 0).toLocaleString("en-IN", {
                                minimumFractionDigits: 2,
                              })}
                            </p>
                          </div>
                        ))}
                      </div>
                    </div>

                    <div>
                      <h3 className="text-sm font-bold text-slate-800 dark:text-slate-200 mb-2.5 flex items-center space-x-2">
                        <ArrowUpDown className="w-4 h-4 text-blue-600 dark:text-blue-400" />
                        <span>
                          Recent Transactions (
                          {selectedUser.transactions?.length || 0})
                        </span>
                      </h3>
                      <div className="space-y-2 max-h-56 overflow-y-auto">
                        {selectedUser.transactions?.slice(0, 10).map((tx) => (
                          <div
                            key={tx.id}
                            className="flex items-center justify-between bg-slate-50 dark:bg-[#1E2530] rounded-xl p-3"
                          >
                            <div>
                              <p className="text-sm font-medium text-slate-900 dark:text-slate-100">
                                {tx.category || tx.type}
                              </p>
                              <p className="text-xs text-slate-400">
                                {tx.date
                                  ? new Date(tx.date).toLocaleDateString("en-IN")
                                  : "N/A"}
                              </p>
                            </div>
                            <p
                              className={`text-sm font-bold font-display tabular-nums ${
                                tx.type === "income"
                                  ? "text-emerald-700 dark:text-emerald-400"
                                  : tx.type === "expense"
                                  ? "text-red-600 dark:text-red-400"
                                  : "text-teal-700 dark:text-teal-400"
                              }`}
                            >
                              {tx.type === "income"
                                ? "+"
                                : tx.type === "expense"
                                ? "−"
                                : ""}
                              ₹
                              {(tx.amount || 0).toLocaleString("en-IN", {
                                minimumFractionDigits: 2,
                              })}
                            </p>
                          </div>
                        ))}
                      </div>
                    </div>
                  </div>
                </>
              )}
            </motion.div>
          </motion.div>
        )}
      </AnimatePresence>

      {/* Delete User Typed Confirmation */}
      <AnimatePresence>
        {deleteConfirm && (
          <motion.div
            initial={{ opacity: 0 }}
            animate={{ opacity: 1 }}
            exit={{ opacity: 0 }}
            className="fixed inset-0 bg-black/60 backdrop-blur-xs z-50 flex items-center justify-center p-4"
            onClick={() => {
              setDeleteConfirm(null);
              setDeleteText("");
            }}
          >
            <motion.div
              initial={{ scale: 0.94, opacity: 0 }}
              animate={{ scale: 1, opacity: 1 }}
              exit={{ scale: 0.94, opacity: 0 }}
              className="bg-white dark:bg-[#161B22] border border-red-200 dark:border-red-500/30 rounded-2xl w-full max-w-md p-6 shadow-2xl"
              onClick={(e) => e.stopPropagation()}
            >
              <div className="flex items-center space-x-3 mb-4">
                <div className="w-11 h-11 bg-red-50 dark:bg-red-500/15 rounded-xl flex items-center justify-center">
                  <AlertTriangle className="w-5 h-5 text-red-600 dark:text-red-400" />
                </div>
                <div>
                  <h3 className="text-lg font-bold text-slate-900 dark:text-slate-100">
                    Delete User
                  </h3>
                  <p className="text-xs text-slate-500 dark:text-slate-400">
                    This action is irreversible
                  </p>
                </div>
              </div>

              <p className="text-sm text-slate-600 dark:text-slate-300 mb-4">
                Permanently delete{" "}
                <strong className="text-slate-900 dark:text-slate-100">
                  {deleteConfirm.displayName || deleteConfirm.email}
                </strong>{" "}
                and all associated data?
              </p>

              <p className="text-xs text-slate-500 dark:text-slate-400 mb-2">
                Type{" "}
                <span className="font-mono text-red-600 dark:text-red-400 font-bold">
                  DELETE
                </span>{" "}
                to confirm:
              </p>
              <input
                type="text"
                value={deleteText}
                onChange={(e) => setDeleteText(e.target.value)}
                className="w-full px-3.5 py-2.5 bg-slate-50 dark:bg-[#1E2530] border border-slate-200 dark:border-[#333D4D] rounded-xl text-sm text-slate-900 dark:text-slate-100 mb-4 font-mono"
                placeholder="DELETE"
              />

              <div className="flex space-x-3">
                <button
                  onClick={() => {
                    setDeleteConfirm(null);
                    setDeleteText("");
                  }}
                  className="flex-1 py-2.5 bg-slate-100 dark:bg-[#1E2530] rounded-xl text-slate-700 dark:text-slate-200 text-sm font-semibold"
                >
                  Cancel
                </button>
                <button
                  onClick={() => handleDeleteUser(deleteConfirm.id)}
                  disabled={deleteText !== "DELETE"}
                  className="flex-1 py-2.5 bg-red-600 text-white rounded-xl hover:bg-red-700 transition disabled:opacity-30 text-sm font-semibold"
                >
                  Delete Forever
                </button>
              </div>
            </motion.div>
          </motion.div>
        )}
      </AnimatePresence>
    </div>
  );
};

export default AdminUsers;
