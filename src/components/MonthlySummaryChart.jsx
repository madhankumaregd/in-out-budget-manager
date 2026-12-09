import {
  BarChart,
  Bar,
  XAxis,
  YAxis,
  CartesianGrid,
  Tooltip,
  Legend,
  ResponsiveContainer,
  LabelList,
} from "recharts";
import { formatShortValue } from "../utils/budgetHelpers";
import { useTheme } from "../contexts/ThemeContext";

/**
 * Reusable Monthly Income vs Expense bar chart with wide non-colliding bars
 * and adaptive white value labels across Light & Dark themes.
 */
const MonthlySummaryChart = ({
  monthShort,
  income = 0,
  expense = 0,
  currencySymbol = "₹",
  height = 340,
}) => {
  const { isDark } = useTheme();
  const data = [
    {
      month: monthShort,
      income,
      expense,
    },
  ];

  const incomeColor = isDark ? "#34D399" : "#047857";
  const expenseColor = isDark ? "#F87171" : "#DC2626";
  const gridColor = isDark ? "#272E3A" : "#F1F5F9";
  const axisColor = isDark ? "#333D4D" : "#E2E8F0";
  const tickColor = isDark ? "#94A3B8" : "#64748B";

  const renderAdaptiveBarLabel = (barColor) => (props) => {
    const { x = 0, y = 0, width = 0, height: barH = 0, value = 0 } = props;
    const displayVal =
      value > 0
        ? `${currencySymbol}${formatShortValue(value)}`
        : `${currencySymbol}0`;
    const fitsInside = barH >= 34;
    const baseFont = Math.min(15, Math.max(10, Math.round(width * 0.17)));
    const approxTextWidth = displayVal.length * baseFont * 0.62;
    const fontSize =
      approxTextWidth > width - 10
        ? Math.max(9, Math.floor((width - 10) / (displayVal.length * 0.62)))
        : baseFont;

    if (fitsInside) {
      return (
        <text
          x={x + width / 2}
          y={y + barH / 2}
          fill={isDark ? "#0D1117" : "#FFFFFF"}
          textAnchor="middle"
          dominantBaseline="central"
          fontSize={fontSize}
          fontWeight={800}
        >
          {displayVal}
        </text>
      );
    }

    const pillFontSize = Math.min(13, fontSize);
    const pillWidth = Math.min(
      width,
      Math.max(44, displayVal.length * pillFontSize * 0.68 + 14)
    );
    const pillHeight = 22;
    const pillX = x + (width - pillWidth) / 2;
    const pillY = Math.max(2, y - pillHeight - 6);

    return (
      <g>
        <rect
          x={pillX}
          y={pillY}
          width={pillWidth}
          height={pillHeight}
          rx={7}
          ry={7}
          fill={barColor}
          fillOpacity={value > 0 ? 1 : 0.7}
        />
        <text
          x={x + width / 2}
          y={pillY + pillHeight / 2}
          fill={isDark ? "#0D1117" : "#FFFFFF"}
          textAnchor="middle"
          dominantBaseline="central"
          fontSize={pillFontSize}
          fontWeight={800}
        >
          {displayVal}
        </text>
      </g>
    );
  };

  return (
    <ResponsiveContainer width="100%" height={height}>
      <BarChart
        data={data}
        barGap={28}
        margin={{ top: 34, right: 16, left: -10, bottom: 0 }}
      >
        <CartesianGrid strokeDasharray="3 3" vertical={false} stroke={gridColor} />
        <XAxis
          dataKey="month"
          tickLine={false}
          tick={{ fill: tickColor, fontSize: 12 }}
          axisLine={{ stroke: axisColor }}
        />
        <YAxis
          tickLine={false}
          tick={{ fill: tickColor, fontSize: 12 }}
          axisLine={{ stroke: axisColor }}
          tickFormatter={formatShortValue}
        />
        <Tooltip
          contentStyle={{
            backgroundColor: isDark ? "#161B22" : "#0F172A",
            border: isDark ? "1px solid #272E3A" : "none",
            borderRadius: "12px",
            color: "#F3F4F6",
            fontSize: "12px",
          }}
          formatter={(value) =>
            `${currencySymbol}${value.toLocaleString("en-IN")}`
          }
        />
        <Legend
          wrapperStyle={{ fontSize: "12px", color: tickColor }}
        />
        <Bar
          dataKey="income"
          name="Income"
          fill={incomeColor}
          radius={[12, 12, 0, 0]}
          barSize={90}
          maxBarSize={110}
        >
          <LabelList
            dataKey="income"
            content={renderAdaptiveBarLabel(incomeColor)}
          />
        </Bar>
        <Bar
          dataKey="expense"
          name="Expense"
          fill={expenseColor}
          radius={[12, 12, 0, 0]}
          barSize={90}
          maxBarSize={110}
        >
          <LabelList
            dataKey="expense"
            content={renderAdaptiveBarLabel(expenseColor)}
          />
        </Bar>
      </BarChart>
    </ResponsiveContainer>
  );
};

export default MonthlySummaryChart;
