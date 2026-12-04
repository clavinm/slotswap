"use client";
import { Picker } from "@/components/ui/picker";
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
const axisNumber = new Intl.NumberFormat("en-IN", {
  notation: "compact",
  maximumFractionDigits: 1,
});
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
            <CartesianGrid vertical={false} stroke="var(--border)" />
            <XAxis
              tick={{ fill: "var(--muted-foreground)", fontSize: 12 }}
              tickLine={false}
              dataKey="day"
              tickFormatter={(d) => String(d).slice(5)}
              minTickGap={28}
            />
            <YAxis
              width={58}
              tick={{ fill: "var(--muted-foreground)", fontSize: 12 }}
              tickLine={false}
              allowDecimals={metric !== "cancellations"}
              tickFormatter={(n: number) =>
                metric === "occupancy"
                  ? n + "%"
                  : (metric === "revenue" ? "₹" : "") + axisNumber.format(n)
              }
              domain={metric === "occupancy" ? [0, 100] : [0, "auto"]}
            />
            <Tooltip
              isAnimationActive={false}
              contentStyle={{
                backgroundColor: "var(--card)",
                border: "1px solid var(--border)",
                borderRadius: 8,
                color: "var(--foreground)",
              }}
              itemStyle={{ color: "var(--foreground)" }}
            />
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
