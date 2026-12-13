# Stage 1: API + Lambda <span class="time-badge">30 min</span>

**The question:** how do you expose logic to the world, who's allowed to call it, and what happens when many callers arrive at once?

```mermaid
flowchart LR
    U([curl]) -->|"/health, /slow (public)"| APIGW[API Gateway<br/>REST API]
    U -->|"/sites + x-api-key"| APIGW
    APIGW --> L[λ api<br/>one function, 4 routes]
    L --> D[(DynamoDB<br/>sites)]
```

## Decisions in this stage

!!! adr "Decision 1.1: REST API with an API key"

    | | |
    |---|---|
    | **We chose** | API Gateway REST API, with an API key and a usage plan |
    | **Alternatives** | HTTP API with JWT (Cognito) · Lambda Function URL |
    | **Why** | API key + usage plan is the simplest way to show "who's calling me, and how much". No user system needed |
    | **The cost** | REST is ~3.5× the price of HTTP API. **An API key is not authentication**: it identifies a client for quotas. A leaked key is a leaked password with no expiry |
    | **When we'd choose differently** | End users → HTTP API + JWT. Internal service-to-service on AWS → IAM auth. One simple webhook endpoint → Function URL |

!!! adr "Decision 1.2: One function for all routes"

    | | |
    |---|---|
    | **We chose** | One Lambda (`api`) that routes between 4 routes itself |
    | **Alternatives** | A separate function per route |
    | **Why** | Fewer cold starts (one warm environment serves every route), fewer resources to manage, one deploy |
    | **The cost** | Shared permissions: even `/health` gets write access to the table. All routes share memory, timeout and concurrency. One slow route can starve the rest |
    | **When we'd choose differently** | Routes with very different needs (one needs 3GB and 60 seconds), different teams, or strict security requirements |

!!! adr "Decision 1.3: DynamoDB"

    | | |
    |---|---|
    | **We chose** | DynamoDB with small provisioned capacity (2/2) |
    | **Alternatives** | RDS (Postgres) · DynamoDB on-demand |
    | **Why** | No connections to manage (Lambda + RDS = a connection-pool problem), scales with Lambda, 25 units free forever |
    | **The cost** | No JOINs and no flexible queries. Access patterns must be designed up front. The `scan` we use won't hold up at a million sites |
    | **When we'd choose differently** | Relational data and ad-hoc reports → RDS / Aurora. Unpredictable traffic → on-demand |

!!! adr "Decision 1.4: arm64 and 256MB"

    | | |
    |---|---|
    | **We chose** | Graviton (arm64), 256MB |
    | **Why** | arm64 is ~20% cheaper per GB-second. In Lambda, memory also buys CPU, so 256MB shortens init compared to 128MB |
    | **The cost** | Dependencies with native code need an arm64 build |

## 1. Read the template (2 min)

Open [`templates/01-api.yaml`](https://github.com/having-fun-serverless/serverless-containers-workshop/blob/main/templates/01-api.yaml).
Don't read the function code. Read the **wiring**: who triggers whom, and what each piece is allowed to do.

- Where is it defined that the key is required? Where is it defined that it's **not** required?
- Why is there a `DynamoDBCrudPolicy` on one table, and not access to all of DynamoDB?

## 2. Deploy

```bash
sam build -t templates/01-api.yaml
sam deploy
```

When SAM shows the **changeset**, stop and count.

!!! question "How many resources did we write, and how many get created?"
    We wrote 3 resources. The changeset has more than 15.
    SAM created roles, permissions, a stage, a deployment, a usage plan and an API key for us.
    That's the power of high-level IaC, and also its danger: **what you can't see is hard to debug**.

Confirm with `y`. While it runs (~2 minutes), open **CloudFormation → Stacks → uptime-monitor → Events** in the console.

## 3. Try the API

```bash
source scripts/env.sh
```

```bash
curl -s $API_URL/health
```

```bash
# without a key
curl -s $API_URL/sites
```

!!! question "What did you get, and who returned it?"
    `403 Forbidden`. The Lambda **didn't run at all**. API Gateway rejected the request before it reached the code, so we didn't pay for Lambda either.

```bash
# with a key: add a live site and a dead one
curl -s -X POST $API_URL/sites -H "x-api-key: $API_KEY" -d '{"url": "https://www.google.com"}'
curl -s -X POST $API_URL/sites -H "x-api-key: $API_KEY" -d '{"url": "https://this-site-does-not-exist.invalid"}'
curl -s $API_URL/sites -H "x-api-key: $API_KEY"
```

## 4. See a cold start

```bash
scripts/cold-start.sh
```

Look at `instance_age_seconds` and `invocations_on_this_instance`, and at the time of the first call versus the others.

Now let's force new environments. A configuration change throws away all warm environments:

```bash
aws lambda update-function-configuration --function-name $API_FN --memory-size 512 > /dev/null
aws lambda wait function-updated --function-name $API_FN
scripts/cold-start.sh
```

And what Lambda itself reports:

```bash
sam logs --stack-name uptime-monitor -n ApiFunction --start-time '5min ago' | grep "Init Duration"
```

!!! warning "Notice: we just created drift"
    We changed memory by hand. The template still says 256.
    The next deploy will set it back to 256. **The template is the source of truth**, not the console and not the CLI.

## 5. Concurrency and throttling

Remember the number from `check-env.sh`?

```bash
aws lambda get-account-settings --query AccountLimit
```

`/slow` sleeps for 2 seconds. By the formula from the theory part, each call holds a whole environment for 2 seconds.

```bash
python scripts/load.py 5
python scripts/load.py 50
```

=== "My account is limited to 10"

    With 50 concurrent calls you'll see `500` codes next to the `200`s. Those are requests that were dropped because you hit the ceiling of **the whole account**.
    In production, that ceiling is shared by every function. One busy function can take down all the others.

=== "My limit is in the hundreds (or 1000)"

    Everything will pass. Let's simulate a small account with **reserved concurrency** on the function:

    ```bash
    aws lambda put-function-concurrency --function-name $API_FN --reserved-concurrent-executions 3
    python scripts/load.py 20
    aws lambda delete-function-concurrency --function-name $API_FN
    ```

    Expect something like `{500: 17, 200: 3}`: three requests ran, the rest were throttled.

    Reserved concurrency is both a **guarantee** (the function always has capacity) and a **brake** (it can't starve the others, or the DB behind it).

!!! note "Why 500 and not 429?"
    Lambda answers a throttle with 429, but API Gateway (REST) turns any Lambda error into `500 Internal server error` for the client. The client can't tell "you're sending too much" from "the code crashed". That's one more reason to rate limit **at the gateway** (our usage plan), where a real `429` is returned before Lambda runs. See it yourself (the usage plan allows 5/s, burst 10):

    ```bash
    for i in $(seq 40); do curl -s -o /dev/null -w "%{http_code}\n" $API_URL/sites -H "x-api-key: $API_KEY" & done | sort | uniq -c
    ```

In the console: **Lambda → api function → Monitor → Concurrent executions / Throttles**.

## Check yourself

1. The client gets a `403`. Did you pay for Lambda? Why?
2. `/slow` now takes 10 seconds, at 20 requests per second. How much concurrency do you need?
3. The key leaked to GitHub. What's the damage? What would you change in the architecture so it hurts less?
4. Why doesn't API Gateway wait more than 29 seconds by default, and what does that say about the kind of work that fits a synchronous API?

➡️ [On to stage 2](2-events.md)
