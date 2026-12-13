"""Notifier Lambda — subscribed to SiteDown / SiteRecovered events via an EventBridge rule.

In a real system this would page someone (Slack, PagerDuty, SMS).
Here it just logs, so we can see the event arrive in CloudWatch Logs.
Adding a second consumer later (e.g. an incident ticket creator) needs ZERO changes
in the checker — that is the point of the event bus.
"""
import json


def handler(event, _context):
    site = event["detail"]
    icon = "🔴" if event["detail-type"] == "SiteDown" else "🟢"
    print(json.dumps({
        "alert": f"{icon} {event['detail-type']}: {site['url']} ({site['detail']})",
        "event_id": event["id"],
        "time": event["time"],
    }, ensure_ascii=False))
