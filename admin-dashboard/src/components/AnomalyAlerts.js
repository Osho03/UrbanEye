import { useEffect, useState } from "react";
import api from "../services/api";
import StateBlock from "./StateBlock";

const SEVERITY_STYLE = {
  Critical: { color: "#FFE5DE", bg: "#A52E36", border: "#E25454" },
  High: { color: "#FFE5DE", bg: "#E25454", border: "#FF806A" },
  Medium: { color: "#351016", bg: "#FFB29D", border: "#FF806A" },
};

const AnomalyAlerts = () => {
  const [result, setResult] = useState(null);
  const [error, setError] = useState(false);
  const [loading, setLoading] = useState(true);

  const fetchAnomalies = (showLoading = false) => {
    if (showLoading) { setLoading(true); setError(false); }
    api
      .getAnomalies()
      .then((res) => { setResult(res.data); setError(false); setLoading(false); })
      .catch(() => { setError(true); setLoading(false); });
  };

  useEffect(() => {
    fetchAnomalies(true);
    const interval = setInterval(() => fetchAnomalies(false), 45000);
    return () => clearInterval(interval);
  }, []);

  if (loading) return <StateBlock variant="loading" />;
  if (error) return <StateBlock variant="error" onRetry={() => fetchAnomalies(true)} />;
  if (!result || result.status !== "ok") return <StateBlock variant="empty" />;

  const anomalies = result.anomalies || [];

  return (
    <div style={{ marginBottom: "2rem" }}>
      {anomalies.length === 0 ? (
        <div style={{
          display: "flex", alignItems: "center", gap: "10px",
          background: "var(--accent-soft)", border: "1px solid var(--line)",
          borderRadius: "12px", padding: "0.7rem 1.2rem",
          color: "var(--accent-ink)", fontSize: "0.88rem"
        }}>
          <span style={{
            width: "9px", height: "9px", borderRadius: "50%", background: "var(--accent-2)",
            boxShadow: "0 0 0 4px rgba(255,128,106,0.18)"
          }} />
          <strong>Anomaly Watch:</strong> no abnormal activity detected in the last {result.window_hours}h
        </div>
      ) : (
        <div style={{ display: "flex", flexDirection: "column", gap: "0.6rem" }}>
          <div style={{ fontSize: "0.85rem", fontWeight: 700,           color: "var(--accent-ink)", display: "flex", alignItems: "center", gap: "8px" }}>
            <span style={{
              width: "10px", height: "10px", borderRadius: "50%", background: "var(--accent)",
              boxShadow: "0 0 0 4px rgba(226,84,84,0.24)", animation: "ane-heartbeat 1.4s infinite"
            }} />
            {result.summary}
          </div>
          {anomalies.map((a) => {
            const style = SEVERITY_STYLE[a.severity] || SEVERITY_STYLE.Medium;
            return (
              <div key={a.issue_type} style={{
                display: "flex", alignItems: "center", gap: "12px", flexWrap: "wrap",
                background: "var(--surface-strong)",
                border: `1px solid ${style.border}`,
                borderRadius: "12px", padding: "0.7rem 1.2rem"
              }}>
                <span style={{
                  background: style.bg, color: style.color,
                  fontSize: "0.78rem", fontWeight: 800,
                  padding: "3px 12px", borderRadius: "14px"
                }}>
                  {a.severity.toUpperCase()}
                </span>
                <span style={{ flex: 1, fontSize: "0.88rem", color: "var(--text)", minWidth: "200px" }}>
                  {a.message}
                </span>
                <span style={{
                  background: "rgba(255,255,255,0.1)", color: "var(--text-dim)",
                  fontSize: "0.78rem", fontWeight: 600,
                  padding: "3px 10px", borderRadius: "10px"
                }}>
                  z-score {a.z_score.toFixed(1)}· expected {a.expected}
                </span>
              </div>
            );
          })}
        </div>
      )}

      <style>{`@keyframes ane-heartbeat { 0%,100% { opacity: 1; } 50% { opacity: 0.35; } }`}</style>
    </div>
  );
};

export default AnomalyAlerts;