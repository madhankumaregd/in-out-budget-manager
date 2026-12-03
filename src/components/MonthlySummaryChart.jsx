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

/**
 * Reusable Monthly Income vs Expense bar chart with wide non-colliding bars
 * and adaptive white value labels.
 */
const MonthlySummaryChart = ({
  monthShort,
  income = 0,
  expense = 0,
  currencySymbol = "₹",
  height = 340,
}) => {
  const data = [
    {
      month: monthShort,
      income,
      expense,
    },
  ];

  const renderAdaptiveBarLabel = (barColor) => (props) => {
    const { x = 0, y = 0, width = 0, height: barH = 0, value = 0 } = props;
    const displayVal =
      value > 0 ? `${currencySymbol}${formatShortValue(value)}` : `${currencySymbol}0`;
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
          fill="#FFFFFF"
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
          fill="#FFFFFF"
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
        <CartesianGrid strokeDasharray="3 3" vertical={false} stroke="#F1F5F9" />
        <XAxis
          dataKey="month"
          tickLine={false}
          axisLine={{ stroke: "#E2E8F0" }}
        />
        <YAxis
          tickLine={false}
          axisLine={{ stroke: "#E2E8F0" }}
          tickFormatter={formatShortValue}
        />
        <Tooltip
          formatter={(value) => `${currencySymbol}${value.toLocaleString("en-IN")}`}
        />
        <Legend />
        <Bar
          dataKey="income"
          name="Income"
          fill="#10B981"
          radius={[12, 12, 0, 0]}
          barSize={90}
          maxBarSize={110}
        >
          <LabelList dataKey="income" content={renderAdaptiveBarLabel("#10B981")} />
        </Bar>
        <Bar
          dataKey="expense"
          name="Expense"
          fill="#EF4444"
          radius={[12, 12, 0, 0]}
          barSize={90}
          maxBarSize={110}
        >
          <LabelList dataKey="expense" content={renderAdaptiveBarLabel("#EF4444")} />
        </Bar>
      </BarChart>
    </ResponsiveContainer>
  );
};

export default MonthlySummaryChart;
