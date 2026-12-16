# Stage 1: API + Lambda <span class="time-badge">25 min</span>

!!! abstract "🗺️ Zoom out: where we are"
    - **▶ Stage 1 · a user asks for something:** curl → API Gateway → λ api → DynamoDB
    - Stage 2 · nothing asks, it runs on its own: Scheduler → λ checker → Event Bus → λ notifier
    - Stage 3 · a long job: Dockerfile → ECR → Fargate → S3 report

**The question:** how do you put logic on the internet, who's allowed to call it, and what happens when someone calls it too much?

```mermaid
flowchart LR
    U([curl]) -->|"/health (public)"| APIGW[API Gateway<br/>REST API]
    U -->|"/sites + x-api-key"| APIGW
    APIGW --> L[λ api<br/>one function, 3 routes]
    L --> D[(DynamoDB<br/>sites)]
```

!!! danger "Leaving early, or giving up on a stage?"
    Run `scripts/cleanup.sh` before you close the Codespace. It removes everything from every stage, and is safe to run at any point.

## How this works

After every step there's a green **Checkpoint** box showing what you should see.

- **It matches?** Thumbs up, and wait for the rest of the room.
- **It doesn't?** Raise your hand **now**. Don't run the next command: most steps depend on the one before.
- **The AWS console is for looking only.** Don't create anything there. It isn't in the template, so cleanup won't delete it, and it may cost money.

## Decisions in this stage

!!! adr "Decision 1.1: REST API with an API key"

    | | |
    |---|---|
    | **We chose** | API Gateway REST API, with an API key and a usage plan (a set of usage limits) |
    | **Alternatives** | HTTP API with login tokens (JWT, from Cognito) · Lambda Function URL |
    | **Why** | API key + usage plan is the simplest way to show "who's calling me, and how much". No user system needed |
    | **The cost** | REST is ~3.5× the price of HTTP API. **An API key is not a login**: it says which client is calling, for usage limits. A leaked key is a leaked password that never expires |
    | **When we'd choose differently** | End users → HTTP API + JWT. One AWS service calling another → IAM. One simple webhook → Function URL |

!!! adr "Decision 1.2: One function for all routes"

    | | |
    |---|---|
    | **We chose** | One Lambda (`api`) that decides itself which of its 3 routes to run |
    | **Alternatives** | A separate function per route |
    | **Why** | Fewer cold starts (one warm environment serves every route), fewer resources to manage, one deploy |
    | **The cost** | Shared permissions: even `/health` can write to the table. All routes share the same memory and timeout settings. One heavy route can slow the rest |
    | **When we'd choose differently** | Routes with very different needs (one needs 3GB and 60 seconds), different teams, or strict security requirements |

!!! adr "Decision 1.3: DynamoDB"

    | | |
    |---|---|
    | **We chose** | DynamoDB with small fixed capacity (2 reads/2 writes per second) |
    | **Alternatives** | RDS (Postgres) · DynamoDB on-demand |
    | **Why** | No database connections to manage (Lambda + RDS = too many connections), grows with Lambda, 25 units free forever |
    | **The cost** | No JOINs and no flexible queries. You decide up front how you'll look data up. The `scan` (read the whole table) we use won't hold up at a million sites |
    | **When we'd choose differently** | Relational data and ad-hoc reports → RDS / Aurora. Unpredictable traffic → on-demand |

