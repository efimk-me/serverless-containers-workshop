"""Checker Lambda — triggered by an EventBridge Scheduler every 5 minutes.

For every site in the table: send an HTTP request, record UP/DOWN and latency,
and when the status CHANGES, publish a domain event to EventBridge.
The checker does not know (or care) who listens to those events.
"""
import json
import os
import time
import urllib.error
import urllib.request
from datetime import datetime, timezone

import boto3

TABLE = boto3.resource("dynamodb").Table(os.environ["TABLE_NAME"])
EVENTS = boto3.client("events")
EVENT_SOURCE = "uptime.monitor"


def probe(url):
    """Return (is_up, latency_ms, detail)."""
    started = time.time()
    try:
        req = urllib.request.Request(url, headers={"User-Agent": "uptime-monitor-workshop"})
        with urllib.request.urlopen(req, timeout=5) as resp:
            ok = resp.status < 500
            detail = f"HTTP {resp.status}"
    except urllib.error.HTTPError as e:
        ok, detail = e.code < 500, f"HTTP {e.code}"
    except Exception as e:  # DNS failure, timeout, TLS error...
        ok, detail = False, type(e).__name__
    return ok, int((time.time() - started) * 1000), detail


def publish(detail_type, site, detail):
    EVENTS.put_events(Entries=[{
        "Source": EVENT_SOURCE,
        "DetailType": detail_type,
        "Detail": json.dumps({"id": site["id"], "url": site["url"], "detail": detail}),
    }])


def handler(_event, _context):
    sites = TABLE.scan().get("Items", [])
    for site in sites:
        is_up, latency_ms, detail = probe(site["url"])
        new_status = "UP" if is_up else "DOWN"
        old_status = site.get("status", "UNKNOWN")

        TABLE.update_item(
            Key={"id": site["id"]},
            UpdateExpression=(
                "SET #s = :s, last_checked = :t, last_detail = :d, last_latency_ms = :l "
                "ADD checks_total :one, checks_up :up, latency_ms_total :l"
            ),
            ExpressionAttributeNames={"#s": "status"},
            ExpressionAttributeValues={
                ":s": new_status,
                ":t": datetime.now(timezone.utc).isoformat(timespec="seconds"),
                ":d": detail,
                ":l": latency_ms,
                ":one": 1,
                ":up": 1 if is_up else 0,
            },
        )

        if new_status == "DOWN" and old_status != "DOWN":
            publish("SiteDown", site, detail)
        elif new_status == "UP" and old_status == "DOWN":
            publish("SiteRecovered", site, detail)

        print(json.dumps({"url": site["url"], "status": new_status, "latency_ms": latency_ms}))

    return {"checked": len(sites)}
