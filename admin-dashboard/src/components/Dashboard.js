import { useState, useEffect } from "react";
import api from "../services/api";
import {
    Chart as ChartJS,
    ArcElement,
    Tooltip,
    Legend,
    CategoryScale,
    LinearScale,
    BarElement,
    Title
} from "chart.js";
import { Doughnut, Bar } from "react-chartjs-2";
import PredictiveMaintenance from "./PredictiveMaintenance";
import AutonomousAgentStatus from "./AutonomousAgentStatus";
import SeasonalPatterns from "./SeasonalPatterns";
import AIModelHealth from "./AIModelHealth";
import LiveFeed from "./LiveFeed";
import TrendCharts from "./TrendCharts";
import AnomalyAlerts from "./AnomalyAlerts";
import StateBlock from "./StateBlock";

ChartJS.register(
    ArcElement,
    Tooltip,
    Legend,
    CategoryScale,
    LinearScale,
    BarElement,
    Title
);

const readCachedStats = () => {
    try {
        const raw = sessionStorage.getItem("ue_stats_cache");
        return raw ? JSON.parse(raw) : null;
    } catch (_) {
        return null;
    }
};

const Dashboard = () => {
    const initialStats = readCachedStats();
    const [stats, setStats] = useState(initialStats);
    const [loading, setLoading] = useState(!initialStats);
    const [error, setError] = useState(false);
    const [refreshTrigger, setRefreshTrigger] = useState(0);

    useEffect(() => {
        fetchStats(!initialStats);
        const interval = setInterval(() => fetchStats(false), 10000);
        return () => clearInterval(interval);
        // eslint-disable-next-line react-hooks/exhaustive-deps
    }, []);

    const fetchStats = async (showLoading = false) => {
        if (showLoading) { setLoading(true); setError(false); }
        try {
            const res = await api.getStats();
            setStats(res.data);
            try {
                sessionStorage.setItem("ue_stats_cache", JSON.stringify(res.data));
            } catch (_) {}
            setError(false);
            setLoading(false);
        } catch (err) {
            console.error("Error fetching stats:", err);
            if (!stats) setError(true);
            setLoading(false);
        }
    };

    const resolutionRate = stats && stats.total > 0 ? ((stats.resolved / stats.total) * 100).toFixed(1) : 0;
    const resolutionData = stats ? {
        labels: ["Resolved", "Unresolved"],
        datasets: [{
            data: [stats.resolved, stats.total - stats.resolved],
            backgroundColor: ["#FF806A", "#5A2029"],
            borderWidth: 0,
            cutout: "75%"
        }]
    } : null;

    const deptLabels = Object.keys(stats?.by_dept || {});
    const deptValues = Object.values(stats?.by_dept || {});
    const deptData = {
        labels: deptLabels,
        datasets: [{
            label: "Active Tickets",
            data: deptValues,
            backgroundColor: "#E25454",
            borderRadius: 4
        }]
    };

    const sevLabels = Object.keys(stats?.by_severity || {});
    const sevValues = Object.values(stats?.by_severity || {});
    const severityData = {
        labels: sevLabels,
        datasets: [{
            label: "Count",
            data: sevValues,
            backgroundColor: ["#A52E36", "#E25454", "#FF806A", "#7A3A40"],
            borderRadius: 4
        }]
    };

    const gridStyle = "rgba(53,16,22,0.08)";

    return (
        <div style={{ paddingBottom: "2rem", minWidth: 0 }}>
            <div className="header paper" style={{ marginBottom: "2rem" }}>
                <div>
                    <h1>City Manager's Dashboard</h1>
                    <p>Real-time overview of city infrastructure health</p>
                </div>
                <button onClick={() => { fetchStats(true); setRefreshTrigger((n) => n + 1); }} className="btn btn-primary">Refresh Data</button>
            </div>

            <AnomalyAlerts />
            <LiveFeed />
            <AutonomousAgentStatus />
            <AIModelHealth />

            <div style={{ marginBottom: "2rem" }}>
                <PredictiveMaintenance />
            </div>

            {loading && !stats ? (
                <StateBlock variant="loading" />
            ) : error && !stats ? (
                <StateBlock variant="error" onRetry={() => fetchStats(true)} />
            ) : !stats ? (
                <StateBlock variant="empty" />
            ) : (
                <>

            <div className="kpi-grid">
                <div className="card paper">
                    <h3 style={{
                        fontSize: "0.78rem", textTransform: "uppercase", color: "var(--text-dim)",
                        margin: 0, letterSpacing: "0.08em", fontWeight: 700
                    }}>Total Reports</h3>
                    <div className="stat-value" style={{ fontSize: "2.5rem", fontWeight: 800, color: "var(--text)", marginTop: "1rem" }}>
                        {stats.total.toLocaleString()}
                    </div>
                </div>

                <div className="card paper" style={{
                    display: "flex", flexDirection: "column", alignItems: "center"
                }}>
                    <h3 style={{
                        width: "100%", fontSize: "0.78rem", textTransform: "uppercase",
                        color: "var(--text-dim)", margin: 0, letterSpacing: "0.08em", fontWeight: 700
                    }}>Resolution Efficiency</h3>
                    <div style={{ width: "120px", height: "120px", marginTop: "1rem", position: "relative" }}>
                        <Doughnut
                            data={resolutionData}
                            options={{ maintainAspectRatio: false, plugins: { legend: { display: false }, tooltip: { enabled: false } } }}
                        />
                        <div style={{
                            position: "absolute", top: "50%", left: "50%", transform: "translate(-50%, -50%)",
                            fontSize: "1.5rem", fontWeight: 700, color: "var(--text)"
                        }}>{resolutionRate}%</div>
                    </div>
                </div>

                <div className="card paper" style={{ borderLeft: "4px solid var(--accent)" }}>
                    <h3 style={{
                        fontSize: "0.78rem", textTransform: "uppercase", color: "var(--ink)",
                        margin: 0, fontWeight: 700, letterSpacing: "0.05em"
                    }}>Attention Required</h3>
                    <div style={{ marginTop: "1.2rem", display: "flex", alignItems: "baseline", gap: "6px" }}>
                        <span style={{ fontSize: "2.5rem", fontWeight: 700, color: "var(--accent)" }}>{stats.pending}</span>
                        <span style={{ color: "var(--text-dim)", fontSize: "0.85rem" }}>issues pending</span>
                    </div>
                    <div style={{ marginTop: "1rem", height: "6px", background: "var(--accent-soft)", borderRadius: "3px" }}>
                        <div style={{
                            width: `${(stats.pending / (stats.total || 1)) * 100}%`,
                            height: "100%",
                            background: "linear-gradient(90deg, #E25454, #FF806A)",
                            borderRadius: "3px"
                        }} />
                    </div>
                </div>
            </div>

            <div className="charts-grid">
                <div className="card">
                    <h3 style={{ margin: "0 0 1.5rem 0", fontSize: "1rem", fontWeight: 600 }}>Department Workload</h3>
                    <div style={{ height: "250px", minWidth: 0 }}>
                        <Bar
                            data={deptData}
                            options={{
                                responsive: true,
                                maintainAspectRatio: false,
                                scales: {
                                    y: { beginAtZero: true, grid: { borderDash: [2, 4], color: gridStyle }, ticks: { color: "#7A3A40" } },
                                    x: { grid: { display: false }, ticks: { color: "#7A3A40" } }
                                },
                                plugins: { legend: { display: false } }
                            }}
                        />
                    </div>
                </div>

                <div className="card">
                    <h3 style={{ margin: "0 0 1.5rem 0", fontSize: "1rem", fontWeight: 600 }}>Issues by Severity</h3>
                    <div style={{ height: "250px", minWidth: 0 }}>
                        <Bar
                            data={severityData}
                            options={{
                                indexAxis: "y",
                                responsive: true,
                                maintainAspectRatio: false,
                                scales: {
                                    x: { beginAtZero: true, grid: { borderDash: [2, 4], color: gridStyle }, ticks: { color: "#7A3A40" } },
                                    y: { grid: { display: false }, ticks: { color: "#7A3A40" } }
                                },
                                plugins: { legend: { display: false } }
                            }}
                        />
                    </div>
                </div>

                <SeasonalPatterns refreshTrigger={refreshTrigger} />
                <TrendCharts refreshTrigger={refreshTrigger} />
            </div>
                </>
            )}
        </div>
    );
};

export default Dashboard;
