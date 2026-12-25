"use client";
import { Picker } from "@/components/ui/picker";
import { axisTick, chartColors, tooltipProps } from "./chart-theme";
import { useReducedMotion } from "framer-motion";
import { useState } from "react";
import {
  ResponsiveContainer,
  BarChart,
  Bar,
  LineChart,
  Line,
  XAxis,
  YAxis,
  Tooltip,
  CartesianGrid,
} from "recharts";
import type { Report } from "@/server/reports/analytics";
const axisNumber = new Intl.NumberFormat("en-IN", {
  notation: "compact",
  maximumFractionDigits: 1,
});
export function Trends({ days }: { days: Report["daily"] }) {
  const reduced = useReducedMotion();
  const [metric, setMetric] = useState<
    "revenue" | "occupancy" | "cancellations"
  >("revenue");
  const values = days.map((d) => ({ ...d, revenue: d.net / 100 }));
  return (
    <section className="report-trend">
      <div className="desk-heading">
        <h3>Daily trend</h3>
        <label>
          Measure{" "}
          <Picker
            label="Measure"
            value={metric}
            onValueChange={(next) => setMetric(next as typeof metric)}
            options={[
              { value: "revenue", label: "Net revenue (₹)" },
              { value: "occupancy", label: "Occupancy (%)" },
              { value: "cancellations", label: "Cancellations" },
            ]}
          />
        </label>
      </div>
      <div className="report-plot" key={metric}>
        <ResponsiveContainer width="100%" height="100%" minWidth={0}>
          <LineChart
            title={`Daily ${metric} by appointment date`}
            data={values}
            margin={{ top: 12, right: 16, bottom: 6, left: 4 }}
          >
            <CartesianGrid
              vertical={false}
              strokeDasharray="3 3"
              stroke="var(--border)"
            />
            <XAxis
              tick={axisTick}
              axisLine={false}
              tickLine={false}
              dataKey="day"
              tickFormatter={(d) => String(d).slice(5)}
              minTickGap={28}
            />
            <YAxis
              width={58}
              tick={axisTick}
              axisLine={false}
              tickLine={false}
              allowDecimals={metric !== "cancellations"}
              tickFormatter={(n: number) =>
                metric === "occupancy"
                  ? n + "%"
                  : (metric === "revenue" ? "₹" : "") + axisNumber.format(n)
              }
              domain={metric === "occupancy" ? [0, 100] : [0, "auto"]}
            />
            <Tooltip {...tooltipProps} isAnimationActive={false} />
            <Line
              type="monotone"
              dataKey={metric}
              name={
                {
                  revenue: "Net revenue (₹)",
                  occupancy: "Occupancy (%)",
                  cancellations: "Cancellations",
                }[metric]
              }
              stroke={chartColors.primary}
              strokeWidth={3}
              dot={days.length <= 7}
              isAnimationActive={reduced === false}
              animationDuration={240}
            />
          </LineChart>
        </ResponsiveContainer>
      </div>
    </section>
  );
}

export function CategoryBookings({
  categories,
}: {
  categories: Report["categories"];
}) {
  const reduced = useReducedMotion();
  const ranked = [...categories]
    .sort((a, b) => b.orders - a.orders || a.name.localeCompare(b.name))
    .slice(0, 5);
  return (
    <section className="category-chart">
      <h3>Paid bookings by category</h3>
      {ranked.some((c) => c.orders > 0) ? (
        <div className="report-plot">
          <ResponsiveContainer width="100%" height="100%" minWidth={0}>
            <BarChart
              layout="vertical"
              data={ranked}
              margin={{ top: 12, right: 24, bottom: 6, left: 2 }}
              title="Paid bookings in the five highest-volume categories"
            >
              <CartesianGrid
                horizontal={false}
                strokeDasharray="3 3"
                stroke="var(--border)"
              />
              <XAxis
                type="number"
                allowDecimals={false}
                tick={axisTick}
                axisLine={false}
                tickLine={false}
              />
              <YAxis
                type="category"
                dataKey="name"
                width={86}
                tick={axisTick}
                axisLine={false}
                tickLine={false}
              />
              <Tooltip {...tooltipProps} isAnimationActive={false} />
              <Bar
                dataKey="orders"
                name="Paid bookings"
                fill={chartColors.success}
                radius={[0, 5, 5, 0]}
                maxBarSize={24}
                isAnimationActive={reduced === false}
                animationDuration={240}
              />
            </BarChart>
          </ResponsiveContainer>
        </div>
      ) : (
        <p className="chart-empty">No paid bookings in this date range.</p>
      )}
    </section>
  );
}
