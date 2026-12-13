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
| **1** :purple_circle: | API Gateway, Lambda, DynamoDB | How do you expose a function to the world, and who is allowed to call it? What happens when 50 requests arrive at once? |
| **2** :yellow_circle: | EventBridge Scheduler, Event Bus | What runs code when no user clicks anything? How does one component tell another something without knowing it exists? |
| **3** :green_circle: | Docker, ECR, ECS Fargate | What do you do when the job takes longer than 15 minutes? |
| **4** | Discussion | When Lambda, when a container, when EC2? |

## Schedule (2 hours)

| Time | What |
|---|---|
| 0:00 – 0:20 | [Part A: Theory](theory.md) ([slides](slides/index.html)). The service map and the right questions |
| 0:20 – 0:50 | [Stage 1: API + Lambda](stages/1-api.md) |
| 0:50 – 1:05 | ☕ Break |
| 1:05 – 1:25 | [Stage 2: Events & schedules](stages/2-events.md) |
| 1:25 – 1:48 | [Stage 3: Containers & Fargate](stages/3-containers.md) |
| 1:48 – 2:00 | [Stage 4: When to use what](decisions.md) + [Cleanup](cleanup.md) |

## How we work

- **Follow along or run ahead.** Each stage stands on its own. Do it with the instructor or on your own pace.
- **Stuck?** Each stage starts from a complete template (`templates/0X-*.yaml`). You can always jump to the next stage.
- **The purple boxes** :material-file-document-outline: are the point. Each one is an architecture decision: what we chose, the alternatives, the cost, and when we'd choose differently.

!!! warning "Cost"
    Everything is within the free tier, except a few minutes of Fargate (less than a cent).
    Always finish with [Cleanup](cleanup.md).
