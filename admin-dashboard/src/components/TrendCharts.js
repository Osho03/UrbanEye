import { useEffect, useState } from "react";
import api from "../services/api";
import {
  Chart as ChartJS,
  CategoryScale,
  LinearScale,
  PointElement,
  LineElement,
  Filler,
  Tooltip,
  Legend,
} from "chart.js";
import { Line } from "react-chartjs-2";

ChartJS.register(CategoryScale, LinearScale, PointElement, LineElement, Filler, Tooltip, Legend);

const PALETTE = [
  "#A52E36", "#7A3A40", "#FF806A", "#E25454",
  "#8E2C38", "#C0504D", "#D96B6B", "#5A2029",
];

const TrendCharts = ({ refreshTrigger = 0 }) => {
  const [days, setDays] = useState(30);
  const [granularity, setGranularity] = useState("daily");
  const [data, setData] = useState(null);
  const [loading, setLoading] = useState(true);

  useEffect(() => {
    let alive = true;
    const fetchTrends = (showLoading = false) => {
      if (showLoading) setLoading(true);
      api
        .getTrends(days, granularity)
        .then((res) => { if (alive) { setData(res.data); setLoading(false); } })
        .catch(() => { if (alive) setLoading(false); });
    };
    fetchTrends(true);
    const interval = setInterval(() => fetchTrends(false), 30000);
    return () => { alive = false; clearInterval(interval); };
  }, [days, granularity, refreshTrigger]);

  const toggle = (group, value) => {
    if (group === "days") setDays(value);
    else setGranularity(value);
  };

  const noData = !data || data.status !== "ok" || !data.labels || data.labels.length === 0;

  const datasets = data && data.by_type
    ? Object.entries(data.by_type).map(([type, values], i) => ({
        label: type.replace(/_/g, " "),
        data: values,
        borderColor: PALETTE[i % PALETTE.length],
        backgroundColor: PALETTE[i % PALETTE.length] + "22",
        borderWidth: 2,
        pointRadius: granularity === "hourly" ? 0 : 2,
        tension: 0.3,
        fill: false,
      }))
    : [];

  const chartData = {
    labels: data ? data.labels : [],
    datasets,
  };

  const options = {
    responsive: true,
    maintainAspectRatio: false,
    interaction: { mode: "index", intersect: false },
    scales: {
      y: { beginAtZero: true, grid: { borderDash: [2, 4], color: "rgba(53,16,22,0.08)" }, ticks: { color: "#7A3A40" } },
      x: { grid: { display: false }, ticks: { maxTicksLimit: 12, maxRotation: 0, color: "#7A3A40" } },
    },
    plugins: { legend: { position: "bottom", labels: { boxWidth: 10, font: { size: 11 }, color: "#7A3A40" } } },
  };

  const hint = data
    ? `${data.total_reported} reports in window · busiest ${data.busiest || "—"}` +
      (data.peak_type ? ` · top type: ${data.peak_type.replace(/_/g, " ")}` : "")
    : "";

  const btnStyle = (active) => ({
    padding: "6px 14px", borderRadius: "8px", border: "none", cursor: "pointer",
    fontSize: "0.8rem", fontWeight: 700,
    background: active ? "var(--accent)" : "transparent",
    color: active ? "#ffffff" : "var(--text-dim)",
    transition: "all 0.2s",
  });

  return (
    <div className="card" style={{
      background: "var(--surface)", gridColumn: "1 / -1"
    }}>
      <div style={{ display: "flex", justifyContent: "space-between", alignItems: "center", flexWrap: "wrap", gap: "0.75rem" }}>
        <div>
          <h3 style={{ margin: 0, fontSize: "1rem", fontWeight: 600, color: "var(--text)" }}>
            📈 Real-Time Reporting Trends
          </h3>
          <p style={{ margin: "3px 0 0", fontSize: "0.8rem", color: "var(--text-dim)" }}>
            {loading ? "Computing series…" : hint}
          </p>
        </div>
        <div style={{ display: "flex", gap: "8px", flexWrap: "wrap" }}>
          <div style={{ display: "flex", gap: "4px", background: "var(--surface-strong)", border: "1px solid var(--line)", borderRadius: "10px", padding: "3px" }}>
            {[7, 30, 90].map((d) => (
              <button key={d} onClick={() => toggle("days", d)} style={btnStyle(days === d)}>{d}d</button>
            ))}
          </div>
          <div style={{ display: "flex", gap: "4px", background: "var(--surface-strong)", border: "1px solid var(--line)", borderRadius: "10px", padding: "3px" }}>
            <button onClick={() => toggle("granularity", "daily")} style={btnStyle(granularity === "daily")}>Daily</button>
            <button onClick={() => toggle("granularity", "hourly")} style={btnStyle(granularity === "hourly")}>Hourly</button>
          </div>
        </div>
      </div>

      <div style={{ marginTop: "1rem", height: "260px", position: "relative" }}>
        {loading ? (
          <div style={{ textAlign: "center", color: "var(--text-dim)", paddingTop: "5rem" }}>Aggregating time series…</div>
        ) : noData ? (
          <div style={{ textAlign: "center", color: "var(--text-dim)", paddingTop: "5rem" }}>
            Not enough dated reports to draw a trend line yet.
          </div>
        ) : (
          <Line data={chartData} options={options} />
        )}
      </div>
    </div>
  );
};

export default TrendCharts;