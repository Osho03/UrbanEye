import React, { useState, useEffect } from "react";
import api from "../services/api";
import StateBlock from "./StateBlock";

const AutonomousAgentStatus = () => {
    const [status, setStatus] = useState(null);
    const [error, setError] = useState(false);
    const [loading, setLoading] = useState(true);
    const [triggering, setTriggering] = useState(false);

    const fetchStatus = async (showLoading = false) => {
        if (showLoading) { setLoading(true); setError(false); }
        try {
            const res = await api.getAgentStatus();
            setStatus(res.data);
            setError(false);
            setLoading(false);
        } catch (err) {
            console.error("Error fetching agent status:", err);
            setError(true);
            setLoading(false);
        }
    };

    useEffect(() => {
        fetchStatus(true);
        const interval = setInterval(() => fetchStatus(false), 30000);
        return () => clearInterval(interval);
    }, []);

    const handleTrigger = async () => {
        setTriggering(true);
        try {
            const res = await api.triggerAgent();
            alert(res.data.message);
            fetchStatus();
        } catch (err) {
            alert("Error triggering agent: " + (err.response?.data?.error || err.message));
        } finally {
            setTriggering(false);
        }
    };

    if (loading) return <StateBlock variant="loading" />;
    if (error) return <StateBlock variant="error" onRetry={() => fetchStatus(true)} />;
    if (!status) return <StateBlock variant="empty" />;

    return (
        <div className="card" style={{ borderLeft: "4px solid var(--accent)", marginBottom: "2rem" }}>
            <div style={{
                display: "flex", justifyContent: "space-between", alignItems: "center",
                flexWrap: "wrap", gap: "12px"
            }}>
                <div>
                    <h3 style={{
                        fontSize: "0.8rem", textTransform: "uppercase", color: "var(--accent-ink)",
                        margin: 0, fontWeight: 700, letterSpacing: "0.08em"
                    }}>Agentic AI: Autonomous Worker</h3>
                    <p style={{ margin: "6px 0 0", fontSize: "0.88rem", color: "var(--text-dim)" }}>
                        Currently overseeing <strong style={{ color: "var(--text)" }}>{status.auto_processed_total ?? "—"}</strong> automated resolutions.
                    </p>
                </div>
                <button onClick={handleTrigger} disabled={triggering} className="btn btn-primary">
                    {triggering ? "Working…" : "Trigger Autonomous Run"}
                </button>
            </div>

            {status.recent_actions?.length > 0 && (
                <div style={{ marginTop: "1rem", borderTop: "1px solid var(--line)", paddingTop: "1rem" }}>
                    <p style={{
                        fontSize: "0.72rem", color: "var(--text-dim)", marginBottom: "8px",
                        textTransform: "uppercase", letterSpacing: "0.08em"
                    }}>Recent Autonomous Activity</p>
                    <div style={{ display: "flex", gap: "10px", flexWrap: "wrap" }}>
                        {status.recent_actions.slice(0, 3).map((log, i) => (
                            <div key={i} style={{
                                background: "var(--accent-soft)", padding: "6px 12px",
                                borderRadius: "8px", fontSize: "0.8rem", color: "var(--text)"
                            }}>
                                Processed {log.issues_processed} issues · {new Date(log.timestamp).toLocaleTimeString()}
                            </div>
                        ))}
                    </div>
                </div>
            )}
        </div>
    );
};

export default AutonomousAgentStatus;
