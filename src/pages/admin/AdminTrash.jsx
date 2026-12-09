import { useState, useEffect } from "react";
import {
  getAllTrashItems,
  restoreFromTrash,
  permanentDeleteTrashItem,
  emptyAllTrash,
} from "../../firebase/adminService";
import { motion, AnimatePresence } from "framer-motion";
import {
  Trash2,
  RotateCcw,
  X,
  Search,
  Loader,
  Clock,
  User,
  Wallet,
  ArrowUpDown,
  RefreshCw,
} from "lucide-react";
import toast from "react-hot-toast";
import ConfirmModal from "../../components/ConfirmModal";

const AdminTrash = () => {
  const [trashItems, setTrashItems] = useState([]);
  const [loading, setLoading] = useState(true);
  const [searchQuery, setSearchQuery] = useState("");
  const [filter, setFilter] = useState("all");
  const [emptyConfirm, setEmptyConfirm] = useState(false);
  const [pendingDeleteItem, setPendingDeleteItem] = useState(null);

  const fetchTrash = async () => {
    try {
      const items = await getAllTrashItems();
      setTrashItems(items);
    } catch (error) {
      console.error("Error:", error);
    } finally {
      setLoading(false);
    }
  };

  useEffect(() => {
    const init = async () => {
      await fetchTrash();
    };
    init();
  }, []);

  const handleRestore = async (item) => {
    try {
      await restoreFromTrash(item.userId, item.id);
      toast.success("Item restored successfully!");
      await fetchTrash();
    } catch {
      toast.error("Failed to restore item");
    }
  };

  const handlePermanentDelete = async (item) => {
    if (!item) return;
    try {
      await permanentDeleteTrashItem(item.userId, item.id);
      toast.success("Item permanently deleted");
      await fetchTrash();
    } catch {
      toast.error("Failed to delete item");
    }
  };

  const handleEmptyAll = async () => {
    try {
      await emptyAllTrash();
      toast.success("All trash emptied");
      await fetchTrash();
    } catch {
      toast.error("Failed to empty trash");
    }
  };

  const filteredItems = trashItems.filter((item) => {
    const q = searchQuery.toLowerCase();
    const matchesSearch =
      item.userName?.toLowerCase().includes(q) ||
      item.data?.name?.toLowerCase().includes(q) ||
      item.data?.category?.toLowerCase().includes(q) ||
      item.itemType?.toLowerCase().includes(q);

    if (filter === "all") return matchesSearch;
    return matchesSearch && item.itemType === filter;
  });

  const getTimeRemaining = (expiresAt) => {
    const now = new Date();
    const diff = expiresAt - now;
    if (diff <= 0) return "Expired";
    const days = Math.floor(diff / (1000 * 60 * 60 * 24));
    if (days > 0) return `${days}d remaining`;
    const hours = Math.floor(diff / (1000 * 60 * 60));
    if (hours > 0) return `${hours}h remaining`;
    return "< 1h remaining";
  };

  const getItemIcon = (itemType) => {
    if (itemType === "account") return Wallet;
    if (itemType === "transaction") return ArrowUpDown;
    return Trash2;
  };

  const getItemTitle = (item) => {
    if (item.itemType === "account")
      return item.data?.name || "Unnamed Account";
    if (item.itemType === "transaction") {
      return `${item.data?.type || "Transaction"} - ${item.data?.category || "N/A"}`;
    }
    return "Unknown Item";
  };

  const getItemSubtitle = (item) => {
    if (item.itemType === "account") {
      return `${item.data?.type || ""} • ₹${(item.data?.balance || 0).toLocaleString("en-IN")}`;
    }
    if (item.itemType === "transaction") {
      return `₹${(item.data?.amount || 0).toLocaleString("en-IN")}`;
    }
    return "";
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
      <div className="flex flex-col sm:flex-row sm:items-center sm:justify-between gap-3">
        <div>
          <h1 className="text-2xl sm:text-3xl font-bold text-slate-900 dark:text-slate-100">
            Trash Bin
          </h1>
          <p className="text-slate-500 dark:text-slate-400 mt-0.5 text-xs sm:text-sm">
            {trashItems.length} item{trashItems.length !== 1 ? "s" : ""} in
            trash — auto-deleted after 30 days
          </p>
        </div>
        <div className="flex items-center space-x-2.5 self-start sm:self-auto">
          <button
            onClick={fetchTrash}
            className="p-2.5 bg-white dark:bg-[#161B22] border border-slate-200 dark:border-[#272E3A] rounded-xl text-slate-600 dark:text-slate-300 hover:bg-slate-50 dark:hover:bg-[#1E2530] transition"
            title="Refresh"
          >
            <RefreshCw className="w-4 h-4" />
          </button>
          {trashItems.length > 0 && (
            <button
              onClick={() => setEmptyConfirm(true)}
              className="flex items-center space-x-2 px-4 py-2.5 bg-red-50 dark:bg-red-500/15 border border-red-200 dark:border-red-500/30 rounded-xl text-red-600 dark:text-red-400 hover:bg-red-100 dark:hover:bg-red-500/25 transition text-xs sm:text-sm font-semibold"
            >
              <Trash2 className="w-4 h-4" />
              <span>Empty All</span>
            </button>
          )}
        </div>
      </div>

      {/* Search & Filter */}
      <div className="flex flex-col sm:flex-row gap-3">
        <div className="relative flex-1">
          <Search className="absolute left-3.5 top-1/2 -translate-y-1/2 w-4 h-4 text-slate-400" />
          <input
            type="text"
            value={searchQuery}
            onChange={(e) => setSearchQuery(e.target.value)}
            placeholder="Search trash items..."
            className="w-full pl-10 pr-4 py-2.5 bg-white dark:bg-[#161B22] border border-slate-200 dark:border-[#272E3A] rounded-xl text-sm text-slate-900 dark:text-slate-100 placeholder:text-slate-400 focus:outline-none focus:ring-2 focus:ring-blue-500"
          />
        </div>
        <div className="flex space-x-1.5 overflow-x-auto">
          {["all", "account", "transaction"].map((f) => (
            <button
              key={f}
              onClick={() => setFilter(f)}
              className={`px-3.5 py-2.5 rounded-xl text-xs sm:text-sm font-semibold transition whitespace-nowrap border ${
                filter === f
                  ? "bg-blue-600 text-white border-blue-600 shadow-xs"
                  : "bg-white dark:bg-[#161B22] text-slate-600 dark:text-slate-300 border-slate-200 dark:border-[#272E3A] hover:bg-slate-50 dark:hover:bg-[#1E2530]"
              }`}
            >
              {f === "all"
                ? "All"
                : f.charAt(0).toUpperCase() + f.slice(1) + "s"}
            </button>
          ))}
        </div>
      </div>

      {/* Trash Items */}
      <div className="space-y-3">
        <AnimatePresence mode="popLayout">
          {filteredItems.map((item) => {
            const ItemIcon = getItemIcon(item.itemType);
            const timeRemaining = getTimeRemaining(item.expiresAt);
            const isExpiring =
              item.expiresAt - new Date() < 3 * 24 * 60 * 60 * 1000;

            return (
              <motion.div
                key={item.id + item.userId}
                initial={{ opacity: 0, y: 10 }}
                animate={{ opacity: 1, y: 0 }}
                exit={{ opacity: 0, x: -50 }}
                className="bg-white dark:bg-[#161B22] border border-slate-200/80 dark:border-[#272E3A] rounded-2xl p-4 sm:p-5 shadow-xs transition-all"
              >
                <div className="flex flex-col sm:flex-row sm:items-center justify-between gap-3">
                  <div className="flex items-start sm:items-center space-x-3.5 flex-1 min-w-0">
                    <div
                      className={`w-11 h-11 rounded-xl flex items-center justify-center shrink-0 ${
                        item.itemType === "account"
                          ? "bg-blue-50 dark:bg-blue-500/15"
                          : "bg-amber-50 dark:bg-amber-500/15"
                      }`}
                    >
                      <ItemIcon
                        className={`w-5 h-5 ${
                          item.itemType === "account"
                            ? "text-blue-600 dark:text-blue-400"
                            : "text-amber-600 dark:text-amber-400"
                        }`}
                      />
                    </div>
                    <div className="min-w-0 flex-1">
                      <p className="text-sm font-bold text-slate-900 dark:text-slate-100 truncate">
                        {getItemTitle(item)}
                      </p>
                      <p className="text-xs text-slate-500 dark:text-slate-400 mt-0.5">
                        {getItemSubtitle(item)}
                      </p>
                      <div className="flex flex-wrap items-center gap-x-3 gap-y-1 mt-2">
                        <span className="flex items-center space-x-1 text-xs text-slate-500 dark:text-slate-400">
                          <User className="w-3 h-3" />
                          <span>{item.userName}</span>
                        </span>
                        <span className="flex items-center space-x-1 text-xs text-slate-500 dark:text-slate-400">
                          <Clock className="w-3 h-3" />
                          <span>
                            Deleted{" "}
                            {item.deletedAt?.toLocaleDateString("en-IN", {
                              day: "2-digit",
                              month: "short",
                            })}
                          </span>
                        </span>
                        <span
                          className={`text-[11px] font-semibold px-2 py-0.5 rounded-full ${
                            isExpiring
                              ? "bg-red-50 dark:bg-red-500/15 text-red-600 dark:text-red-400"
                              : "bg-slate-100 dark:bg-[#1E2530] text-slate-600 dark:text-slate-300"
                          }`}
                        >
                          {timeRemaining}
                        </span>
                      </div>
                    </div>
                  </div>

                  <div className="flex items-center space-x-2 self-end sm:self-auto shrink-0">
                    <button
                      onClick={() => handleRestore(item)}
                      className="flex items-center gap-1.5 px-3 py-2 bg-emerald-50 dark:bg-emerald-500/15 border border-emerald-200 dark:border-emerald-500/30 rounded-xl text-emerald-700 dark:text-emerald-400 hover:bg-emerald-100 dark:hover:bg-emerald-500/25 transition text-xs font-semibold"
                      title="Restore"
                    >
                      <RotateCcw className="w-3.5 h-3.5" />
                      <span>Restore</span>
                    </button>
                    <button
                      onClick={() => setPendingDeleteItem(item)}
                      className="p-2 bg-red-50 dark:bg-red-500/15 border border-red-200 dark:border-red-500/30 rounded-xl text-red-600 dark:text-red-400 hover:bg-red-100 dark:hover:bg-red-500/25 transition"
                      title="Delete Permanently"
                    >
                      <X className="w-4 h-4" />
                    </button>
                  </div>
                </div>
              </motion.div>
            );
          })}
        </AnimatePresence>

        {filteredItems.length === 0 && (
          <div className="bg-white dark:bg-[#161B22] border border-slate-200/80 dark:border-[#272E3A] rounded-2xl text-center py-16 px-4">
            <div className="w-16 h-16 mx-auto mb-3 bg-slate-100 dark:bg-[#1E2530] rounded-2xl flex items-center justify-center">
              <Trash2 className="w-8 h-8 text-slate-400" />
            </div>
            <h3 className="text-base font-bold text-slate-700 dark:text-slate-200 mb-1">
              Trash is Empty
            </h3>
            <p className="text-xs text-slate-500 dark:text-slate-400">
              {searchQuery
                ? "No items match your search"
                : "Deleted items will appear here"}
            </p>
          </div>
        )}
      </div>

      <ConfirmModal
        isOpen={Boolean(pendingDeleteItem)}
        onClose={() => setPendingDeleteItem(null)}
        onConfirm={() => handlePermanentDelete(pendingDeleteItem)}
        title="Permanently Delete Item?"
        message={
          pendingDeleteItem
            ? `Permanently delete "${getItemTitle(pendingDeleteItem)}" from trash? This cannot be undone.`
            : ""
        }
        confirmLabel="Delete Forever"
        tone="danger"
      />

      <ConfirmModal
        isOpen={emptyConfirm}
        onClose={() => setEmptyConfirm(false)}
        onConfirm={handleEmptyAll}
        title="Empty All Trash?"
        message={`This will permanently delete all ${trashItems.length} item${
          trashItems.length === 1 ? "" : "s"
        } across all users. This action cannot be undone.`}
        confirmLabel="Empty All"
        tone="danger"
      />
    </div>
  );
};

export default AdminTrash;
