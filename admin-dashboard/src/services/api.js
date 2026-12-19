import axios from "axios";

const API_URL = process.env.REACT_APP_API_URL;

if (!API_URL) {
    console.error("[api] REACT_APP_API_URL is missing. Set it in admin-dashboard/.env");
}

const MEDIA_BASE = (API_URL || "").replace(/\/api\/?$/, "");

export const streamUrl = `${API_URL || ""}/analytics/stream`;

export function mediaUrl(path) {
    if (!path) return `${MEDIA_BASE}/uploads/__missing__`;
    if (/^https?:\/\//i.test(path)) return path;
    return `${MEDIA_BASE}/${String(path).replace(/\\/g, "/").replace(/^\/+/, "")}`;
}

export function missingImageUrl() {
    return `${MEDIA_BASE}/uploads/__missing__`;
}

const http = axios.create({
    baseURL: API_URL,
    timeout: 120000,
});

http.interceptors.request.use((config) => {
    const token = localStorage.getItem("adminToken");
    if (token) {
        config.headers.Authorization = `Bearer ${token}`;
    }
    return config;
});

http.interceptors.response.use(
    (response) => response,
    (error) => {
        if (error.response && error.response.status === 401) {
            localStorage.removeItem("adminToken");
        }
        return Promise.reject(error);
    }
);

export const api = {
    warmUp: () => http.get("/health", { timeout: 60000 }),
    login: (username, password) => http.post("/admin/login", { username, password }),

    getStats: () => http.get("/analytics/stats"),
    getIssues: () => http.get("/admin/issues"),
    getIssue: (id) => http.get(`/admin/issues/${id}`),
    getAiSummary: (id) => http.get(`/issues/${id}/ai-summary`),
    verifyIssue: (id, payload) => http.post(`/admin/issues/${id}/verify`, payload),
    updateStatus: (id, payload) => http.post(`/admin/issues/${id}/status`, payload),

    generateSummary: (id) => http.post(`/admin/issues/${id}/summary/generate`),
    generateVoice: (id, voice) => http.post(`/admin/issues/${id}/voice/generate`, { voice }),
    getRecommendation: (id) => http.get(`/admin/issues/${id}/ai-recommendation`),

    getReviewQueue: (limit = 12) => http.get(`/admin/review-queue?limit=${limit}`),
    decideReview: (id, body) => http.post(`/admin/review-queue/${id}`, body),
    reconcileUploads: (commit) => commit
        ? http.post("/admin/ml/reconcile-uploads")
        : http.get("/admin/ml/reconcile-uploads"),
    retrain: () => http.post("/admin/ml/retrain"),

    getModelHealth: () => http.get("/analytics/model-health"),
    startBenchmark: () => http.post("/analytics/benchmark"),
    getAgentStatus: () => http.get("/admin/autonomous/status"),
    triggerAgent: () => http.post("/admin/autonomous/trigger"),
    getAnomalies: () => http.get("/analytics/anomalies"),
    getHotspots: () => http.get("/analytics/hotspots"),
    getPatterns: () => http.get("/analytics/patterns"),
    getTrends: (days, granularity) => http.get("/analytics/trends", {
        params: { days, granularity },
    }),
};

export default api;
