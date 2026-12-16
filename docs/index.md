# Session 7: Serverless & Containers

Today we don't write code. The code is already written and waiting in the repo.
Today we decide **where the code runs, what triggers it, and what each decision costs**.

Together we'll build one system, the **Uptime Monitor**, which checks whether websites are alive.
Every service we cover goes into it because the system needed it, not because it was on a list.

## What we're building

```mermaid
flowchart LR
    U([User / curl]) -->|HTTPS + API key| APIGW[API Gateway]
    APIGW --> L1[λ api]
    L1 --> DDB[(DynamoDB<br/>sites)]

    SCH[EventBridge<br/>Scheduler<br/>every 5 min] --> L2[λ checker]
    L2 -->|HTTP probe| WEB((the internet))
    L2 --> DDB
    L2 -->|SiteDown event| BUS{{EventBridge<br/>default bus}}
    BUS -->|rule| L3[λ notifier]

    ECR[(ECR<br/>image registry)] -.image.-> F[ECS Fargate task<br/>report job]
    F --> DDB
    F --> S3[(S3<br/>reports)]

    classDef s1 fill:#ede7f6,stroke:#7e57c2
    classDef s2 fill:#fff8e1,stroke:#ffb300
    classDef s3 fill:#e0f2f1,stroke:#00897b
    class APIGW,L1,DDB s1
    class SCH,L2,BUS,L3 s2
    class ECR,F,S3 s3
```

| Stage | What we add | The architecture question |
|---|---|---|
| **1** :purple_circle: | API Gateway, Lambda, DynamoDB | How do you put a function on the internet, and who is allowed to call it? What happens when one client calls too much? |
| **2** :yellow_circle: | EventBridge Scheduler, Event Bus | What runs code when no user clicks anything? How does one component tell another something without knowing it exists? |
| **3** :green_circle: | Docker, ECR, ECS Fargate | What do you do when the job takes longer than 30 minutes? |
| **4** | Discussion | When Lambda, when a container, when EC2? |

## Schedule (2 hours)

| Time | What |
|---|---|
| 0:00 – 0:25 | [Part A: Theory](theory.md) ([slides](slides/index.html)). The service map and the right questions, with a ✋ stop after every section |
| 0:25 – 0:50 | Part B: Hands-on ([slides](slides/hands-on.html)). [Stage 1: API + Lambda](stages/1-api.md) |
| 0:50 – 1:05 | ☕ Break |
| 1:05 – 1:25 | [Stage 2: Events & schedules](stages/2-events.md) |
| 1:25 – 1:50 | [Stage 3: Containers & Fargate](stages/3-containers.md) |
| 1:50 – 1:55 | [Stage 4: When to use what](decisions.md) |
| 1:55 – 2:00 | [Cleanup](cleanup.md), together, on screen |

## How we work

- **We move together.** After every step there's a green **Checkpoint** box with what you should see. It matches? Thumbs up. It doesn't? Raise your hand **right away**: we fix it before anyone moves on.
- **Every theory section ends with ✋ Stop. Your turn.** A question to answer in pairs, and time for your questions. We don't skip it.
- **New word?** Check the [Glossary](glossary.md), or ask. If a word isn't explained, that's our bug, not yours.
- **The purple boxes** :material-file-document-outline: are the point. Each one is an architecture decision: what we chose, the alternatives, the cost, and when we'd choose differently.
- **The console is for looking only.** Everything is created from the templates and scripts, so cleanup can find it. Things you create by clicking can cost money and won't be cleaned up.

!!! warning "What it costs: ~$0"
    | Stage | Cost |
    |---|---|
    | 1 · API Gateway, Lambda, DynamoDB | $0, inside the free tier |
    | 2 · EventBridge Scheduler and Event Bus | $0, inside the free tier |
    | 3 · One run of a Fargate task, and an image in ECR for an hour | A fraction of a cent, covered by the new-account credits |

    Always finish with [Cleanup](cleanup.md): it returns the account to how it was before class.
    Leaving early? Run `scripts/cleanup.sh` before you go.
