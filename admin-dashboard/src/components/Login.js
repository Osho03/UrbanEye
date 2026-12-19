import { useState, useEffect } from "react";
import api from "../services/api";
import { useNavigate } from "react-router-dom";

const Login = ({ onLogin }) => {
    const [username, setUsername] = useState("");
    const [password, setPassword] = useState("");
    const [error, setError] = useState("");
    const [submitting, setSubmitting] = useState(false);
    const navigate = useNavigate();

    useEffect(() => {
        // Pre-warm Render backend while the user types credentials
        api.warmUp().catch(() => {});
    }, []);

    const handleSubmit = async (e) => {
        e.preventDefault();
        if (submitting) return;
        setError("");
        setSubmitting(true);

        try {
            const res = await api.login(username, password);

            if (res.data.success) {
                // Prefetch dashboard stats in background while navigating
                api.getStats()
                    .then((statsRes) => {
                        try {
                            sessionStorage.setItem("ue_stats_cache", JSON.stringify(statsRes.data));
                        } catch (_) {}
                    })
                    .catch(() => {});
                onLogin(res.data.token);
                navigate("/dashboard");
            }
        } catch (err) {
            setError(err.response?.data?.message || "Login failed. Check credentials.");
        } finally {
            setSubmitting(false);
        }
    };

    return (
        <div className="login-container">
            <div className="login-box paper">
                <h2 style={{ textAlign: "center", marginBottom: "2rem" }}>UrbanEye Admin</h2>

                {error && (
                    <div style={{
                        background: "var(--accent-soft)",
                        color: "var(--ink)",
                        border: "1px solid var(--line)",
                        padding: "0.75rem",
                        borderRadius: "10px",
                        marginBottom: "1rem",
                        textAlign: "center"
                    }}>
                        {error}
                    </div>
                )}

                <form onSubmit={handleSubmit} className="login-form">
                    <div className="form-group">
                        <label>Username</label>
                        <input
                            type="text"
                            value={username}
                            onChange={(e) => setUsername(e.target.value)}
                            placeholder="Enter username"
                        />
                    </div>

                    <div className="form-group">
                        <label>Password</label>
                        <input
                            type="password"
                            value={password}
                            onChange={(e) => setPassword(e.target.value)}
                            placeholder="Enter password"
                        />
                    </div>

                    <button type="submit" className="login-btn" disabled={submitting}>
                        {submitting ? "Connecting to server..." : "Login to Dashboard"}
                    </button>
                </form>

                <p style={{ textAlign: "center", marginTop: "1rem", color: "var(--text-dim)", fontSize: "0.9rem" }}>
                    Authorized personnel only
                </p>
            </div>
        </div>
    );
};

export default Login;
