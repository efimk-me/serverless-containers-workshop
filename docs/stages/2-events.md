# Stage 2: Events & schedules <span class="time-badge">20 min</span>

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

## Decisions in this stage

!!! adr "Decision 2.1: EventBridge Scheduler instead of a server running cron"

    | | |
    |---|---|
    | **We chose** | The Scheduler triggers a Lambda every 5 minutes |
    | **Alternatives** | cron on EC2 · ECS scheduled task · an infinite loop in a container |
    | **Why** | No server needs to be on 24/7 to run 10 seconds of work. 288 runs a day are free |
    | **The cost** | One-minute resolution at best. Delivery is **at-least-once**: the code must survive running twice (idempotent) |
    | **When we'd choose differently** | A check every second, or work longer than 15 minutes → an always-on container, or an ECS scheduled task |

!!! adr "Decision 2.2: An event bus between checker and notifier"

    | | |
    |---|---|
    | **We chose** | The checker publishes `SiteDown` to the bus. A rule routes it to the notifier |
    | **Alternatives** | Checker calls notifier directly · SNS topic · SQS queue |
    | **Why** | **Loose coupling**: the checker doesn't know who's listening. Tomorrow we add a ticketing or Slack consumer without redeploying the checker |
    | **The cost** | Harder to trace the flow ("who even handles this event?"). One more service to monitor. No guaranteed ordering |
    | **When we'd choose differently** | You need an answer right now → direct call. You need to absorb load and process at a steady rate → SQS. Simple fan-out with little filtering → SNS |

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
    | **Alternatives** | Fan-out: the checker sends one SQS message per site, and a separate Lambda checks each one |
    | **Why** | Simple. With 10 sites it finishes in seconds |
    | **The cost** | With 10,000 sites at 5 seconds each, that's ~14 hours, **far beyond 15 minutes**. This is exactly where Lambda breaks unless you change the shape |

## 1. What changed in the template?

```bash
diff templates/01-api.yaml templates/02-events.yaml
```

Two new resources, and two kinds of triggers: `ScheduleV2` (time) and `EventBridgeRule` (event).
Notice the checker's `Timeout: 120`, versus 10 for the API.

## 2. Deploy

```bash
sam build -t templates/02-events.yaml
sam deploy
```

This time the changeset shows only **Add**. No existing resource changes.

```bash
source scripts/env.sh
```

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

You should see `🔴 SiteDown` (logs can take ~10 seconds to show up).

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

## 5. Thinking exercise (in pairs, 3 min)

The SRE team wants every `SiteDown` to also open a Jira ticket.

1. Which files change? (Hint: not `src/checker`)
2. Jira is down for an hour. What happens to the events? Where would you add a DLQ?
3. The checker runs twice in the same minute because of a retry. Will two tickets be opened? How do you prevent it?

➡️ [On to stage 3](3-containers.md)
