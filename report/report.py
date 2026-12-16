"""Report job — runs as a container (locally with `docker run`, or on ECS Fargate).

Story: in production this job scans months of check history and takes ~40 minutes.
That breaks Lambda's 30-minute ceiling, so we package it as a container instead.
(Here it finishes in seconds; SIMULATED_WORK_SECONDS lets you make it "heavy".)

Config comes ONLY from environment variables — the image is identical everywhere.
"""
import html
import os
import time
from datetime import datetime, timezone

import boto3

TABLE_NAME = os.environ["TABLE_NAME"]
BUCKET = os.environ["REPORTS_BUCKET"]
SIMULATED_WORK_SECONDS = int(os.environ.get("SIMULATED_WORK_SECONDS", "0"))
# boto3 reads only AWS_DEFAULT_REGION. Fargate sets both, `docker run -e AWS_REGION` sets only this one.
REGION = os.environ.get("AWS_REGION") or os.environ.get("AWS_DEFAULT_REGION")
AWS = boto3.Session(region_name=REGION)


def main():
    print(f"report job started on host={os.uname().nodename}")
    sites = AWS.resource("dynamodb").Table(TABLE_NAME).scan().get("Items", [])

    if SIMULATED_WORK_SECONDS:
        print(f"simulating heavy work for {SIMULATED_WORK_SECONDS}s ...")
        time.sleep(SIMULATED_WORK_SECONDS)

    rows = []
    for s in sorted(sites, key=lambda s: s["url"]):
        total = int(s.get("checks_total", 0))
        up = int(s.get("checks_up", 0))
        uptime = f"{100 * up / total:.1f}%" if total else "—"
        avg_ms = f"{int(s.get('latency_ms_total', 0)) // total} ms" if total else "—"
        rows.append(
            f"<tr><td>{html.escape(s['url'])}</td><td>{s.get('status', '?')}</td>"
            f"<td>{uptime}</td><td>{avg_ms}</td><td>{total}</td></tr>"
        )

    now = datetime.now(timezone.utc)
    page = f"""<!doctype html><meta charset="utf-8"><title>Uptime report</title>
<style>body{{font-family:system-ui;margin:2rem}}td,th{{padding:.4rem 1rem;border-bottom:1px solid #ddd}}</style>
<h1>Uptime report</h1><p>Generated {now:%Y-%m-%d %H:%M} UTC on <code>{html.escape(os.uname().nodename)}</code></p>
<table><tr><th>URL</th><th>Status</th><th>Uptime</th><th>Avg latency</th><th>Checks</th></tr>
{''.join(rows) or '<tr><td colspan=5>No sites yet</td></tr>'}</table>"""

    key = f"reports/{now:%Y%m%d-%H%M%S}.html"
    s3 = AWS.client("s3")
    s3.put_object(Bucket=BUCKET, Key=key, Body=page.encode(), ContentType="text/html")
    print(f"wrote s3://{BUCKET}/{key} ({len(sites)} sites)")


if __name__ == "__main__":
    main()
