ALL = ["users.read", "users.manage", "reports.read", "reports.manage", "evidence.read", "threats.read", "threats.manage",
       "rules.manage", "alerts.write", "alerts.publish", "courses.manage", "contacts.manage", "ai.manage", "feeds.manage",
       "settings.manage", "audit.read", "system.read", "stats.read", "orgs.manage", "referrals.manage"]

ROLES: dict[str, tuple[str, list[str]]] = {
    "super_admin": ("Full access, including roles and settings", ALL),
    "admin": ("Runs the platform", [p for p in ALL if p != "settings.manage"]),
    "security_analyst": ("Reviews reports, threats and alerts", [
        "reports.read", "reports.manage", "evidence.read", "threats.read", "threats.manage", "rules.manage",
        "alerts.write", "alerts.publish", "stats.read"]),
    "incident_responder": ("Handles citizen reports", ["reports.read", "reports.manage", "evidence.read", "threats.read",
                                                        "referrals.manage", "stats.read"]),
    "threat_analyst": ("Maintains threat intelligence", ["threats.read", "threats.manage", "feeds.manage", "alerts.write",
                                                         "stats.read"]),
    "content_editor": ("Edits courses and drafts alerts", ["courses.manage", "alerts.write", "stats.read"]),
    "institutional_analyst": ("Works inside a member organization", ["stats.read"]),
    "auditor": ("Read-only oversight", ["audit.read", "system.read", "stats.read"]),
}
