"""Fire N concurrent requests at /slow (each takes ~2s inside Lambda) and count the results.

    python scripts/load.py 5      # below the account limit -> all 200
    python scripts/load.py 50     # above it -> watch the 429/503s appear

Uses only the standard library on purpose.
"""
import os
import sys
import time
import urllib.error
import urllib.request
from collections import Counter
from concurrent.futures import ThreadPoolExecutor

URL = os.environ.get("API_URL", "").rstrip("/") + "/slow"
N = int(sys.argv[1]) if len(sys.argv) > 1 else 20


def call(_):
    try:
        with urllib.request.urlopen(URL, timeout=30) as r:
            return r.status
    except urllib.error.HTTPError as e:
        return e.code
    except Exception as e:
        return type(e).__name__


if not os.environ.get("API_URL"):
    sys.exit("run 'source scripts/env.sh' first")

started = time.time()
with ThreadPoolExecutor(max_workers=N) as pool:
    results = Counter(pool.map(call, range(N)))
print(f"{N} concurrent requests in {time.time() - started:.1f}s -> {dict(results)}")
