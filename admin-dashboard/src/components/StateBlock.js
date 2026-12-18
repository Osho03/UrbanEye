import React from "react";

const STYLES = {
    loading: { color: "#94a3b8", border: "rgba(148,163,184,0.25)" },
    empty: { color: "#cbd5e1", border: "rgba(203,213,225,0.2)" },
    error: { color: "#fda4af", border: "rgba(244,63,94,0.35)" },
};

const LABELS = {
    loading: "Loading…",
    empty: "No data yet",
    error: "Backend offline — retry",
};

const StateBlock = ({ variant, onRetry, message }) => {
    const style = STYLES[variant] || STYLES.loading;
    return (
        <div className="card" style={{
            display: "flex", alignItems: "center", justifyContent: "space-between",
            gap: "1rem", flexWrap: "wrap", padding: "1.5rem", borderRadius: "16px",
            background: "rgba(255,255,255,0.06)",
            border: `1px solid ${style.border}`,
            boxShadow: "0 8px 32px rgba(0,0,0,0.18)",
            color: style.color, fontSize: "0.9rem"
        }}>
            <span>{message || LABELS[variant]}</span>
            {variant === "error" && onRetry && (
                <button onClick={onRetry} className="btn btn-primary">Retry</button>
            )}
        </div>
    );
};

export default StateBlock;
