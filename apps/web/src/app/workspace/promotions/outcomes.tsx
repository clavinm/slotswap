"use client";

import { useReducedMotion } from "framer-motion";
import {
  BarChart,
  Bar,
  XAxis,
  YAxis,
  Tooltip,
  ResponsiveContainer,
  CartesianGrid,
} from "recharts";
import {
  axisTick,
  chartColors,
  tooltipProps,
} from "@/features/reports/chart-theme";

export function Outcomes({
  data,
}: {
  data: { name: string; count: number }[];
}) {
  const reduced = useReducedMotion();
  return (
    <div className="promotion-outcomes">
      <h3>Redemption outcomes</h3>
      {data.some((row) => row.count) ? (
        <ResponsiveContainer width="100%" height={174} minWidth={0}>
          <BarChart
            data={data}
            layout="vertical"
            title="Redemption records by current status"
            margin={{ top: 8, right: 20, bottom: 0, left: 0 }}
          >
            <CartesianGrid
              horizontal={false}
              strokeDasharray="3 3"
              stroke="var(--border)"
            />
            <XAxis
              tick={axisTick}
              type="number"
              allowDecimals={false}
              axisLine={false}
              tickLine={false}
            />
            <YAxis
              tick={axisTick}
              type="category"
              interval={0}
              dataKey="name"
              width={76}
              axisLine={false}
              tickLine={false}
            />
            <Tooltip {...tooltipProps} isAnimationActive={false} />
            <Bar
              dataKey="count"
              name="Records"
              fill={chartColors.violet}
              radius={[0, 4, 4, 0]}
              maxBarSize={16}
              isAnimationActive={reduced === false}
              animationDuration={260}
            />
          </BarChart>
        </ResponsiveContainer>
      ) : (
        <p className="promotion-empty">No redemptions recorded yet.</p>
      )}
    </div>
  );
}
