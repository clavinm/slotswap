"use client";
import { useState } from "react";
import {
  ResponsiveContainer,
  LineChart,
  Line,
  XAxis,
  YAxis,
  Tooltip,
  CartesianGrid,
} from "recharts";
import type { Report } from "@/server/reports/analytics";
export function Trends({ days }: { days: Report["daily"] }) {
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
          <select
            value={metric}
            onChange={(e) => setMetric(e.target.value as typeof metric)}
          >
            <option value="revenue">Net revenue (₹)</option>
            <option value="occupancy">Occupancy (%)</option>
            <option value="cancellations">Cancellations</option>
          </select>
        </label>
      </div>
      <div className="report-plot">
        <ResponsiveContainer width="100%" height="100%" minWidth={0}>
          <LineChart
            data={values}
            margin={{ top: 12, right: 16, bottom: 6, left: 4 }}
          >
            <CartesianGrid vertical={false} stroke="var(--border)" />
            <XAxis
              dataKey="day"
              tickFormatter={(d) => String(d).slice(5)}
              minTickGap={28}
            />
            <YAxis
              width={64}
              domain={metric === "occupancy" ? [0, 100] : [0, "auto"]}
            />
            <Tooltip />
            <Line
              type="linear"
              dataKey={metric}
              name={
                {
                  revenue: "Net revenue (₹)",
                  occupancy: "Occupancy (%)",
                  cancellations: "Cancellations",
                }[metric]
              }
              stroke="var(--primary)"
              strokeWidth={3}
              dot={days.length <= 7}
              isAnimationActive={false}
            />
          </LineChart>
        </ResponsiveContainer>
      </div>
    </section>
  );
}
