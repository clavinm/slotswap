// Read-only HTTP benchmark. Use an isolated instance when collecting operational metrics.
import { performance } from "node:perf_hooks";
const origin = new URL(process.argv[2] || "http://127.0.0.1:3000");
const queries = [
  "Canopy",
  "Canopy Bejai",
  "badmintn",
  "shuttle",
  "haircut under 300",
  "50% off today",
  "court tonight",
  "football after 7 pm within 5 km",
];
const prefixes = ["ca", "cou", "ka", "ha", "sa", "be", "sp", "ga"];
const groups = new Map();
async function read(path, params) {
  const url = new URL(path, origin);
  url.search = new URLSearchParams(params);
  const start = performance.now();
  const res = await fetch(url);
  if (!res.ok) throw Error(path + " returned " + res.status);
  const data = await res.json();
  return { data, ms: performance.now() - start };
}
const key = (o) => o.branchId + "|" + o.service;
for (let page = 1; ; page++) {
  const { data } = await read("/api/search", { page: String(page) });
  for (const row of data.items) groups.set(key(row), row);
  if (page >= data.pages) break;
}
const judged = [
  ["Canopy Sports courts", (o) => o.business === "Canopy Sports courts"],
  ["Canopy Bejai", (o) => o.branch === "Canopy Bejai"],
  ["hairct", (o) => o.category === "Salons"],
  ["Court session", (o) => o.service === "Court session"],
  ["saloon in Kadri", (o) => o.category === "Salons" && o.locality === "Kadri"],
  [
    "ಎಂಕ್ ಕದ್ರಿ ಸಲೂನ್ ಬೋಡು",
    (o) => o.category === "Salons" && o.locality === "Kadri",
  ],
  ["yenku salon bodu", (o) => o.category === "Salons"],
];
const quality = [];
for (const [q, relevant] of judged) {
  const expected = [...groups.values()].filter(relevant).length;
  if (!expected) continue;
  const { data } = await read("/api/search", { q, grouped: "true" });
  const hits = data.items.slice(0, 5).map(relevant);
  const gain = hits.reduce((s, x, i) => s + (x ? 1 / Math.log2(i + 2) : 0), 0);
  const ideal = Array.from(
    { length: Math.min(5, expected) },
    (_, i) => 1 / Math.log2(i + 2),
  ).reduce((a, b) => a + b, 0);
  quality.push({
    q,
    eligibleGroups: expected,
    recall5: hits.filter(Boolean).length / expected,
    mrr5: hits.includes(true) ? 1 / (1 + hits.indexOf(true)) : 0,
    ndcg5: gain / ideal,
  });
}
const counts = {};
async function bench(path, inputs) {
  for (const q of inputs) await read(path, { q });
  const times = [];
  for (let batch = 0; batch < 12; batch++) {
    const rows = await Promise.all(inputs.map((q) => read(path, { q })));
    for (const [i, { data, ms }] of rows.entries()) {
      times.push(ms);
      if (path === "/api/search") counts[inputs[i]] = data.total;
    }
  }
  times.sort((a, b) => a - b);
  const percentile = (p) => +times[Math.ceil(p * times.length) - 1].toFixed(1);
  return {
    requests: times.length,
    concurrency: inputs.length,
    p50Ms: percentile(0.5),
    p95Ms: percentile(0.95),
  };
}
const standard = await bench("/api/search", queries);
const suggestions = await bench("/api/search/suggestions", prefixes);
console.log(
  JSON.stringify(
    { standard, suggestions, counts, quality, eligibleGroups: groups.size },
    null,
    2,
  ),
);
