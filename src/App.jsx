import { lazy, Suspense, useEffect } from "react";
import {
  BrowserRouter as Router,
  Routes,
  Route,
  Navigate,
} from "react-router-dom";
import { useAuth } from "./contexts/AuthContext";
import { useTheme } from "./contexts/ThemeContext";
import { AdminProvider, useAdmin } from "./contexts/AdminContext";
import { Toaster } from "react-hot-toast";

// ─── Lazy-loaded navigation & user pages (keep entry bundle slim) ──
const Login = lazy(() => import("./pages/Login"));
const Navigation = lazy(() => import("./components/Navigation"));
const Dashboard = lazy(() => import("./pages/Dashboard"));
const Transactions = lazy(() => import("./pages/Transactions"));
const Accounts = lazy(() => import("./pages/Accounts"));
const Onboarding = lazy(() => import("./pages/Onboarding"));

// ─── Lazy-loaded admin pages ───────────────────────────────────
const AdminLogin = lazy(() => import("./pages/admin/AdminLogin"));
const AdminLayout = lazy(() => import("./pages/admin/AdminLayout"));
const AdminDashboard = lazy(() => import("./pages/admin/AdminDashboard"));
const AdminUsers = lazy(() => import("./pages/admin/AdminUsers"));
const AdminSettings = lazy(() => import("./pages/admin/AdminSettings"));
const AdminTrash = lazy(() => import("./pages/admin/AdminTrash"));
const AdminApiKeys = lazy(() => import("./pages/admin/AdminApiKeys"));

// ─── Shared loading fallback ───────────────────────────────────
const PageLoader = ({ forceDark = false }) => {
  const { isDark } = useTheme();
  const dark = forceDark || isDark;
  return (
    <div
      className={`min-h-screen flex items-center justify-center ${
        dark ? "bg-[#0D1117]" : "bg-[#F6F7F9]"
      }`}
    >
      <div className="flex flex-col items-center space-y-4">
        <div
          className={`animate-spin rounded-full h-10 w-10 border-[3px] border-transparent ${
            dark ? "border-t-blue-400" : "border-t-blue-600"
          }`}
        />
        <p className={`text-sm ${dark ? "text-slate-400" : "text-slate-500"}`}>
          Loading…
        </p>
      </div>
    </div>
  );
};

const PrivateRoute = ({ children }) => {
  const { currentUser, userProfile, loading } = useAuth();
  const { consumePendingNewAccountDefaults } = useTheme();

  useEffect(() => {
    if (currentUser?.uid) {
      consumePendingNewAccountDefaults();
    }
  }, [currentUser?.uid, consumePendingNewAccountDefaults]);

  if (loading) {
    return <PageLoader />;
  }

  if (!currentUser) {
    return <Navigate to="/login" />;
  }

  // Force onboarding if email is not verified or phone is missing
  if (currentUser && (!currentUser.emailVerified || !userProfile?.phone)) {
    return <Navigate to="/onboarding" />;
  }

  return children;
};

const AdminRoute = ({ children }) => {
  const { isAuthenticated, isLoading } = useAdmin();

  if (isLoading) {
    return <PageLoader />;
  }

  if (!isAuthenticated) {
    return (
      <Suspense fallback={<PageLoader />}>
        <AdminLogin />
      </Suspense>
    );
  }

  return children;
};

function App() {
  const { currentUser, loading, userProfile } = useAuth();
  const { isDark } = useTheme();

  if (loading) {
    return <PageLoader />;
  }

  return (
    <Router>
      <Toaster
        position="top-right"
        toastOptions={{
          duration: 4000,
          style: {
            background: isDark ? "#1E2530" : "#111827",
            color: "#F3F4F6",
            border: isDark ? "1px solid #272E3A" : "none",
            borderRadius: "12px",
          },
          success: {
            duration: 3000,
            iconTheme: {
              primary: "#10B981",
              secondary: "#fff",
            },
          },
          error: {
            duration: 4000,
            iconTheme: {
              primary: "#EF4444",
              secondary: "#fff",
            },
          },
        }}
      />
      <div className="min-h-screen bg-[#F6F7F9] dark:bg-[#0D1117] text-slate-900 dark:text-slate-100 transition-colors">
        <Routes>
          {/* ─── Admin Route Aliases ─── */}
          <Route path="/admin" element={<Navigate to="/in-out-manager" replace />} />
          <Route path="/admin/*" element={<Navigate to="/in-out-manager" replace />} />

          {/* ─── Admin Portal Routes ─── */}
          <Route
            path="/in-out-manager/*"
            element={
              <AdminProvider>
                <AdminRoute>
                  <Suspense fallback={<PageLoader />}>
                    <AdminLayout />
                  </Suspense>
                </AdminRoute>
              </AdminProvider>
            }
          >
            <Route
              index
              element={
                <Suspense fallback={<PageLoader />}>
                  <AdminDashboard />
                </Suspense>
              }
            />
            <Route
              path="users"
              element={
                <Suspense fallback={<PageLoader />}>
                  <AdminUsers />
                </Suspense>
              }
            />
            <Route
              path="settings"
              element={
                <Suspense fallback={<PageLoader />}>
                  <AdminSettings />
                </Suspense>
              }
            />
            <Route
              path="trash"
              element={
                <Suspense fallback={<PageLoader />}>
                  <AdminTrash />
                </Suspense>
              }
            />
            <Route
              path="api-keys"
              element={
                <Suspense fallback={<PageLoader />}>
                  <AdminApiKeys />
                </Suspense>
              }
            />
          </Route>

          {/* ─── User App Routes ─── */}
          <Route
            path="/*"
            element={
              <>
                {currentUser && userProfile?.phone && currentUser.emailVerified && (
                  <Suspense fallback={null}>
                    <Navigation />
                  </Suspense>
                )}
                <Routes>
                  <Route
                    path="/login"
                    element={
                      <Suspense fallback={<PageLoader />}>
                        <Login />
                      </Suspense>
                    }
                  />
                  <Route
                    path="/onboarding"
                    element={
                      <Suspense fallback={<PageLoader />}>
                        <Onboarding />
                      </Suspense>
                    }
                  />
                  <Route
                    path="/dashboard"
                    element={
                      <PrivateRoute>
                        <Suspense fallback={<PageLoader />}>
                          <Dashboard />
                        </Suspense>
                      </PrivateRoute>
                    }
                  />
                  <Route
                    path="/transactions"
                    element={
                      <PrivateRoute>
                        <Suspense fallback={<PageLoader />}>
                          <Transactions />
                        </Suspense>
                      </PrivateRoute>
                    }
                  />
                  <Route
                    path="/accounts"
                    element={
                      <PrivateRoute>
                        <Suspense fallback={<PageLoader />}>
                          <Accounts />
                        </Suspense>
                      </PrivateRoute>
                    }
                  />
                  <Route path="/" element={<Navigate to="/dashboard" replace />} />
                  <Route path="*" element={<Navigate to="/dashboard" replace />} />
                </Routes>
              </>
            }
          />
        </Routes>
      </div>
    </Router>
  );
}

export default App;
