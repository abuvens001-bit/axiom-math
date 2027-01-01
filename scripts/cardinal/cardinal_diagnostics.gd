extends RefCounted
class_name CardinalDiagnostics
# Human-readable explanation of CARDINAL decisions for developer/admin inspection.

static func explain(report: Dictionary) -> Dictionary:
    var observation: Dictionary = report.get("observation", {})
    var proposal: Dictionary = report.get("proposal", {})
    var policy: Dictionary = observation.get("policy", {})
    var lines: Array[String] = []
    lines.append("Status: %s" % str(report.get("status", "unknown")))
    if not observation.is_empty():
        lines.append("World tick: %d" % int(observation.get("world_tick", 0)))
        lines.append("Population: %d | players: %d" % [int(observation.get("population", 0)), int(observation.get("active_players", 0))])
        lines.append("Threat capacity: %d | target: %d" % [int(policy.get("capacity_level", 1)), int(policy.get("target_level", 1))])
        lines.append("Readiness: %.2f | resilience: %.2f" % [float(policy.get("readiness", 0.0)), float(policy.get("resilience", 0.0))])
        lines.append("Policy: %s" % str(policy.get("reason", "No policy explanation.")))
    if not proposal.is_empty():
        var spec: Dictionary = proposal.get("specification", {})
        lines.append("Proposal: %s (%s)" % [str(spec.get("title", proposal.get("id", "untitled"))), str(proposal.get("kind", "unknown"))])
        lines.append("World mutation: not executed by CARDINAL foundation.")
    else:
        lines.append("No proposal is currently waiting.")
    return {"summary": "\n".join(lines), "status": str(report.get("status", "unknown")), "proposal_id": str(proposal.get("id", ""))}
