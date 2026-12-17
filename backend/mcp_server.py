"""UrbanEye MCP server - read-only bridge to the existing backend."""
import json
import sys
from contextlib import redirect_stdout

from bson import ObjectId, json_util
from mcp.server.mcpserver import MCPServer

with redirect_stdout(sys.stderr):
    from config import db, issues_collection

server = MCPServer("urbaneye")


def _clean(value):
    return json.loads(json_util.dumps(value))


def _type_name(value):
    if isinstance(value, dict):
        return value.get("detected_type") or value.get("primary_guess") or "Unknown"
    return value if isinstance(value, str) else "Unknown"


@server.tool(description="Counts of UrbanEye issues by status, type and severity. Read-only.")
def get_issue_stats() -> dict:
    docs = list(issues_collection.find({}, {"status": 1, "issue_type": 1, "severity_label": 1}))
    by_status, by_type, by_severity = {}, {}, {}
    for doc in docs:
        status = doc.get("status") or "Unknown"
        issue_type = _type_name(doc.get("issue_type"))
        severity = doc.get("severity_label") or "Normal"
        by_status[status] = by_status.get(status, 0) + 1
        by_type[issue_type] = by_type.get(issue_type, 0) + 1
        by_severity[severity] = by_severity.get(severity, 0) + 1
    return {"total": len(docs), "by_status": by_status,
            "by_type": by_type, "by_severity": by_severity}


@server.tool(description="List recent issues by status (Pending, Assigned, In Progress, Resolved). Defaults to Pending.")
def list_issues(status: str = "Pending") -> dict:
    allowed = {"Pending", "Assigned", "In Progress", "Resolved"}
    if status not in allowed:
        return {"error": "Unknown status", "allowed": sorted(allowed)}
    query = {"status": status}
    issues = list(issues_collection.find(
        query,
        {"status": 1, "issue_type": 1, "severity_label": 1,
         "latitude": 1, "longitude": 1, "reported_by": 1,
         "assigned_department": 1, "created_at": 1},
    ).sort("created_at", -1).limit(25))
    for issue in issues:
        issue["issue_id"] = str(issue.pop("_id", ""))
        if "issue_type" in issue:
            issue["issue_type"] = _type_name(issue["issue_type"])
    return {"status": status, "total": issues_collection.count_documents(query),
            "returned": len(issues), "issues": _clean(issues)}


@server.tool(description="Status and assignment of one issue by its MongoDB id.")
def get_issue_status(issue_id: str) -> dict:
    try:
        oid = ObjectId(issue_id)
    except Exception:
        return {"error": "Invalid issue id"}
    doc = issues_collection.find_one(
        {"_id": oid},
        {"status": 1, "issue_type": 1, "assigned_department": 1,
         "created_at": 1, "admin_remarks": 1, "_id": 0},
    )
    return _clean(doc) if doc else {"error": "Issue not found"}


@server.tool(description="Reports submitted by one citizen. Requires the user's MongoDB id.")
def get_user_reports(user_id: str) -> dict:
    try:
        oid = ObjectId(user_id)
    except Exception:
        return {"error": "Invalid user id"}
    user = db["users"].find_one({"_id": oid}, {"name": 1, "email": 1})
    if not user:
        return {"error": "User not found"}
    issues = list(issues_collection.find(
        {"$or": [{"reported_by": user.get("name")},
                 {"reporter_email": user.get("email")}]},
        {"status": 1, "issue_type": 1, "severity_label": 1,
         "assigned_department": 1, "created_at": 1},
    ).sort("created_at", -1).limit(25))
    for issue in issues:
        issue["issue_id"] = str(issue.pop("_id", ""))
        if "issue_type" in issue:
            issue["issue_type"] = _type_name(issue["issue_type"])
    return {"count": len(issues), "issues": _clean(issues)}


@server.tool(description="Geographic hotspots of unresolved issues using DBSCAN clustering.")
def find_hotspots() -> list:
    issues = list(issues_collection.find(
        {"status": {"$in": ["Pending", "Assigned", "In Progress"]}},
        {"latitude": 1, "longitude": 1, "issue_type": 1, "severity_label": 1},
    ))
    from ai.hotspot_engine import detect_hotspots
    with redirect_stdout(sys.stderr):
        return detect_hotspots(issues, radius=50, min_count=3)


@server.resource("urbaneye://model/health")
def model_health() -> str:
    from ai.auto_retrain import model_health as health
    with redirect_stdout(sys.stderr):
        return json.dumps(_clean(health()))


@server.prompt()
def triage_complaint(description: str, location: str) -> str:
    return f"""You are an UrbanEye civic triage agent. Assess this complaint.

Complaint: {description}
Location: {location}

Return JSON with: valid_complaint, issue_type, severity_score (1-5),
priority_level, assigned_department, recommended_deadline."""


if __name__ == "__main__":
    server.run("stdio")
