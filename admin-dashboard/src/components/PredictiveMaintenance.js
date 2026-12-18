import { useState, useEffect } from "react";
import api from "../services/api";
import StateBlock from "./StateBlock";

const PredictiveMaintenance = () => {
    const [hotspots, setHotspots] = useState([]);
    const [loading, setLoading] = useState(true);
    const [error, setError] = useState(false);

    const fetchHotspots = async (showLoading = false) => {
        if (showLoading) { setLoading(true); setError(false); }
        try {
            const res = await api.getHotspots();
            setHotspots(res.data);
            setError(false);
            setLoading(false);
        } catch (err) {
            console.error("Error fetching hotspots:", err);
            setError(true);
            setLoading(false);
        }
    };

    useEffect(() => {
        fetchHotspots(true);
        const interval = setInterval(() => fetchHotspots(false), 30000);
        return () => clearInterval(interval);
    }, []);

    if (loading) return <StateBlock variant="loading" />;
    if (error) return <StateBlock variant="error" onRetry={() => fetchHotspots(true)} />;

    if (hotspots.length === 0) {
        return (
            <div className="card" style={{ borderLeft: "4px solid var(--accent)" }}>
                <h3 style={{ marginTop: 0, fontSize: "0.85rem", color: "var(--accent-ink)", textTransform: "uppercase", letterSpacing: "0.08em" }}>
                    Predictive AI
                </h3>
                <p style={{ color: "var(--text-dim)", margin: 0 }}>No critical hotspots detected. City maintenance is stable.</p>
            </div>
        );
    }

    return (
        <div className="card" style={{ borderLeft: "4px solid var(--accent)", background: "var(--accent-soft)" }}>
            <h3 style={{
                marginTop: 0, color: "var(--accent-ink)", display: "flex",
                alignItems: "center", gap: "10px", flexWrap: "wrap",
                fontSize: "0.85rem", textTransform: "uppercase", letterSpacing: "0.08em"
            }}>
                Predictive Maintenance Required
                <span className="badge badge-pending">{hotspots.length} Zones</span>
            </h3>

            <div style={{ display: "flex", flexDirection: "column", gap: "1rem" }}>
                {hotspots.map((hotspot, index) => (
                    <div key={index} style={{
                        background: "var(--surface-strong)", padding: "1rem",
                        borderRadius: "10px", border: "1px solid var(--line)"
                    }}>
                        <h4 style={{ margin: "0 0 0.5rem 0", color: "var(--accent-ink)" }}>
                            {hotspot.recommendation}
                        </h4>
                        <div style={{ fontSize: "0.9rem", color: "var(--text-dim)" }}>
                            <p style={{ margin: "0.25rem 0" }}>
                                <strong style={{ color: "var(--text)" }}>Density:</strong> {hotspot.count} issues within {hotspot.radius}m
                            </p>
                            <p style={{ margin: "0.25rem 0" }}>
                                <strong style={{ color: "var(--text)" }}>Location:</strong> {hotspot.center.lat.toFixed(5)}, {hotspot.center.lon.toFixed(5)}
                            </p>
                            <div style={{ marginTop: "0.5rem", display: "flex", gap: "0.5rem", flexWrap: "wrap" }}>
                                {Object.entries(hotspot.types).map(([type, count]) => (
                                    <span key={type} className="badge" style={{ background: "var(--surface-strong)", color: "var(--text)" }}>
                                        {count} {type}
                                    </span>
                                ))}
                            </div>
                        </div>
                    </div>
                ))}
            </div>
        </div>
    );
};

export default PredictiveMaintenance;
