import { useState, useEffect } from "react";
import { useAuth } from "../contexts/AuthContext";
import { useTheme } from "../contexts/ThemeContext";
import { useNavigate } from "react-router-dom";
import { updateDoc, doc } from "firebase/firestore";
import { db } from "../firebase/firebase";
import { motion, AnimatePresence } from "framer-motion";
import {
  Mail,
  RefreshCw,
  Phone,
  User,
  ArrowRight,
  LogOut,
} from "lucide-react";
import toast from "react-hot-toast";

const countryCodes = [
  { code: "+91", label: "India (+91)" },
  { code: "+1", label: "US/Canada (+1)" },
  { code: "+44", label: "UK (+44)" },
  { code: "+61", label: "Australia (+61)" },
  { code: "+81", label: "Japan (+81)" },
  { code: "+49", label: "Germany (+49)" },
  { code: "+33", label: "France (+33)" },
];

const Onboarding = () => {
  const { currentUser, userProfile, logout, setUserProfile } = useAuth();
  const { consumePendingNewAccountDefaults } = useTheme();
  const navigate = useNavigate();

  const [loading, setLoading] = useState(false);
  const [manualStep, setStep] = useState(null);
  const step =
    manualStep ??
    (!currentUser?.emailVerified
      ? 1
      : !userProfile?.phone
      ? 2
      : 3);

  const [countryCode, setCountryCode] = useState("+91");
  const [phoneNumber, setPhoneNumber] = useState("");
  const [displayName, setDisplayName] = useState("");
  const [currency, setCurrency] = useState("INR");

  useEffect(() => {
    consumePendingNewAccountDefaults();
  }, [consumePendingNewAccountDefaults]);

  useEffect(() => {
    if (!currentUser) {
      navigate("/login");
    } else if (
      currentUser.emailVerified &&
      userProfile?.phone &&
      userProfile?.displayName
    ) {
      navigate("/dashboard");
    }
  }, [currentUser, userProfile, navigate]);

  useEffect(() => {
    return () => {
      if (window.recaptchaVerifier) {
        window.recaptchaVerifier.clear();
        window.recaptchaVerifier = null;
      }
    };
  }, []);

  const checkEmailVerified = async () => {
    setLoading(true);
    await currentUser.reload();
    if (currentUser.emailVerified) {
      toast.success("Email verified!");
      setStep(2);
    } else {
      toast.error("Email not yet verified. Please check your inbox.");
    }
    setLoading(false);
  };

  const handleSavePhone = async (e) => {
    e.preventDefault();
    if (phoneNumber.length < 5) {
      toast.error("Please enter a valid phone number");
      return;
    }
    setLoading(true);
    try {
      const fullPhone = countryCode + phoneNumber;
      await updateDoc(doc(db, "users", currentUser.uid), {
        phone: fullPhone,
      });
      setUserProfile((prev) => ({ ...prev, phone: fullPhone }));
      toast.success("Phone number saved!");
      if (!userProfile?.displayName) {
        setStep(3);
      } else {
        consumePendingNewAccountDefaults();
        navigate("/dashboard");
      }
    } catch (err) {
      console.error(err);
      toast.error("Failed to save phone number");
    }
    setLoading(false);
  };

  const handleSaveProfile = async (e) => {
    e.preventDefault();
    if (!displayName.trim()) {
      toast.error("Name is required");
      return;
    }
    setLoading(true);
    try {
      await updateDoc(doc(db, "users", currentUser.uid), {
        displayName: displayName.trim(),
        currency,
      });
      setUserProfile((prev) => ({
        ...prev,
        displayName: displayName.trim(),
        currency,
      }));
      consumePendingNewAccountDefaults();
      toast.success("Profile completed!");
      navigate("/dashboard");
    } catch (err) {
      console.error(err);
      toast.error("Failed to save profile");
    }
    setLoading(false);
  };

  const handleLogout = async () => {
    await logout();
    navigate("/login");
  };

  return (
    <div className="min-h-screen bg-gradient-to-br from-[#0F172A] via-[#1E3A8A] to-[#2563EB] flex items-center justify-center p-4">
      <div className="absolute inset-0 bg-black/15 pointer-events-none" />

      <motion.div
        initial={{ opacity: 0, y: 20 }}
        animate={{ opacity: 1, y: 0 }}
        className="relative w-full max-w-lg bg-white dark:bg-[#161B22] border border-slate-200 dark:border-[#272E3A] rounded-3xl shadow-2xl p-6 sm:p-10 overflow-hidden"
      >
        <div className="flex justify-between items-center mb-6">
          <div>
            <h1 className="text-xl sm:text-2xl font-bold text-slate-900 dark:text-slate-100">
              Setup Account
            </h1>
            <p className="text-xs text-slate-500 dark:text-slate-400 mt-0.5">
              Step {step} of 3
            </p>
          </div>
          <button
            onClick={handleLogout}
            className="p-2 text-slate-400 hover:text-red-500 hover:bg-red-50 dark:hover:bg-red-500/10 rounded-xl transition-colors"
            title="Logout"
          >
            <LogOut className="w-5 h-5" />
          </button>
        </div>

        <div id="recaptcha-container" />

        <AnimatePresence mode="wait">
          {step === 1 && (
            <motion.div
              key="step1"
              initial={{ opacity: 0, x: -20 }}
              animate={{ opacity: 1, x: 0 }}
              exit={{ opacity: 0, x: 20 }}
              className="text-center"
            >
              <div className="w-20 h-20 bg-blue-50 dark:bg-blue-500/15 rounded-full flex items-center justify-center mx-auto mb-6">
                <Mail className="w-10 h-10 text-blue-600 dark:text-blue-400" />
              </div>
              <h2 className="text-xl font-bold text-slate-900 dark:text-slate-100 mb-2">
                Verify your email
              </h2>
              <p className="text-slate-500 dark:text-slate-400 text-sm mb-8 leading-relaxed">
                We've sent a verification link to <br />
                <span className="font-semibold text-slate-900 dark:text-slate-100">
                  {currentUser?.email}
                </span>
                <br />
                Please click the link in the email to continue.
              </p>
              <button
                onClick={checkEmailVerified}
                disabled={loading}
                className="w-full bg-blue-600 hover:bg-blue-700 text-white font-bold py-3.5 px-4 rounded-xl transition-all flex items-center justify-center gap-2 disabled:opacity-50"
              >
                {loading ? (
                  <RefreshCw className="w-5 h-5 animate-spin" />
                ) : (
                  <>
                    I have verified my email
                    <ArrowRight className="w-5 h-5" />
                  </>
                )}
              </button>
            </motion.div>
          )}

          {step === 2 && (
            <motion.form
              key="step2"
              initial={{ opacity: 0, x: -20 }}
              animate={{ opacity: 1, x: 0 }}
              exit={{ opacity: 0, x: 20 }}
              onSubmit={handleSavePhone}
              className="space-y-6"
            >
              <div className="text-center mb-4">
                <div className="w-20 h-20 bg-blue-50 dark:bg-blue-500/15 rounded-full flex items-center justify-center mx-auto mb-4">
                  <Phone className="w-10 h-10 text-blue-600 dark:text-blue-400" />
                </div>
                <h2 className="text-xl font-bold text-slate-900 dark:text-slate-100 mb-1">
                  Add Phone Number
                </h2>
                <p className="text-slate-500 dark:text-slate-400 text-sm">
                  Required for account recovery
                </p>
              </div>

              <div>
                <label className="block text-slate-700 dark:text-slate-300 text-sm font-semibold mb-2">
                  Phone Number
                </label>
                <div className="flex flex-col sm:flex-row gap-2">
                  <select
                    value={countryCode}
                    onChange={(e) => setCountryCode(e.target.value)}
                    className="sm:w-2/5 px-3 py-3 border border-slate-200 dark:border-[#333D4D] rounded-xl focus:outline-none focus:border-blue-500 bg-slate-50 dark:bg-[#1E2530] text-slate-900 dark:text-slate-100 text-sm"
                  >
                    {countryCodes.map((c) => (
                      <option key={c.code} value={c.code}>
                        {c.label}
                      </option>
                    ))}
                  </select>
                  <input
                    type="tel"
                    value={phoneNumber}
                    onChange={(e) => setPhoneNumber(e.target.value)}
                    placeholder="9876543210"
                    className="sm:w-3/5 px-4 py-3 border border-slate-200 dark:border-[#333D4D] bg-slate-50 dark:bg-[#1E2530] text-slate-900 dark:text-slate-100 rounded-xl focus:outline-none focus:border-blue-500 focus:ring-2 focus:ring-blue-500/20 text-sm"
                    required
                  />
                </div>
              </div>

              <button
                type="submit"
                disabled={loading}
                className="w-full bg-blue-600 hover:bg-blue-700 text-white font-bold py-3.5 px-4 rounded-xl transition-all flex items-center justify-center gap-2 disabled:opacity-50"
              >
                {loading ? "Saving..." : "Save & Continue"}
                <ArrowRight className="w-5 h-5" />
              </button>
            </motion.form>
          )}

          {step === 3 && (
            <motion.form
              key="step3"
              initial={{ opacity: 0, x: -20 }}
              animate={{ opacity: 1, x: 0 }}
              exit={{ opacity: 0, x: 20 }}
              onSubmit={handleSaveProfile}
              className="space-y-6"
            >
              <div className="text-center mb-4">
                <div className="w-20 h-20 bg-blue-50 dark:bg-blue-500/15 rounded-full flex items-center justify-center mx-auto mb-4">
                  <User className="w-10 h-10 text-blue-600 dark:text-blue-400" />
                </div>
                <h2 className="text-xl font-bold text-slate-900 dark:text-slate-100 mb-1">
                  Final Touches
                </h2>
                <p className="text-slate-500 dark:text-slate-400 text-sm">
                  Let's personalize your experience
                </p>
              </div>

              <div>
                <label className="block text-slate-700 dark:text-slate-300 text-sm font-semibold mb-2">
                  Display Name
                </label>
                <input
                  type="text"
                  value={displayName}
                  onChange={(e) => setDisplayName(e.target.value)}
                  placeholder="Your name"
                  className="w-full px-4 py-3 border border-slate-200 dark:border-[#333D4D] bg-slate-50 dark:bg-[#1E2530] text-slate-900 dark:text-slate-100 rounded-xl focus:outline-none focus:border-blue-500 focus:ring-2 focus:ring-blue-500/20 text-sm"
                  required
                />
              </div>

              <div>
                <label className="block text-slate-700 dark:text-slate-300 text-sm font-semibold mb-2">
                  Preferred Currency
                </label>
                <select
                  value={currency}
                  onChange={(e) => setCurrency(e.target.value)}
                  className="w-full px-4 py-3 border border-slate-200 dark:border-[#333D4D] bg-slate-50 dark:bg-[#1E2530] text-slate-900 dark:text-slate-100 rounded-xl focus:outline-none focus:border-blue-500 text-sm"
                >
                  <option value="INR">Indian Rupee (₹)</option>
                  <option value="USD">US Dollar ($)</option>
                  <option value="EUR">Euro (€)</option>
                  <option value="GBP">British Pound (£)</option>
                </select>
              </div>

              <button
                type="submit"
                disabled={loading}
                className="w-full bg-blue-600 hover:bg-blue-700 text-white font-bold py-3.5 px-4 rounded-xl transition-all flex items-center justify-center gap-2 disabled:opacity-50"
              >
                {loading ? "Saving..." : "Go to Dashboard"}
                <ArrowRight className="w-5 h-5" />
              </button>
            </motion.form>
          )}
        </AnimatePresence>
      </motion.div>
    </div>
  );
};

export default Onboarding;