!!! adr "Decision 1.4: arm64 and 256MB"

    | | |
    |---|---|
    | **We chose** | Graviton (AWS's own ARM processors), 256MB |
    | **Why** | arm64 is ~20% cheaper. In Lambda, memory also buys CPU, so 256MB starts up faster than 128MB |
    | **The cost** | Libraries with compiled code need an arm64 build |

## 1. Read the template (2 min)

Open [`templates/01-api.yaml`](https://github.com/having-fun-serverless/serverless-containers-workshop/blob/main/templates/01-api.yaml).
Don't read the function code. Read the **wiring**: who triggers whom, and what each piece is allowed to do.

- Where does it say the key is required? Where does it say it's **not** required?
- Why is there a `DynamoDBCrudPolicy` on one table, and not access to all of DynamoDB?

## 2. Deploy

```bash
sam build -t templates/01-api.yaml
sam deploy
```

When SAM shows the **changeset** (the list of what it's about to create), stop and count.

!!! question "How many resources did we write, and how many get created?"
    We wrote 3 resources. The changeset has more than 10.
    SAM created a role, permissions, a stage, a deployment, a usage plan and an API key for us.
    That's the power of templates, and also their danger: **what you can't see is hard to debug**.

Confirm with `y`. While it runs (~2 minutes), open **CloudFormation → Stacks → uptime-monitor → Events** in the console (look, don't click).

!!! checkpoint "Checkpoint: the deploy finished"
    The last lines say `Successfully created/updated stack - uptime-monitor in eu-central-1`.

    **Doesn't match?**

    - `Unable to locate credentials` or `ExpiredToken`: run `aws login --remote` again, then `sam deploy`.
    - `ROLLBACK_COMPLETE`: raise your hand. Run `sam delete --no-prompts`, then deploy again.
    - The region isn't `eu-central-1`: raise your hand. Every command in the guide expects that region.

## 3. Load the variables

```bash
source scripts/env.sh
```

!!! checkpoint "Checkpoint: the variables are loaded"
    You see 5 lines. `API_URL` and `API_KEY` have values. `REPORTS_BUCKET` says `(not deployed yet)`: that's stage 3, it's fine.

    **Doesn't match?** `API_URL` is empty → the deploy didn't finish. Go back to the previous checkpoint.

    Every time you open a **new terminal**, run `source scripts/env.sh` again.

## 4. See a cold start

Do this **right now**, before anything else calls the API: the function hasn't run yet, so the first call has to wake it up.

```bash
scripts/cold-start.sh
```

The script calls `/health` 5 times and prints how long each call took, plus two numbers the function reports about itself.

!!! checkpoint "Checkpoint: one slow call, then fast ones"
    Something like:

    ```text
    call 1: 0.95s  {"ok": true, "instance_age_seconds": 0.4, "invocations_on_this_instance": 1}
    call 2: 0.06s  {"ok": true, "instance_age_seconds": 1.5, "invocations_on_this_instance": 2}
    call 3: 0.05s  {"ok": true, "instance_age_seconds": 1.6, "invocations_on_this_instance": 3}
    ```

    - **Call 1 is slow** (up to ~1 second), `instance_age_seconds` is close to 0 and the count is 1: that's the **cold start**. AWS prepared a fresh environment and ran the startup code (imports, the database client) once.
    - **Calls 2–5 are fast**, the age keeps growing and the count goes 2, 3, 4, 5: the **same warm environment** answered every call.

    **Doesn't match?** The count doesn't start at 1 and every call is fast → the function was already warm (something called it first). That's fine: you've seen the warm half. A function that sits idle for a while (often 10+ minutes) goes cold again.

!!! warning "Don't change things by hand"
    If you changed the function's settings in the console now, the template would still say the old value, and the next deploy would set it back.
    **The template is the source of truth**, not the console and not the CLI. Changes made by hand are called *drift*.

## 5. Try the API

```bash
curl -s $API_URL/health
```

```bash
# without a key
curl -s $API_URL/sites
```

!!! question "What did you get, and who returned it?"
    `{"message":"Forbidden"}`. The Lambda **didn't run at all**. API Gateway rejected the request before it reached the code, so we didn't pay for Lambda either.

```bash
# with a key: add a live site and a dead one
curl -s -X POST $API_URL/sites -H "x-api-key: $API_KEY" -d '{"url": "https://www.google.com"}'
curl -s -X POST $API_URL/sites -H "x-api-key: $API_KEY" -d '{"url": "https://this-site-does-not-exist.invalid"}'
curl -s $API_URL/sites -H "x-api-key: $API_KEY"
```

!!! checkpoint "Checkpoint: two sites in the table"
    - `/health` → `{"ok": true, "instance_age_seconds": ..., "invocations_on_this_instance": 1}`
    - `/sites` without a key → `{"message":"Forbidden"}`
    - The last command lists **2 sites**, both with `"status": "UNKNOWN"` (nobody has checked them yet: that's stage 2).

    **Doesn't match?** `Forbidden` even with the key → `API_KEY` is empty, run `source scripts/env.sh`. Right after a deploy the key can take ~30 seconds to start working: wait and try again.

## 6. Too many calls: the gateway says 429

The usage plan on our key allows **5 requests per second, with bursts of up to 10**.
Let's send 40 at once and see who stops us:

```bash
for i in $(seq 40); do curl -s -o /dev/null -w "%{http_code}\n" $API_URL/sites -H "x-api-key: $API_KEY" & done | sort | uniq -c
```

!!! checkpoint "Checkpoint: some 200s, many 429s"
    Something like `12 200` and `28 429`. The exact numbers change from run to run.

    **Doesn't match?** Only `200`s → run it once more, right away. Only `403`s → `API_KEY` is empty, run `source scripts/env.sh`.

!!! note "What just happened"
    `429 Too Many Requests` came from **API Gateway**, before Lambda ran. The extra calls cost nothing, and they didn't touch the function or the database.
    That's the job of the front door: limiting **per client**, so one noisy client can't hurt everyone else.

## Check yourself

1. The client gets a `403`. Did you pay for Lambda? Why?
2. The key leaked to GitHub. What's the damage? What would you change in the architecture so it hurts less?
3. Why does API Gateway give up after 29 seconds, and what does that say about the kind of work that fits behind an API?

!!! abstract "🗺️ Zoom out: what we just built"
    A user (curl) can now add and list sites, through a front door that checks **who** is calling and **how much**.
    But nobody is checking whether the sites are actually alive. That needs code that runs **without** a user asking. On to stage 2.

➡️ [On to stage 2](2-events.md)
