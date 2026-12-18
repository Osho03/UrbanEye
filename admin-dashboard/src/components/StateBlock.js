import React from "react";

const STYLES = {
    loading: { color: "var(--text-dim)", border: "var(--line)" },
    empty: { color: "var(--text)", border: "var(--line)" },
    error: { color: "var(--accent-ink)", border: "rgba(226,84,84,0.45)" },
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
