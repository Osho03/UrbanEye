import React, { useState, useEffect, useCallback } from "react";
import api, { mediaUrl, missingImageUrl } from "../services/api";
import StateBlock from "./StateBlock";

const pct = (v) => (typeof v === "number" ? `${Math.round(v * 100)}%` : "--");

const CLASSES = [
    ["pothole", "Pothole"],
    ["garbage", "Garbage"],
    ["drainage", "Drainage"],
    ["streetlight", "Streetlight"],
    ["water_leak", "Water leak"],
    ["sidewalk_damage", "Sidewalk"],
];

const ReviewQueue = () => {
    const [data, setData] = useState(null);
    const [error, setError] = useState(null);
    const [loading, setLoading] = useState(true);
    const [busy, setBusy] = useState(false);
    const [note, setNote] = useState(null);
    const [orphan, setOrphan] = useState(null);
    const [training, setTraining] = useState(false);

    const fetchQueue = useCallback(async (showLoading = false) => {
        if (showLoading) { setLoading(true); setError(null); }
        try {
            const res = await api.getReviewQueue(12);
            if (res.data?.success) {
                setData(res.data);
                setError(null);
            } else {
                setError(res.data?.message || "queue unavailable");
            }
        } catch (err) {
            setError(err.message);
        } finally {
            setLoading(false);
        }
    }, []);

    useEffect(() => {
        fetchQueue(true);
    }, [fetchQueue]);

    const decide = async (issueId, body) => {
        setBusy(true);
        setNote(null);
        try {
            const res = await api.decideReview(issueId, body);
            if (res.data?.success) {
                const extra = res.data.box_note ? ` (${res.data.box_note})` : "";
                setNote({ ok: true, text: `${res.data.message}${extra}` });
                await fetchQueue();
            } else {
                setNote({ ok: false, text: res.data?.message || "review failed" });
            }
        } catch (err) {
            setNote({ ok: false, text: err.message });
        } finally {
            setBusy(false);
        }
    };

    const checkOrphans = async (commit) => {
        setBusy(true);
        setOrphan(null);
        try {
            const res = await api.reconcileUploads(commit);
            setOrphan(res.data);
            if (commit && res.data?.created) await fetchQueue();
        } catch (err) {
            setOrphan({ message: err.message });
        } finally {
            setBusy(false);
        }
    };

    const retrain = async () => {
        setTraining(true);
        setNote(null);
        try {
            const res = await api.retrain();
            const d = res.data?.retrain;
            setNote({
                ok: d?.status === "done",
                text: d?.status === "done"
                    ? `Retrained on ${d.trained_samples} photos (${pct(d.train_accuracy)} train acc) — guard said "${d.decision?.verdict}".`
                    : `Retrain ${d?.status}: ${d?.message || "see server log"}`,
            });
        } catch (err) {
            setNote({ ok: false, text: err.message });
        } finally {
            setTraining(false);
        }
    };

    if (loading) return <StateBlock variant="loading" />;
    if (error) return <StateBlock variant="error" message={`Backend offline — retry (${error})`} onRetry={() => fetchQueue(true)} />;
    if (!data) return <StateBlock variant="empty" />;

    const counts = data.stats?.class_counts || {};
    const rarest = data.stats?.rarest;
    const fullest = Math.max(1, ...Object.values(counts));
    const items = data.items || [];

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
                    }}>Active-Learning Queue · teach the model by reviewing</h3>
                    <p style={{ margin: "6px 0 0", fontSize: "0.88rem", color: "var(--text-dim)" }}>
                        <strong style={{ color: "var(--text)" }}>{data.pending}</strong> photo(s) the AI is least sure about, most uncertain first.
                        Every review lands in the training set immediately.
                    </p>
                </div>
                <div style={{ display: "flex", gap: "8px", flexWrap: "wrap" }}>
                    <button className="btn" disabled={busy} onClick={() => checkOrphans(false)}>
                        Find uncategorised uploads
                    </button>
                    <button className="btn btn-primary" disabled={training} onClick={retrain}>
                        {training ? "Training…" : "Retrain now"}
                    </button>
                </div>
            </div>

            {orphan && (
                <div style={{
                    marginTop: "1rem", padding: "12px 16px", borderRadius: "10px",
                    fontSize: "0.85rem", background: "var(--accent-soft)",
                    border: "1px solid var(--line)", color: "var(--text)"
                }}>
                    <p style={{ margin: 0 }}>{orphan.message}</p>
                    {orphan.found > 0 && (
                        <button className="btn btn-primary" disabled={busy} onClick={() => checkOrphans(true)} style={{ marginTop: "10px" }}>
                            Queue {orphan.found} photo(s) for review
                        </button>
                    )}
                </div>
            )}

            {note && (
                <p style={{
                    marginTop: "1rem", fontSize: "0.85rem", fontWeight: 600,
                    color: note.ok ? "var(--accent-2)" : "#FFB0A5"
                }}>{note.text}</p>
            )}

            <div style={{ marginTop: "1.25rem" }}>
                <p style={{
                    fontSize: "0.72rem", textTransform: "uppercase", color: "var(--text-dim)",
                    margin: "0 0 8px", letterSpacing: "0.08em"
                }}>Training set balance — thin classes surface first</p>
                <div style={{
                    display: "grid", gridTemplateColumns: "repeat(auto-fit, minmax(0, 1fr))", gap: "8px"
                }}>
                    {CLASSES.map(([cls, label]) => {
                        const n = counts[cls] || 0;
                        const thin = n < fullest * 0.75;
                        return (
                            <div key={cls} style={{
                                background: thin ? "var(--accent-soft)" : "var(--surface-strong)",
                                border: `1px solid ${thin ? "var(--accent)" : "var(--line)"}`,
                                borderRadius: "10px", padding: "8px 10px"
                            }}>
                                <p style={{ margin: 0, fontSize: "0.72rem", color: "var(--text-dim)" }}>{label}</p>
                                <p style={{
                                    margin: "3px 0 0", fontSize: "1.05rem", fontWeight: 700,
                                    color: thin ? "var(--accent-2)" : "var(--text)"
                                }}>
                                    {n} {thin && <span style={{ fontSize: "0.7rem" }}>· thin</span>}
                                </p>
                            </div>
                        );
                    })}
                </div>
                {rarest && <p style={{ fontSize: "0.75rem", color: "var(--text-dim)", marginTop: "8px" }}>
                    Weakest class: <strong style={{ color: "var(--text)" }}>{rarest}</strong> ({counts[rarest]} photos).
                    Reviews of doubtful <strong>{rarest}</strong> photos are weighted highest.
                </p>}
            </div>

            {items.length === 0 ? (
                <p style={{ marginTop: "1.25rem", fontSize: "0.9rem", color: "var(--text-dim)" }}>
                    Nothing waiting. Either every upload has been reviewed, or no upload has a photo on disk yet —
                    use <strong>Find uncategorised uploads</strong> above to check.
                </p>
            ) : (
                <div style={{ marginTop: "1.25rem", display: "grid", gap: "12px" }}>
                    {items.map((it) => (
                        <div key={it.issue_id} style={{
                            display: "flex", gap: "1rem", padding: "12px",
                            borderRadius: "12px", background: "var(--surface-strong)",
                            border: "1px solid var(--line)"
                        }}>
                            <img
                                src={mediaUrl(it.detected_image || it.image_path)}
                                alt={it.title || "upload"}
                                onError={(e) => { e.target.onerror = null; e.target.src = missingImageUrl(); }}
                                style={{
                                    width: "128px", height: "128px", objectFit: "cover", borderRadius: "10px",
                                    border: "1px solid var(--line)", flexShrink: 0, background: "var(--bg-deep)"
                                }}
                            />
                            <div style={{ flex: 1, minWidth: 0 }}>
                                <div style={{ display: "flex", justifyContent: "space-between", flexWrap: "wrap", gap: "6px" }}>
                                    <p style={{ margin: 0, fontSize: "0.9rem", fontWeight: 700, color: "var(--text)" }}>
                                        AI says: {it.issue_type === "unknown"
                                            ? <span style={{ color: "var(--accent-ink)" }}>unknown (refused to guess)</span>
                                            : it.issue_type}
                                        {typeof it.confidence === "number" && it.issue_type !== "unknown" &&
                                            <span style={{ fontWeight: 400, color: "var(--text-dim)" }}> · {pct(it.confidence)} confident</span>}
                                    </p>
                                    <p style={{ margin: 0, fontSize: "0.75rem", color: "var(--text-dim)" }}>
                                        priority <strong>{pct(it.priority)}</strong>
                                        {" · "}doubt {pct(it.uncertainty)} · rarity {pct(it.rarity)}
                                    </p>
                                </div>
                                <p style={{ margin: "4px 0 8px", fontSize: "0.78rem", color: "var(--text-dim)" }}>
                                    {it.address || it.title || "no location"} · uploaded {it.created_at ? new Date(it.created_at).toLocaleString() : "unknown"}
                                </p>

                                <div style={{ display: "flex", flexWrap: "wrap", gap: "6px", marginBottom: "10px" }}>
                                    {CLASSES.map(([cls, label]) => (
                                        <button key={cls} className="btn" disabled={busy}
                                            onClick={() => decide(it.issue_id, { action: "relabel", label: cls, keep_box: false })}
                                            title={`Label this photo as ${cls}`}
                                            style={{
                                                background: it.issue_type === cls ? "var(--accent)" : "var(--accent-soft)",
                                                color: it.issue_type === cls ? "var(--text)" : "var(--text-dim)",
                                                border: "1px solid var(--line)", borderRadius: "999px",
                                                padding: "5px 12px", fontSize: "0.75rem", minHeight: 34
                                            }}>
                                            {label}
                                        </button>
                                    ))}
                                </div>

                                <div style={{ display: "flex", flexWrap: "wrap", gap: "8px", alignItems: "center" }}>
                                    {it.issue_type !== "unknown" && (
                                        <button className="btn btn-primary" disabled={busy}
                                            onClick={() => decide(it.issue_id, { action: "confirm" })}>
                                            Keep “{it.issue_type}”
                                        </button>
                                    )}
                                    {it.detections?.length > 0 && (
                                        <button className="btn" disabled={busy}
                                            onClick={() => decide(it.issue_id, { action: "confirm", keep_box: true })}
                                            title="Also export the detector's bounding box as YOLO ground truth">
                                            Keep box too
                                        </button>
                                    )}
                                    <button className="btn btn-danger" disabled={busy}
                                        onClick={() => decide(it.issue_id, { action: "reject" })}>
                                        Not usable
                                    </button>
                                    {it.detections?.length > 0 && (
                                        <span style={{ fontSize: "0.72rem", color: "var(--text-dim)" }}>
                                            boxes drawn: {it.detections.map((d) => `${d.issue_type} ${pct(d.confidence)}`).join(", ")}
                                        </span>
                                    )}
                                </div>
                            </div>
                        </div>
                    ))}
                </div>
            )}
        </div>
    );
};

export default ReviewQueue;
