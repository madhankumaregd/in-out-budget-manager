import { useState, useEffect } from "react";
import { getDatabaseAnalytics } from "../../firebase/adminService";
import { useTheme } from "../../contexts/ThemeContext";
import { motion, AnimatePresence } from "framer-motion";
import {
  AreaChart,
  Area,
  BarChart,
  Bar,
  PieChart,
  Pie,
  Cell,
  XAxis,
  YAxis,
  CartesianGrid,
  Tooltip,
  ResponsiveContainer,
} from "recharts";
import {
  Database,
  RefreshCw,
  HardDrive,
  Eye,
  Edit3,
  Trash2,
  Calendar,
  Activity,
  Zap,
  Server,
  Layers,
  CheckCircle2,
  TrendingUp,
} from "lucide-react";

const FILTER_OPTIONS = [
  { id: "days", label: "24 Hours" },
  { id: "week", label: "7 Days" },
  { id: "month", label: "30 Days" },
  { id: "custom", label: "Custom" },
];

const AdminDashboard = () => {
  const { isDark } = useTheme();
  const [filter, setFilter] = useState("days");
  const [customStart, setCustomStart] = useState(() => {
    const start = new Date();
    start.setDate(start.getDate() - 7);
    return start.toISOString().split("T")[0];
  });
  const [customEnd, setCustomEnd] = useState(
    () => new Date().toISOString().split("T")[0]
  );
  const [analytics, setAnalytics] = useState(null);
  const [loading, setLoading] = useState(true);
  const [refreshing, setRefreshing] = useState(false);
  const [chartType, setChartType] = useState("area");
  const [lastUpdated, setLastUpdated] = useState(new Date());

  const fetchAnalytics = async (isManualRefresh = false) => {
    if (isManualRefresh) setRefreshing(true);

    try {
      const data = await getDatabaseAnalytics({
        filter,
        customStart: filter === "custom" ? customStart : null,
        customEnd: filter === "custom" ? customEnd : null,
      });
      setAnalytics(data);
      setLastUpdated(new Date());
    } catch (err) {
      console.error("Failed to fetch database analytics:", err);
    } finally {
      setLoading(false);
      setRefreshing(false);
    }
  };

  useEffect(() => {
    const init = async () => {
      await fetchAnalytics();
    };
    init();
  }, [filter]); // eslint-disable-line react-hooks/exhaustive-deps

  const handleApplyCustomRange = () => {
    if (!customStart || !customEnd) return;
    fetchAnalytics(true);
  };

  const customTooltipStyle = {
    backgroundColor: isDark ? "#0D1117" : "#0F172A",
    border: isDark ? "1px solid #272E3A" : "none",
    borderRadius: "12px",
    padding: "10px 14px",
    color: "#F3F4F6",
    fontSize: "12px",
  };

  if (loading && !analytics) {
    return (
      <div className="flex flex-col items-center justify-center h-96 space-y-4">
        <div className="relative">
          <div className="w-12 h-12 rounded-2xl border-2 border-blue-500/20 border-t-blue-600 animate-spin" />
          <Database className="w-6 h-6 text-blue-600 dark:text-blue-400 absolute inset-0 m-auto" />
        </div>
        <p className="text-sm text-slate-500 dark:text-slate-400 text-center">
          Loading database telemetry & storage metrics...
        </p>
      </div>
    );
  }

  const { reads, writes, deletes, storage, timeline, systemHealth } =
    analytics || {};
  const gridStroke = isDark ? "rgba(255,255,255,0.06)" : "#E2E8F0";
  const tickStroke = isDark ? "#94A3B8" : "#64748B";

  return (
    <div className="space-y-6">
      {/* Header & Controls */}
      <div className="flex flex-col lg:flex-row lg:items-center lg:justify-between gap-4 pb-3 border-b border-slate-200 dark:border-[#272E3A]">
        <div className="flex items-center space-x-3">
          <div className="w-10 h-10 bg-blue-50 dark:bg-blue-500/15 rounded-xl border border-blue-200 dark:border-blue-500/30 flex items-center justify-center shrink-0">
            <Database className="w-5 h-5 text-blue-600 dark:text-blue-400" />
          </div>
          <div className="min-w-0">
            <h1 className="text-xl sm:text-3xl font-bold text-slate-900 dark:text-slate-100 tracking-tight truncate">
              Database Observability
            </h1>
            <p className="text-xs sm:text-sm text-slate-500 dark:text-slate-400 mt-0.5">
              Firestore telemetry, quota usage & storage analytics
            </p>
          </div>
        </div>

        <div className="flex flex-wrap items-center gap-2">
          <div className="bg-slate-100 dark:bg-[#161B22] p-1 rounded-xl border border-slate-200 dark:border-[#272E3A] flex flex-wrap items-center gap-1">
            {FILTER_OPTIONS.map((opt) => (
              <button
                key={opt.id}
                onClick={() => setFilter(opt.id)}
                className={`px-2.5 sm:px-3 py-1.5 rounded-lg text-xs font-semibold transition ${
                  filter === opt.id
                    ? "bg-blue-600 text-white shadow-xs"
                    : "text-slate-600 dark:text-slate-300 hover:bg-white/60 dark:hover:bg-white/5"
                }`}
              >
                {opt.label}
              </button>
            ))}
          </div>

          <button
            onClick={() => fetchAnalytics(true)}
            disabled={refreshing}
            className="flex items-center space-x-1.5 px-3 py-2 bg-white dark:bg-[#161B22] border border-slate-200 dark:border-[#272E3A] rounded-xl text-slate-700 dark:text-slate-200 hover:bg-slate-50 dark:hover:bg-[#1E2530] transition text-xs font-semibold"
            title={`Last updated: ${lastUpdated.toLocaleTimeString()}`}
          >
            <RefreshCw
              className={`w-3.5 h-3.5 ${
                refreshing ? "animate-spin text-blue-600 dark:text-blue-400" : ""
              }`}
            />
            <span>Refresh</span>
          </button>
        </div>
      </div>

      {/* Custom Date Range Picker */}
      <AnimatePresence>
        {filter === "custom" && (
          <motion.div
            initial={{ opacity: 0, height: 0 }}
            animate={{ opacity: 1, height: "auto" }}
            exit={{ opacity: 0, height: 0 }}
            className="overflow-hidden"
          >
            <div className="p-4 bg-blue-50 dark:bg-blue-500/10 border border-blue-200 dark:border-blue-500/30 rounded-2xl flex flex-col sm:flex-row sm:flex-wrap sm:items-center gap-3">
              <div className="flex items-center space-x-2 text-blue-700 dark:text-blue-300 text-xs font-semibold">
                <Calendar className="w-4 h-4" />
                <span>Custom Date Window:</span>
              </div>
              <div className="flex flex-wrap items-center gap-2">
                <input
                  type="date"
                  value={customStart}
                  onChange={(e) => setCustomStart(e.target.value)}
                  className="px-3 py-1.5 bg-white dark:bg-[#161B22] border border-slate-200 dark:border-[#333D4D] rounded-lg text-xs text-slate-900 dark:text-slate-100"
                />
                <span className="text-xs text-slate-500">to</span>
                <input
                  type="date"
                  value={customEnd}
                  onChange={(e) => setCustomEnd(e.target.value)}
                  className="px-3 py-1.5 bg-white dark:bg-[#161B22] border border-slate-200 dark:border-[#333D4D] rounded-lg text-xs text-slate-900 dark:text-slate-100"
                />
                <button
                  onClick={handleApplyCustomRange}
                  className="px-3.5 py-1.5 bg-blue-600 hover:bg-blue-700 text-white rounded-lg text-xs font-semibold transition"
                >
                  Apply
                </button>
              </div>
              <span className="text-xs text-slate-500 dark:text-slate-400 sm:ml-auto">
                Window: {analytics?.dateRange?.daysCount || 1} day(s)
              </span>
            </div>
          </motion.div>
        )}
      </AnimatePresence>

      {/* Top 4 Core Metric Cards */}
      <div className="grid grid-cols-1 sm:grid-cols-2 lg:grid-cols-4 gap-4">
        <div className="rounded-2xl bg-white dark:bg-[#161B22] border border-slate-200/80 dark:border-[#272E3A] p-5 shadow-xs">
          <div className="flex items-center justify-between mb-3">
            <span className="text-xs font-semibold uppercase tracking-wider text-blue-600 dark:text-blue-400">
              Document Reads
            </span>
            <div className="w-8 h-8 rounded-lg bg-blue-50 dark:bg-blue-500/15 flex items-center justify-center">
              <Eye className="w-4 h-4 text-blue-600 dark:text-blue-400" />
            </div>
          </div>
          <div className="flex items-baseline space-x-2">
            <span className="text-2xl sm:text-3xl font-extrabold font-display tabular-nums text-slate-900 dark:text-slate-100">
              {(reads?.consumed || 0).toLocaleString()}
            </span>
            <span className="text-xs text-slate-400">
              / {(reads?.available || 0).toLocaleString()}
            </span>
          </div>
          <p className="text-xs text-blue-600 dark:text-blue-400 mt-1 font-mono">
            {reads?.percentage || 0}% of quota consumed
          </p>
          <div className="mt-3.5">
            <div className="h-2 w-full bg-slate-100 dark:bg-[#1E2530] rounded-full overflow-hidden">
              <div
                style={{
                  width: `${Math.min(100, Math.max(reads?.percentage || 0, 1))}%`,
                }}
                className="h-full bg-blue-600 dark:bg-blue-400 rounded-full"
              />
            </div>
            <div className="flex justify-between text-[11px] text-slate-400 mt-1.5">
              <span>Remaining</span>
              <span className="text-slate-700 dark:text-slate-200 font-mono">
                {(reads?.remaining || 0).toLocaleString()}
              </span>
            </div>
          </div>
        </div>

        <div className="rounded-2xl bg-white dark:bg-[#161B22] border border-slate-200/80 dark:border-[#272E3A] p-5 shadow-xs">
          <div className="flex items-center justify-between mb-3">
            <span className="text-xs font-semibold uppercase tracking-wider text-teal-700 dark:text-teal-400">
              Document Writes
            </span>
            <div className="w-8 h-8 rounded-lg bg-teal-50 dark:bg-teal-500/15 flex items-center justify-center">
              <Edit3 className="w-4 h-4 text-teal-700 dark:text-teal-400" />
            </div>
          </div>
          <div className="flex items-baseline space-x-2">
            <span className="text-2xl sm:text-3xl font-extrabold font-display tabular-nums text-slate-900 dark:text-slate-100">
              {(writes?.consumed || 0).toLocaleString()}
            </span>
            <span className="text-xs text-slate-400">
              / {(writes?.available || 0).toLocaleString()}
            </span>
          </div>
          <p className="text-xs text-teal-700 dark:text-teal-400 mt-1 font-mono">
            {writes?.percentage || 0}% of quota consumed
          </p>
          <div className="mt-3.5">
            <div className="h-2 w-full bg-slate-100 dark:bg-[#1E2530] rounded-full overflow-hidden">
              <div
                style={{
                  width: `${Math.min(100, Math.max(writes?.percentage || 0, 1))}%`,
                }}
                className="h-full bg-teal-700 dark:bg-teal-400 rounded-full"
              />
            </div>
            <div className="flex justify-between text-[11px] text-slate-400 mt-1.5">
              <span>Remaining</span>
              <span className="text-slate-700 dark:text-slate-200 font-mono">
                {(writes?.remaining || 0).toLocaleString()}
              </span>
            </div>
          </div>
        </div>

        <div className="rounded-2xl bg-white dark:bg-[#161B22] border border-slate-200/80 dark:border-[#272E3A] p-5 shadow-xs">
          <div className="flex items-center justify-between mb-3">
            <span className="text-xs font-semibold uppercase tracking-wider text-red-600 dark:text-red-400">
              Document Deletes
            </span>
            <div className="w-8 h-8 rounded-lg bg-red-50 dark:bg-red-500/15 flex items-center justify-center">
              <Trash2 className="w-4 h-4 text-red-600 dark:text-red-400" />
            </div>
          </div>
          <div className="flex items-baseline space-x-2">
            <span className="text-2xl sm:text-3xl font-extrabold font-display tabular-nums text-slate-900 dark:text-slate-100">
              {(deletes?.consumed || 0).toLocaleString()}
            </span>
            <span className="text-xs text-slate-400">
              / {(deletes?.available || 0).toLocaleString()}
            </span>
          </div>
          <p className="text-xs text-red-600 dark:text-red-400 mt-1 font-mono">
            {deletes?.percentage || 0}% of quota consumed
          </p>
          <div className="mt-3.5">
            <div className="h-2 w-full bg-slate-100 dark:bg-[#1E2530] rounded-full overflow-hidden">
              <div
                style={{
                  width: `${Math.min(100, Math.max(deletes?.percentage || 0, 1))}%`,
                }}
                className="h-full bg-red-600 dark:bg-red-400 rounded-full"
              />
            </div>
            <div className="flex justify-between text-[11px] text-slate-400 mt-1.5">
              <span>Remaining</span>
              <span className="text-slate-700 dark:text-slate-200 font-mono">
                {(deletes?.remaining || 0).toLocaleString()}
              </span>
            </div>
          </div>
        </div>

        <div className="rounded-2xl bg-white dark:bg-[#161B22] border border-slate-200/80 dark:border-[#272E3A] p-5 shadow-xs">
          <div className="flex items-center justify-between mb-3">
            <span className="text-xs font-semibold uppercase tracking-wider text-emerald-700 dark:text-emerald-400">
              Storage Capacity
            </span>
            <div className="w-8 h-8 rounded-lg bg-emerald-50 dark:bg-emerald-500/15 flex items-center justify-center">
              <HardDrive className="w-4 h-4 text-emerald-700 dark:text-emerald-400" />
            </div>
          </div>
          <div className="flex items-baseline space-x-2">
            <span className="text-2xl sm:text-3xl font-extrabold font-display tabular-nums text-slate-900 dark:text-slate-100">
              {storage?.occupiedFormatted || "0 B"}
            </span>
            <span className="text-xs text-slate-400">
              / {storage?.totalAvailableFormatted || "1.00 GB"}
            </span>
          </div>
          <p className="text-xs text-emerald-700 dark:text-emerald-400 mt-1 font-mono">
            {storage?.occupiedPercentage || 0}% occupied
          </p>
          <div className="mt-3.5">
            <div className="h-2 w-full bg-slate-100 dark:bg-[#1E2530] rounded-full overflow-hidden">
              <div
                style={{
                  width: `${Math.min(100, Math.max(storage?.occupiedPercentage || 0, 0.5))}%`,
                }}
                className="h-full bg-emerald-700 dark:bg-emerald-400 rounded-full"
              />
            </div>
            <div className="flex justify-between text-[11px] text-slate-400 mt-1.5">
              <span>Free</span>
              <span className="text-slate-700 dark:text-slate-200 font-mono">
                {storage?.remainingFormatted || "1.00 GB"}
              </span>
            </div>
          </div>
        </div>
      </div>

      {/* Firestore Storage Allocation */}
      <div className="bg-white dark:bg-[#161B22] border border-slate-200/80 dark:border-[#272E3A] rounded-2xl sm:rounded-3xl p-5 sm:p-7 shadow-xs">
        <div className="flex flex-col sm:flex-row sm:items-center sm:justify-between gap-3 mb-5">
          <div>
            <div className="flex items-center space-x-2">
              <Server className="w-5 h-5 text-emerald-700 dark:text-emerald-400" />
              <h2 className="text-lg sm:text-xl font-bold text-slate-900 dark:text-slate-100">
                Firestore Storage Allocation
              </h2>
            </div>
            <p className="text-xs text-slate-500 dark:text-slate-400 mt-0.5">
              Occupied Database Footprint vs Free Spark Plan Storage (1 GiB)
            </p>
          </div>
          <div className="flex items-center space-x-2 self-start sm:self-auto bg-slate-50 dark:bg-[#1E2530] px-3 py-1.5 rounded-xl border border-slate-200 dark:border-[#272E3A] text-xs">
            <span className="w-2 h-2 rounded-full bg-emerald-500 animate-pulse" />
            <span className="text-slate-700 dark:text-slate-200 font-semibold">
              Spark Tier (1 GiB)
            </span>
          </div>
        </div>

        <div className="bg-slate-50 dark:bg-[#1E2530] border border-slate-200/70 dark:border-[#272E3A] rounded-2xl p-4 sm:p-5 mb-5">
          <div className="flex flex-col sm:flex-row sm:items-center justify-between text-xs mb-2.5 gap-1.5">
            <div>
              <span className="font-semibold text-emerald-700 dark:text-emerald-400">
                Occupied:{" "}
              </span>
              <span className="text-slate-900 dark:text-slate-100 font-mono font-bold">
                {storage?.occupiedFormatted}
              </span>
            </div>
            <div className="text-slate-500 dark:text-slate-400">
              <span>Available Free: </span>
              <span className="text-slate-900 dark:text-slate-100 font-mono font-bold">
                {storage?.remainingFormatted}
              </span>
            </div>
          </div>

          <div className="h-3.5 bg-slate-200 dark:bg-[#0D1117] rounded-xl overflow-hidden flex">
            <div
              style={{
                width: `${Math.min(100, Math.max(storage?.occupiedPercentage || 0, 1))}%`,
              }}
              className="h-full bg-gradient-to-r from-emerald-600 to-teal-500 rounded-l-lg"
            />
          </div>
        </div>

        <div className="grid grid-cols-1 lg:grid-cols-12 gap-5 items-center">
          <div className="lg:col-span-5 flex flex-col items-center justify-center p-4 bg-slate-50 dark:bg-[#1E2530] border border-slate-200/70 dark:border-[#272E3A] rounded-2xl">
            <p className="text-xs font-semibold text-slate-700 dark:text-slate-200 mb-2 self-start flex items-center space-x-1.5">
              <Layers className="w-3.5 h-3.5 text-blue-600 dark:text-blue-400" />
              <span>Storage Share by Collection</span>
            </p>
            <div className="w-full h-56 relative flex items-center justify-center">
              <ResponsiveContainer width="100%" height="100%">
                <PieChart>
                  <Pie
                    data={storage?.breakdown || []}
                    cx="50%"
                    cy="50%"
                    innerRadius={58}
                    outerRadius={86}
                    paddingAngle={3}
                    dataKey="bytes"
                  >
                    {(storage?.breakdown || []).map((entry, index) => (
                      <Cell key={`cell-${index}`} fill={entry.color} />
                    ))}
                  </Pie>
                  <Tooltip
                    contentStyle={customTooltipStyle}
                    formatter={(_val, _name, item) => [
                      `${item.payload.formatted} (${item.payload.percent}%)`,
                      item.payload.name,
                    ]}
                  />
                </PieChart>
              </ResponsiveContainer>
              <div className="absolute inset-0 m-auto w-24 h-24 rounded-full flex flex-col items-center justify-center pointer-events-none text-center">
                <span className="text-[10px] text-slate-400 uppercase font-mono">
                  Total Docs
                </span>
                <span className="text-lg font-extrabold text-slate-900 dark:text-slate-100">
                  {(storage?.totalDocuments || 0).toLocaleString()}
                </span>
              </div>
            </div>
          </div>

          <div className="lg:col-span-7 overflow-x-auto">
            <table className="w-full text-left text-xs min-w-[340px]">
              <thead>
                <tr className="border-b border-slate-200 dark:border-[#272E3A] text-slate-400 uppercase font-mono text-[10px]">
                  <th className="pb-2.5 font-semibold">Collection</th>
                  <th className="pb-2.5 font-semibold text-center">Docs</th>
                  <th className="pb-2.5 font-semibold text-right">Size</th>
                  <th className="pb-2.5 font-semibold text-right">Share</th>
                </tr>
              </thead>
              <tbody className="divide-y divide-slate-100 dark:divide-[#272E3A]">
                {(storage?.breakdown || []).map((item) => (
                  <tr key={item.id}>
                    <td className="py-2.5 flex items-center space-x-2">
                      <span
                        className="w-2.5 h-2.5 rounded-full shrink-0"
                        style={{ backgroundColor: item.color }}
                      />
                      <span className="text-slate-900 dark:text-slate-100 font-medium">
                        {item.name}
                      </span>
                    </td>
                    <td className="py-2.5 text-center text-slate-600 dark:text-slate-300 font-mono">
                      {typeof item.docCount === "number"
                        ? item.docCount.toLocaleString()
                        : item.docCount}
                    </td>
                    <td className="py-2.5 text-right text-slate-800 dark:text-slate-200 font-mono font-semibold">
                      {item.formatted}
                    </td>
                    <td className="py-2.5 text-right text-slate-500 font-mono">
                      {item.percent}%
                    </td>
                  </tr>
                ))}
              </tbody>
            </table>
          </div>
        </div>
      </div>

      {/* Operation Timeline Chart */}
      <div className="bg-white dark:bg-[#161B22] border border-slate-200/80 dark:border-[#272E3A] rounded-2xl sm:rounded-3xl p-5 sm:p-7 shadow-xs">
        <div className="flex flex-col sm:flex-row sm:items-center sm:justify-between gap-3 mb-5">
          <div>
            <div className="flex items-center space-x-2">
              <Activity className="w-5 h-5 text-blue-600 dark:text-blue-400" />
              <h2 className="text-lg sm:text-xl font-bold text-slate-900 dark:text-slate-100">
                Database Operation Timeline
              </h2>
            </div>
            <p className="text-xs text-slate-500 dark:text-slate-400 mt-0.5">
              Reads (Blue), Writes (Teal) & Deletes (Crimson)
            </p>
          </div>

          <div className="flex items-center space-x-1.5 self-start sm:self-auto bg-slate-100 dark:bg-[#1E2530] p-1 rounded-xl border border-slate-200 dark:border-[#272E3A]">
            <button
              onClick={() => setChartType("area")}
              className={`px-3 py-1 rounded-lg text-xs font-semibold transition ${
                chartType === "area"
                  ? "bg-blue-600 text-white"
                  : "text-slate-600 dark:text-slate-300"
              }`}
            >
              Area
            </button>
            <button
              onClick={() => setChartType("bar")}
              className={`px-3 py-1 rounded-lg text-xs font-semibold transition ${
                chartType === "bar"
                  ? "bg-blue-600 text-white"
                  : "text-slate-600 dark:text-slate-300"
              }`}
            >
              Bar
            </button>
          </div>
        </div>

        {timeline && timeline.length > 0 ? (
          <div className="h-72 sm:h-80 w-full">
            <ResponsiveContainer width="100%" height="100%">
              {chartType === "area" ? (
                <AreaChart
                  data={timeline}
                  margin={{ top: 10, right: 10, left: -12, bottom: 0 }}
                >
                  <CartesianGrid strokeDasharray="3 3" stroke={gridStroke} />
                  <XAxis
                    dataKey="label"
                    stroke={tickStroke}
                    fontSize={11}
                    tickLine={false}
                  />
                  <YAxis
                    stroke={tickStroke}
                    fontSize={11}
                    tickLine={false}
                  />
                  <Tooltip contentStyle={customTooltipStyle} />
                  <Area
                    type="monotone"
                    dataKey="reads"
                    name="Reads"
                    stroke="#2563EB"
                    strokeWidth={2}
                    fill="#2563EB"
                    fillOpacity={0.18}
                  />
                  <Area
                    type="monotone"
                    dataKey="writes"
                    name="Writes"
                    stroke="#0F766E"
                    strokeWidth={2}
                    fill="#0F766E"
                    fillOpacity={0.18}
                  />
                  <Area
                    type="monotone"
                    dataKey="deletes"
                    name="Deletes"
                    stroke="#DC2626"
                    strokeWidth={2}
                    fill="#DC2626"
                    fillOpacity={0.18}
                  />
                </AreaChart>
              ) : (
                <BarChart
                  data={timeline}
                  margin={{ top: 10, right: 10, left: -12, bottom: 0 }}
                >
                  <CartesianGrid strokeDasharray="3 3" stroke={gridStroke} />
                  <XAxis
                    dataKey="label"
                    stroke={tickStroke}
                    fontSize={11}
                    tickLine={false}
                  />
                  <YAxis
                    stroke={tickStroke}
                    fontSize={11}
                    tickLine={false}
                  />
                  <Tooltip contentStyle={customTooltipStyle} />
                  <Bar
                    dataKey="reads"
                    name="Reads"
                    fill="#2563EB"
                    radius={[4, 4, 0, 0]}
                  />
                  <Bar
                    dataKey="writes"
                    name="Writes"
                    fill="#0F766E"
                    radius={[4, 4, 0, 0]}
                  />
                  <Bar
                    dataKey="deletes"
                    name="Deletes"
                    fill="#DC2626"
                    radius={[4, 4, 0, 0]}
                  />
                </BarChart>
              )}
            </ResponsiveContainer>
          </div>
        ) : (
          <div className="flex items-center justify-center h-60 text-slate-400 text-sm">
            No activity detected in this time interval.
          </div>
        )}
      </div>

      {/* Operational Health Row */}
      <div className="grid grid-cols-1 sm:grid-cols-2 lg:grid-cols-4 gap-4">
        <div className="bg-white dark:bg-[#161B22] border border-slate-200/80 dark:border-[#272E3A] rounded-2xl p-5">
          <div className="flex items-center space-x-2 text-xs text-slate-500 dark:text-slate-400 mb-1.5">
            <Zap className="w-4 h-4 text-blue-600 dark:text-blue-400" />
            <span>Read/Write Ratio</span>
          </div>
          <p className="text-2xl font-bold text-slate-900 dark:text-slate-100 font-mono">
            {systemHealth?.readWriteRatio || "1 : 1"}
          </p>
        </div>

        <div className="bg-white dark:bg-[#161B22] border border-slate-200/80 dark:border-[#272E3A] rounded-2xl p-5">
          <div className="flex items-center space-x-2 text-xs text-slate-500 dark:text-slate-400 mb-1.5">
            <CheckCircle2 className="w-4 h-4 text-emerald-700 dark:text-emerald-400" />
            <span>Offline Local Cache</span>
          </div>
          <p className="text-2xl font-bold text-emerald-700 dark:text-emerald-400 font-mono">
            {systemHealth?.cacheHitRate || "93.8%"}
          </p>
        </div>

        <div className="bg-white dark:bg-[#161B22] border border-slate-200/80 dark:border-[#272E3A] rounded-2xl p-5">
          <div className="flex items-center space-x-2 text-xs text-slate-500 dark:text-slate-400 mb-1.5">
            <TrendingUp className="w-4 h-4 text-blue-600 dark:text-blue-400" />
            <span>Avg Latency</span>
          </div>
          <p className="text-2xl font-bold text-slate-900 dark:text-slate-100 font-mono">
            {systemHealth?.avgLatencyMs || 34} ms
          </p>
        </div>

        <div className="bg-white dark:bg-[#161B22] border border-slate-200/80 dark:border-[#272E3A] rounded-2xl p-5">
          <div className="flex items-center space-x-2 text-xs text-slate-500 dark:text-slate-400 mb-1.5">
            <Server className="w-4 h-4 text-blue-600 dark:text-blue-400" />
            <span>Quota Safety</span>
          </div>
          <p className="text-2xl font-bold text-slate-900 dark:text-slate-100 font-mono">
            {systemHealth?.quotaStatus || "Optimal"}
          </p>
        </div>
      </div>
    </div>
  );
};

export default AdminDashboard;
