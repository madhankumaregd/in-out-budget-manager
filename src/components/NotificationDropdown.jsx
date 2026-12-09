import { useState, useRef, useEffect } from "react";
import { motion, AnimatePresence } from "framer-motion";
import {
  Bell,
  CheckCheck,
  Trash2,
  ShieldAlert,
  BarChart2,
  TrendingDown,
  TrendingUp,
  AlertTriangle,
  X,
} from "lucide-react";
import { useAuth } from "../contexts/AuthContext";
import {
  streamNotifications,
  markNotificationAsRead,
  markAllNotificationsAsRead,
  deleteNotification,
  clearAllNotifications,
  requestBrowserNotificationPermission,
} from "../firebase/notificationService";
import { formatDistanceToNow } from "date-fns";
import toast from "react-hot-toast";
import ConfirmModal from "./ConfirmModal";

const NotificationDropdown = () => {
  const { currentUser } = useAuth();
  const [isOpen, setIsOpen] = useState(false);
  const [notifications, setNotifications] = useState([]);
  const [confirmState, setConfirmState] = useState(null);
  const dropdownRef = useRef(null);

  useEffect(() => {
    if (!currentUser?.uid) return;
    const unsubscribe = streamNotifications(currentUser.uid, (items) => {
      setNotifications(items);
    });
    return () => unsubscribe();
  }, [currentUser?.uid]);

  useEffect(() => {
    const handleClickOutside = (e) => {
      if (dropdownRef.current && !dropdownRef.current.contains(e.target)) {
        setIsOpen(false);
      }
    };
    document.addEventListener("mousedown", handleClickOutside);
    return () => document.removeEventListener("mousedown", handleClickOutside);
  }, []);

  const unreadCount = notifications.filter((n) => !n.read).length;

  const handleToggle = () => {
    if (!isOpen) {
      requestBrowserNotificationPermission();
    }
    setIsOpen(!isOpen);
  };

  const getIconForType = (type) => {
    switch (type) {
      case "security_low_balance":
      case "weekly_low_balance":
        return <ShieldAlert className="w-4 h-4 text-red-600 dark:text-red-400" />;
      case "overdraft":
        return <AlertTriangle className="w-4 h-4 text-red-600 dark:text-red-400" />;
      case "daily_summary":
      case "weekly_summary":
        return <BarChart2 className="w-4 h-4 text-blue-600 dark:text-blue-400" />;
      case "high_expense":
        return <TrendingDown className="w-4 h-4 text-red-600 dark:text-red-400" />;
      case "income":
        return <TrendingUp className="w-4 h-4 text-emerald-700 dark:text-emerald-400" />;
      default:
        return <Bell className="w-4 h-4 text-blue-600 dark:text-blue-400" />;
    }
  };

  const formatTime = (date) => {
    try {
      return formatDistanceToNow(new Date(date), { addSuffix: true });
    } catch {
      return "Recently";
    }
  };

  return (
    <>
      <div className="relative" ref={dropdownRef}>
        <motion.button
          whileHover={{ scale: 1.05 }}
          whileTap={{ scale: 0.95 }}
          onClick={handleToggle}
          className="relative p-2 text-slate-600 dark:text-slate-300 hover:text-blue-600 dark:hover:text-blue-400 hover:bg-slate-100 dark:hover:bg-white/10 rounded-xl transition"
          title="Notifications"
        >
          <Bell className="w-5 h-5" />
          {unreadCount > 0 && (
            <span className="absolute top-1 right-1 flex items-center justify-center min-w-[18px] h-[18px] px-1 text-[10px] font-bold text-white bg-red-600 rounded-full ring-2 ring-white dark:ring-[#131820]">
              {unreadCount > 9 ? "9+" : unreadCount}
            </span>
          )}
        </motion.button>

        <AnimatePresence>
          {isOpen && (
            <motion.div
              initial={{ opacity: 0, y: -10, scale: 0.95 }}
              animate={{ opacity: 1, y: 0, scale: 1 }}
              exit={{ opacity: 0, y: -10, scale: 0.95 }}
              transition={{ duration: 0.15 }}
              className="fixed sm:absolute left-4 right-4 sm:left-auto sm:right-0 top-16 sm:top-full sm:mt-2 sm:w-96 bg-white dark:bg-[#161B22] rounded-2xl shadow-2xl py-3 z-50 border border-slate-200 dark:border-[#272E3A] flex flex-col max-h-[75vh]"
            >
              {/* Header */}
              <div className="flex items-center justify-between px-4 pb-3 border-b border-slate-100 dark:border-[#272E3A]">
                <div className="flex items-center gap-2">
                  <span className="font-bold text-slate-900 dark:text-slate-100 text-sm">
                    Notifications
                  </span>
                  {unreadCount > 0 && (
                    <span className="px-2 py-0.5 text-xs font-semibold text-red-600 dark:text-red-400 bg-red-50 dark:bg-red-500/15 rounded-full border border-red-200 dark:border-red-500/30">
                      {unreadCount} new
                    </span>
                  )}
                </div>

                <div className="flex items-center gap-1">
                  {unreadCount > 0 && (
                    <button
                      onClick={() => markAllNotificationsAsRead(currentUser.uid)}
                      className="p-1.5 text-slate-400 hover:text-blue-600 dark:hover:text-blue-400 hover:bg-blue-50 dark:hover:bg-blue-500/10 rounded-lg transition"
                      title="Mark all as read"
                    >
                      <CheckCheck className="w-4 h-4" />
                    </button>
                  )}
                  {notifications.length > 0 && (
                    <button
                      onClick={() =>
                        setConfirmState({
                          title: "Clear All Notifications",
                          message:
                            "Delete all notification history items? This cannot be undone.",
                          confirmLabel: "Clear All",
                          onConfirm: async () => {
                            await clearAllNotifications(currentUser.uid);
                            toast.success("All notifications cleared");
                          },
                        })
                      }
                      className="p-1.5 text-slate-400 hover:text-red-600 dark:hover:text-red-400 hover:bg-red-50 dark:hover:bg-red-500/10 rounded-lg transition"
                      title="Clear all notifications"
                    >
                      <Trash2 className="w-4 h-4" />
                    </button>
                  )}
                  <button
                    onClick={() => setIsOpen(false)}
                    className="p-1.5 text-slate-400 hover:text-slate-600 dark:hover:text-slate-200 hover:bg-slate-100 dark:hover:bg-white/10 rounded-lg transition sm:hidden"
                  >
                    <X className="w-4 h-4" />
                  </button>
                </div>
              </div>

              {/* List */}
              <div className="overflow-y-auto divide-y divide-slate-100 dark:divide-[#272E3A] flex-1 px-1.5">
                {notifications.length === 0 ? (
                  <div className="py-12 text-center text-slate-400">
                    <Bell className="w-8 h-8 mx-auto mb-2 opacity-30" />
                    <p className="text-sm font-semibold text-slate-600 dark:text-slate-300">
                      All caught up!
                    </p>
                    <p className="text-xs text-slate-400 mt-0.5">
                      No notifications right now.
                    </p>
                  </div>
                ) : (
                  notifications.map((n) => (
                    <div
                      key={n.id}
                      onClick={() => {
                        if (!n.read) markNotificationAsRead(currentUser.uid, n.id);
                      }}
                      className={`flex items-start gap-3 p-3 rounded-xl transition cursor-pointer my-1 ${
                        n.read
                          ? "hover:bg-slate-50 dark:hover:bg-white/5 text-slate-600 dark:text-slate-300"
                          : "bg-blue-50/50 dark:bg-blue-500/10 hover:bg-blue-50 dark:hover:bg-blue-500/15 text-slate-900 dark:text-slate-100 border-l-2 border-blue-600 dark:border-blue-400"
                      }`}
                    >
                      <div className="p-2 rounded-xl bg-slate-100 dark:bg-[#1E2530] shrink-0 mt-0.5">
                        {getIconForType(n.type)}
                      </div>

                      <div className="flex-1 min-w-0">
                        <div className="flex items-center justify-between gap-2">
                          <p
                            className={`text-xs truncate ${
                              n.read
                                ? "font-semibold text-slate-700 dark:text-slate-300"
                                : "font-bold text-slate-900 dark:text-slate-100"
                            }`}
                          >
                            {n.title}
                          </p>
                          <span className="text-[10px] text-slate-400 whitespace-nowrap">
                            {formatTime(n.createdAt)}
                          </span>
                        </div>
                        <p className="text-xs text-slate-500 dark:text-slate-400 mt-1 line-clamp-2 leading-relaxed">
                          {n.message}
                        </p>
                      </div>

                      <button
                        onClick={(e) => {
                          e.stopPropagation();
                          setConfirmState({
                            title: "Delete Notification",
                            message: `Remove "${n.title || "this notification"}"?`,
                            confirmLabel: "Delete",
                            onConfirm: async () => {
                              await deleteNotification(currentUser.uid, n.id);
                            },
                          });
                        }}
                        className="p-1 text-slate-400 hover:text-red-600 dark:hover:text-red-400 rounded transition shrink-0"
                        title="Delete"
                      >
                        <X className="w-3.5 h-3.5" />
                      </button>
                    </div>
                  ))
                )}
              </div>
            </motion.div>
          )}
        </AnimatePresence>
      </div>

      <ConfirmModal
        isOpen={Boolean(confirmState)}
        onClose={() => setConfirmState(null)}
        onConfirm={confirmState?.onConfirm || (() => {})}
        title={confirmState?.title}
        message={confirmState?.message}
        confirmLabel={confirmState?.confirmLabel || "Delete"}
        tone="danger"
      />
    </>
  );
};

export default NotificationDropdown;
