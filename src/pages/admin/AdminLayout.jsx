import { useState, useRef, useEffect } from "react";
import { Link, useLocation, useNavigate, Outlet } from "react-router-dom";
import { useAdmin } from "../../contexts/AdminContext";
import { useTheme } from "../../contexts/ThemeContext";
import { motion, AnimatePresence } from "framer-motion";
import {
  LayoutDashboard,
  Users,
  Settings,
  Trash2,
  Key,
  LogOut,
  Shield,
  Menu,
  X,
  ChevronRight,
  Sun,
  Moon,
  Monitor,
} from "lucide-react";
import ConfirmModal from "../../components/ConfirmModal";

const AdminLayout = () => {
  const { logout } = useAdmin();
  const { themeMode, setThemeMode } = useTheme();
  const location = useLocation();
  const navigate = useNavigate();
  const [isSidebarOpen, setIsSidebarOpen] = useState(false);
  const [showLogoutConfirm, setShowLogoutConfirm] = useState(false);
  const sidebarRef = useRef(null);

  const navItems = [
    {
      path: "/in-out-manager",
      label: "Dashboard",
      icon: LayoutDashboard,
      exact: true,
    },
    { path: "/in-out-manager/users", label: "Users", icon: Users },
    { path: "/in-out-manager/settings", label: "Settings", icon: Settings },
    { path: "/in-out-manager/trash", label: "Trash Bin", icon: Trash2 },
    { path: "/in-out-manager/api-keys", label: "API Keys", icon: Key },
  ];

  const isActive = (item) => {
    if (item.exact) return location.pathname === item.path;
    return location.pathname.startsWith(item.path);
  };

  useEffect(() => {
    const handleClickOutside = (event) => {
      if (sidebarRef.current && !sidebarRef.current.contains(event.target)) {
        setIsSidebarOpen(false);
      }
    };
    document.addEventListener("mousedown", handleClickOutside);
    return () => document.removeEventListener("mousedown", handleClickOutside);
  }, []);

  const cycleTheme = () => {
    const next =
      themeMode === "system"
        ? "light"
        : themeMode === "light"
        ? "dark"
        : "system";
    setThemeMode(next);
  };

  const ThemeIcon =
    themeMode === "light" ? Sun : themeMode === "dark" ? Moon : Monitor;

  const handleLogout = () => {
    logout();
    navigate("/in-out-manager");
  };

  return (
    <div className="min-h-screen bg-[#F6F7F9] dark:bg-[#0D1117] text-slate-900 dark:text-slate-100 flex overflow-x-hidden transition-colors">
      {/* Mobile overlay */}
      <AnimatePresence>
        {isSidebarOpen && (
          <motion.div
            initial={{ opacity: 0 }}
            animate={{ opacity: 1 }}
            exit={{ opacity: 0 }}
            className="fixed inset-0 bg-black/60 backdrop-blur-xs z-40 lg:hidden"
            onClick={() => setIsSidebarOpen(false)}
          />
        )}
      </AnimatePresence>

      {/* Responsive Sidebar */}
      <aside
        ref={sidebarRef}
        className={`fixed lg:sticky top-0 left-0 h-screen w-72 max-w-[85vw] bg-white dark:bg-[#131820] border-r border-slate-200 dark:border-[#272E3A] z-50 flex flex-col transition-transform duration-300 ease-out shrink-0 ${
          isSidebarOpen ? "translate-x-0" : "-translate-x-full lg:translate-x-0"
        }`}
      >
        <div className="p-5 sm:p-6 border-b border-slate-100 dark:border-[#272E3A] flex items-center justify-between">
          <div className="flex items-center space-x-3">
            <div className="w-10 h-10 bg-blue-600 rounded-xl flex items-center justify-center shadow-sm shadow-blue-600/20">
              <Shield className="w-5 h-5 text-white" />
            </div>
            <div>
              <h1 className="text-lg font-bold text-slate-900 dark:text-slate-100 leading-tight">
                Admin Panel
              </h1>
              <p className="text-[11px] text-slate-500 dark:text-slate-400 font-mono">
                IN & OUT Manager
              </p>
            </div>
          </div>
          <button
            type="button"
            onClick={() => setIsSidebarOpen(false)}
            className="lg:hidden p-1.5 text-slate-400 hover:text-slate-700 dark:hover:text-slate-200 rounded-lg"
            aria-label="Close sidebar"
          >
            <X className="w-5 h-5" />
          </button>
        </div>

        <nav className="flex-1 p-4 space-y-1.5 overflow-y-auto">
          {navItems.map((item) => {
            const Icon = item.icon;
            const active = isActive(item);
            return (
              <Link
                key={item.path}
                to={item.path}
                onClick={() => setIsSidebarOpen(false)}
              >
                <div
                  className={`flex items-center space-x-3 px-4 py-3 rounded-xl transition-all duration-150 group ${
                    active
                      ? "bg-blue-50 dark:bg-blue-500/15 text-blue-700 dark:text-blue-400 border border-blue-200 dark:border-blue-500/30 font-semibold"
                      : "text-slate-600 dark:text-slate-400 hover:text-slate-900 dark:hover:text-slate-100 hover:bg-slate-100 dark:hover:bg-white/5"
                  }`}
                >
                  <Icon
                    className={`w-5 h-5 ${
                      active
                        ? "text-blue-600 dark:text-blue-400"
                        : "text-slate-400 group-hover:text-slate-600 dark:group-hover:text-slate-300"
                    }`}
                  />
                  <span className="text-sm">{item.label}</span>
                  {active && <ChevronRight className="w-4 h-4 ml-auto" />}
                </div>
              </Link>
            );
          })}
        </nav>

        <div className="p-4 border-t border-slate-100 dark:border-[#272E3A] space-y-1.5">
          <Link
            to="/dashboard"
            className="flex items-center space-x-3 px-4 py-2.5 rounded-xl text-slate-600 dark:text-slate-300 hover:bg-slate-100 dark:hover:bg-white/5 transition text-sm font-medium"
          >
            <LayoutDashboard className="w-4 h-4 text-slate-400" />
            <span>Back to App</span>
          </Link>
          <button
            type="button"
            onClick={() => setShowLogoutConfirm(true)}
            className="w-full flex items-center space-x-3 px-4 py-2.5 rounded-xl text-red-600 dark:text-red-400 hover:bg-red-50 dark:hover:bg-red-500/10 transition text-sm font-medium"
          >
            <LogOut className="w-4 h-4" />
            <span>Logout</span>
          </button>
        </div>
      </aside>

      {/* Main Content */}
      <div className="flex-1 flex flex-col min-w-0 min-h-screen">
        <header className="sticky top-0 z-30 bg-white/90 dark:bg-[#0D1117]/90 backdrop-blur-xl border-b border-slate-200 dark:border-[#272E3A]">
          <div className="flex items-center justify-between px-4 sm:px-6 lg:px-8 h-14 sm:h-16 gap-3">
            <div className="flex items-center space-x-3 min-w-0">
              <button
                type="button"
                onClick={() => setIsSidebarOpen(true)}
                className="lg:hidden p-2 text-slate-600 dark:text-slate-300 hover:bg-slate-100 dark:hover:bg-white/5 rounded-xl transition shrink-0"
                aria-label="Open menu"
              >
                <Menu className="w-5 h-5" />
              </button>
              <h2 className="text-base sm:text-lg font-bold text-slate-900 dark:text-slate-100 truncate">
                {navItems.find((item) => isActive(item))?.label || "Admin"}
              </h2>
            </div>

            <div className="flex items-center space-x-2 sm:space-x-3 shrink-0">
              <button
                type="button"
                onClick={cycleTheme}
                className="flex items-center space-x-1.5 px-2.5 py-1.5 rounded-xl bg-slate-100 dark:bg-[#161B22] border border-slate-200 dark:border-[#272E3A] text-slate-700 dark:text-slate-200 hover:bg-slate-200/70 dark:hover:bg-[#1E2530] text-xs font-semibold transition capitalize"
                title="Switch theme (Light / Dark / System)"
              >
                <ThemeIcon className="w-3.5 h-3.5 text-blue-600 dark:text-blue-400" />
                <span className="hidden xs:inline">{themeMode}</span>
              </button>

              <div className="hidden sm:flex items-center space-x-2 px-3 py-1.5 rounded-full bg-emerald-50 dark:bg-emerald-500/10 border border-emerald-200 dark:border-emerald-500/25">
                <div className="w-2 h-2 bg-emerald-500 rounded-full animate-pulse" />
                <span className="text-xs text-emerald-700 dark:text-emerald-400 font-semibold">
                  Online
                </span>
              </div>
            </div>
          </div>
        </header>

        <main className="flex-1 p-4 sm:p-6 lg:p-8 min-w-0">
          <Outlet />
        </main>
      </div>

      <ConfirmModal
        isOpen={showLogoutConfirm}
        onClose={() => setShowLogoutConfirm(false)}
        onConfirm={handleLogout}
        title="Logout Admin Portal?"
        message="You will need to re-authenticate to access administrator tools."
        confirmLabel="Logout"
        tone="primary"
      />
    </div>
  );
};

export default AdminLayout;
