# Stage 2: Events & schedules <span class="time-badge">20 min</span>

!!! abstract "🗺️ Zoom out: where we are"
    - Stage 1 · a user asks for something: curl → API Gateway → λ api → DynamoDB
    - **▶ Stage 2 · nothing asks, it runs on its own:** Scheduler → λ checker → Event Bus → λ notifier
    - Stage 3 · a long job: Dockerfile → ECR → Fargate → S3 report

**The question:** what runs code when no user clicks anything? And how does one component notify another without knowing it exists?

```mermaid
flowchart LR
    SCH[EventBridge Scheduler<br/>rate 5 minutes] -->|time| C[λ checker]
    C --> D[(DynamoDB)]
    C -->|HTTP| W((sites))
    C -->|"PutEvents: SiteDown"| B{{default event bus}}
    B -->|"rule: source=uptime.monitor"| N[λ notifier]
    B -.->|"tomorrow: add more consumers<br/>without touching checker"| X[λ ticketing?]
    style X stroke-dasharray: 5 5
```

!!! danger "Leaving early, or giving up on a stage?"
    Run `scripts/cleanup.sh` before you close the Codespace. It removes everything from every stage, and is safe to run at any point.

## Decisions in this stage

!!! adr "Decision 2.1: EventBridge Scheduler instead of a server running cron"

    | | |
    |---|---|
    | **We chose** | The Scheduler triggers a Lambda every 5 minutes |
    | **Alternatives** | cron on EC2 · ECS scheduled task · an infinite loop in a container |
    | **Why** | No server needs to be on 24/7 to run 10 seconds of work. 288 runs a day are free |
    | **The cost** | One-minute precision at best. Delivery is **at-least-once**: the same run can happen twice, so the code must be *idempotent* (running it twice does no extra harm) |
    | **When we'd choose differently** | A check every second, or work longer than 30 minutes → an always-on container, or an ECS scheduled task |

!!! adr "Decision 2.2: An event bus between checker and notifier"

    | | |
    |---|---|
    | **We chose** | The checker publishes `SiteDown` to the bus. A rule routes it to the notifier |
    | **Alternatives** | Checker calls notifier directly · SNS topic · SQS queue |
    | **Why** | **Loose coupling**: the checker doesn't know who's listening. Tomorrow we add a ticketing or Slack consumer without redeploying the checker |
    | **The cost** | Harder to follow the flow ("who even handles this event?"). One more service to watch. Events may arrive out of order |
    | **When we'd choose differently** | You need an answer right now → direct call. You need to absorb bursts and process them at a steady pace → an SQS queue. Simple "send to everyone" with little filtering → an SNS topic |

!!! adr "Decision 2.3: Publish only status changes"

    | | |
    |---|---|
    | **We chose** | An event is sent only when a site **changes** state (UP→DOWN, DOWN→UP) |
    | **Alternatives** | An event on every check |
    | **Why** | An event is a **business fact** ("the site went down"), not a log line. Less noise, lower cost |
    | **The cost** | A new consumer that wants the full history won't get it from the bus |

!!! adr "Decision 2.4: One checker loops over all sites"

    | | |
    |---|---|
    | **We chose** | One Lambda checks every site in a loop |
    | **Alternatives** | Split the work: the checker puts one message per site in an SQS queue, and many small Lambdas each check one site |
    | **Why** | Simple. With 10 sites it finishes in seconds |
    | **The cost** | With 10,000 sites at 5 seconds each, that's ~14 hours, **far beyond 30 minutes**. This is exactly where Lambda breaks unless you change the shape |

## 1. What changed in the template?

```bash
diff templates/01-api.yaml templates/02-events.yaml
```

Two new resources, and two kinds of triggers: `ScheduleV2` (time) and `EventBridgeRule` (event).
Notice the checker's `Timeout: 120`, versus 10 for the API.

!!! checkpoint "Checkpoint"
    The diff shows two new functions, `CheckerFunction` and `NotifierFunction`, and two new outputs. Nothing from stage 1 was removed.

## 2. Deploy

```bash
sam build -t templates/02-events.yaml
sam deploy
```

This time the changeset shows only **Add**. No existing resource changes.

```bash
source scripts/env.sh
```

!!! checkpoint "Checkpoint: stage 2 is deployed"
    `Successfully created/updated stack - uptime-monitor`, and `echo $CHECKER_FN` prints a function name.

    **Doesn't match?** `echo $CHECKER_FN` is empty → you skipped `source scripts/env.sh`. The deploy failed → raise your hand; the stage 1 resources are still fine.

## 3. Don't wait 5 minutes

The Scheduler already ran once, right at deploy time. So add a fresh site that's guaranteed to be down, then invoke the checker by hand, exactly as the Scheduler would:

```bash
curl -s -X POST $API_URL/sites -H "x-api-key: $API_KEY" -d '{"url": "https://down-for-the-demo.invalid"}'
aws lambda invoke --function-name $CHECKER_FN /tmp/out.json && cat /tmp/out.json
curl -s $API_URL/sites -H "x-api-key: $API_KEY"
```

The new site moved from `UNKNOWN` to `DOWN`, which is a status change. Did the event reach the notifier?

```bash
sam logs --stack-name uptime-monitor -n NotifierFunction --start-time '5min ago'
```

!!! checkpoint "Checkpoint: the event reached the notifier"
    - `/tmp/out.json` says `{"checked": 3}` (or the number of sites you added).
    - In the site list, `down-for-the-demo.invalid` is now `DOWN` and `google.com` is `UP`.
    - The notifier log has a line `"alert": "\ud83d\udd34 SiteDown: https://down-for-the-demo.invalid (URLError)"`. (`\ud83d\udd34` is the 🔴 emoji, written as code by `sam logs`. Logs can take ~10 seconds to show up.)

    **Doesn't match?** `ResourceNotFoundException` on the invoke → `CHECKER_FN` is empty, run `source scripts/env.sh`. No notifier log → see the tip below.

!!! tip "Nothing there?"
    The first automatic run at deploy time may have fired before the rule was active, and that event was lost. Events only go out on a **change**, so add another `.invalid` site and invoke again. Notice what this teaches: an event that was published when nobody was listening is gone.

!!! question "Run the checker again. Is there another event?"
    No. The status didn't change. That's decision 2.3 in action.

## 4. Watch the Scheduler

In the console: **Amazon EventBridge → Scheduler → Schedules**.
Find the schedule and see when the next run is. In a few minutes, the checker will run on its own:

```bash
sam logs --stack-name uptime-monitor -n CheckerFunction --tail
```

This command keeps waiting for new logs. Press **Ctrl+C** to stop it.

!!! checkpoint "Checkpoint"
    You found the schedule `rate(5 minutes)` in the console. If you waited for the next run, a new block of logs appeared on its own, with nobody calling anything.
    No need to wait: if the next run is more than a couple of minutes away, press Ctrl+C and move on.

## 5. Thinking exercise (in pairs, 3 min)

The SRE team wants every `SiteDown` to also open a Jira ticket.

1. Which files change? (Hint: not `src/checker`)
2. Jira is down for an hour. What happens to the events? Where would you add a DLQ?
3. The checker runs twice in the same minute because of a retry. Will two tickets be opened? How do you prevent it?

!!! abstract "🗺️ Zoom out: what we just built"
    The system now works **on its own**: a clock runs the checker, and the checker announces changes on the bus without knowing who listens.
    Next, the manager wants a monthly report that runs for 40 minutes, and Lambda stops at 30. On to stage 3.

➡️ [On to stage 3](3-containers.md)
