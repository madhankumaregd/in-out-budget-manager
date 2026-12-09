import { useState } from "react";
import { Link, useLocation, useNavigate } from "react-router-dom";
import { useAuth } from "../contexts/AuthContext";
import { motion } from "framer-motion";
import {
  LayoutDashboard,
  History,
  Wallet,
  User,
  Shield,
} from "lucide-react";
import NotificationDropdown from "./NotificationDropdown";

const NAV_ITEMS = [
  { path: "/dashboard", label: "Dashboard", icon: LayoutDashboard },
  { path: "/transactions", label: "Transactions", icon: History },
  { path: "/accounts", label: "Accounts", icon: Wallet },
];

const Navigation = () => {
  const { isAdmin } = useAuth();
  const location = useLocation();
  const navigate = useNavigate();
  const [txClickSeq, setTxClickSeq] = useState(0);

  const handleNavClick = (path) => {
    if (path === "/transactions") {
      const next = txClickSeq + 1;
      setTxClickSeq(next);
      navigate("/transactions", { state: { resetMonthSeq: next } });
    } else {
      navigate(path);
    }
  };

  return (
    <>
      {/* ─── Sticky Top Bar (Desktop full nav + Mobile clean header matching Mobile App) ─── */}
      <nav className="bg-white/95 dark:bg-[#131820]/95 backdrop-blur-md border-b border-slate-200/80 dark:border-[#272E3A] sticky top-0 z-40 transition-colors">
        <div className="max-w-7xl mx-auto px-4 sm:px-6 lg:px-8">
          <div className="flex justify-between items-center h-14 md:h-16">
            <div className="flex items-center space-x-8">
              <motion.button
                type="button"
                whileHover={{ scale: 1.03 }}
                whileTap={{ scale: 0.97 }}
                className="flex items-center space-x-2.5 cursor-pointer"
                onClick={() => navigate("/dashboard")}
              >
                <div className="w-8 h-8 md:w-9 md:h-9 bg-blue-600 rounded-xl flex items-center justify-center shadow-xs">
                  <span className="text-white font-display font-bold text-lg">
                    ₹
                  </span>
                </div>
                <div className="text-left">
                  <h1 className="text-lg md:text-xl font-bold font-display text-slate-900 dark:text-slate-100 tracking-tight leading-none">
                    IN & OUT
                  </h1>
                  <p className="hidden md:block text-[10px] text-slate-500 dark:text-slate-400 font-medium mt-0.5">
                    Personal Budget Manager
                  </p>
                </div>
              </motion.button>

              {/* Desktop Navigation Links */}
              <div className="hidden md:flex items-center space-x-1.5">
                {NAV_ITEMS.map((item) => {
                  const Icon = item.icon;
                  const isActive = location.pathname === item.path;
                  return (
                    <button
                      key={item.path}
                      type="button"
                      onClick={() => handleNavClick(item.path)}
                      className={`flex items-center space-x-2 px-4 py-2 rounded-xl transition-all duration-200 text-sm font-semibold ${
                        isActive
                          ? "bg-blue-600 text-white shadow-xs"
                          : "text-slate-600 dark:text-slate-300 hover:bg-slate-100 dark:hover:bg-white/10"
                      }`}
                    >
                      <Icon className="w-4 h-4" />
                      <span>{item.label}</span>
                    </button>
                  );
                })}

                {isAdmin && (
                  <Link to="/in-out-manager">
                    <div
                      className="flex items-center space-x-1.5 px-3.5 py-2 rounded-xl bg-blue-50 dark:bg-blue-500/15 hover:bg-blue-100 dark:hover:bg-blue-500/25 text-blue-700 dark:text-blue-400 border border-blue-200 dark:border-blue-500/30 text-sm font-semibold transition"
                      title="Open Administrator Portal"
                    >
                      <Shield className="w-4 h-4" />
                      <span>Admin Portal</span>
                    </div>
                  </Link>
                )}
              </div>
            </div>

            <div className="flex items-center space-x-2 md:space-x-3">
              {isAdmin && (
                <Link
                  to="/in-out-manager"
                  className="md:hidden p-2 rounded-xl bg-blue-50 dark:bg-blue-500/15 text-blue-600 dark:text-blue-400 border border-blue-200 dark:border-blue-500/30"
                  title="Admin Portal"
                >
                  <Shield className="w-4 h-4" />
                </Link>
              )}

              <NotificationDropdown />

              <motion.button
                type="button"
                whileHover={{ scale: 1.05 }}
                whileTap={{ scale: 0.95 }}
                onClick={() => navigate("/accounts")}
                title="Accounts & Profile"
                className="w-9 h-9 bg-blue-600 hover:bg-blue-700 rounded-full flex items-center justify-center shadow-xs cursor-pointer transition-colors"
              >
                <User className="w-4 h-4 text-white" />
              </motion.button>
            </div>
          </div>
        </div>
      </nav>

      {/* ─── Mobile Bottom Pill Navigation Bar (mirrors Mobile App SwipeableNavBar) ─── */}
      <div className="md:hidden fixed bottom-0 inset-x-0 z-40 px-3 pb-3 pt-1 pointer-events-none">
        <div className="pointer-events-auto max-w-md mx-auto bg-white/95 dark:bg-[#131820]/95 backdrop-blur-md border border-slate-200/90 dark:border-[#272E3A] rounded-2xl shadow-lg p-1.5 grid grid-cols-3 gap-1">
          {NAV_ITEMS.map((item) => {
            const Icon = item.icon;
            const isActive = location.pathname === item.path;
            return (
              <button
                key={item.path}
                type="button"
                onClick={() => handleNavClick(item.path)}
                className={`relative flex flex-col items-center justify-center py-2 px-1 rounded-xl transition-all ${
                  isActive
                    ? "bg-blue-600/12 dark:bg-blue-500/20 text-blue-600 dark:text-blue-400"
                    : "text-slate-500 dark:text-slate-400 hover:text-slate-800 dark:hover:text-slate-200"
                }`}
              >
                <Icon className="w-5 h-5" />
                <span className="text-[11px] font-semibold mt-0.5 truncate">
                  {item.label}
                </span>
              </button>
            );
          })}
        </div>
      </div>
    </>
  );
};

export default Navigation;
