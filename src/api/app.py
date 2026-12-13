"""API Lambda — one function behind several API Gateway routes.

Routes:
  GET  /health   public, no API key  -> used to observe cold starts
  GET  /slow     public, sleeps 2s   -> used to observe concurrency/throttling
  GET  /sites    API key required    -> list monitored sites
  POST /sites    API key required    -> add a site {"url": "https://..."}
"""
import json
import os
import time
import uuid
from urllib.parse import urlparse

import boto3

# Everything at module level runs ONCE per execution environment (the "init" phase).
# This is the part you pay for on a cold start — and the part you reuse on a warm one.
INIT_AT = time.time()
TABLE = boto3.resource("dynamodb").Table(os.environ["TABLE_NAME"])
INVOCATIONS = 0  # survives between warm invocations of the same instance


def _response(status, body):
    return {
        "statusCode": status,
        "headers": {"Content-Type": "application/json"},
        "body": json.dumps(body, default=str),
    }


def health(_event):
    return _response(200, {
        "ok": True,
        "instance_age_seconds": round(time.time() - INIT_AT, 1),
        "invocations_on_this_instance": INVOCATIONS,
    })


def slow(_event):
    time.sleep(2)  # simulates a slow downstream dependency
    return _response(200, {"slept": 2})


def list_sites(_event):
    items = TABLE.scan().get("Items", [])
    return _response(200, {"sites": items})


def add_site(event):
    try:
        url = json.loads(event.get("body") or "{}")["url"]
    except (ValueError, KeyError):
        return _response(400, {"error": 'body must be JSON: {"url": "https://..."}'})
    if urlparse(url).scheme not in ("http", "https"):
        return _response(400, {"error": "url must start with http:// or https://"})

    item = {"id": str(uuid.uuid4())[:8], "url": url, "status": "UNKNOWN"}
    TABLE.put_item(Item=item)
    return _response(201, item)


ROUTES = {
    ("GET", "/health"): health,
    ("GET", "/slow"): slow,
    ("GET", "/sites"): list_sites,
    ("POST", "/sites"): add_site,
}


def handler(event, _context):
    global INVOCATIONS
    INVOCATIONS += 1
    route = ROUTES.get((event.get("httpMethod"), event.get("resource")))
    if route is None:
        return _response(404, {"error": "not found"})
    return route(event)
