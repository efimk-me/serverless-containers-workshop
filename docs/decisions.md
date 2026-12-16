# Stage 4: When Lambda, when a container, when EC2? <span class="time-badge">5 min</span>

We built one system that uses three compute models. None of them was chosen because it's "better".
Each was chosen because it **fits the nature of the work**.

## The table

| Question | Lambda | Fargate | EC2 |
|---|---|---|---|
| **Run time** | Up to 30 min | Unlimited | Unlimited |
| **Startup time** | Milliseconds (cold start up to ~1s) | 30 to 60s | Minutes |
| **Traffic it fits** | Spiky, sparse, unpredictable | Steady to medium, jobs | Steady and high |
| **You pay for** | Requests + duration | vCPU + GB per second while running | The server, even when it does nothing |
| **Operations** | Almost none | Image, task def, networking | OS, patches, scaling, everything |
| **Control** | Low | Medium | Full (GPU, kernel, local disk) |
| **Packaging** | zip or image | image | Whatever you want |
| **In the Uptime Monitor** | API, checker, notifier | Long report | — |

```mermaid
flowchart TD
    Q1{"runs > 30 min,<br/>or needs to stay up 24/7?"}
    Q1 -->|no| Q2{"traffic spiky / idle<br/>most of the time?"}
    Q2 -->|yes| L[Lambda]
    Q2 -->|"no, steady & high"| Q3
    Q1 -->|yes| Q3{"need GPU, special kernel,<br/>or full host control?"}
    Q3 -->|no| F[Fargate]
    Q3 -->|yes| E[EC2]
    F -.->|"steady load, cost matters,<br/>team can run servers"| E2[ECS on EC2]
    style L fill:#ede7f6
    style F fill:#e0f2f1
    style E fill:#ffebee
```

!!! warning "The flowchart is a starting point, not an answer"
    In practice you also weigh what your team already knows how to run, how you do CI/CD, and the cost **at your scale**.
    Lambda is very cheap at 1,000 requests a day, and very expensive at 1,000 requests per second all day long.

## Exercise: what would you choose? (in pairs)

For each scenario: which compute, what triggers it, and what's the most painful trade-off.
**In class we do two of them** (the instructor picks). The rest are for home.

1. **Profile picture:** a user uploads an image to S3, and you need to create 3 sizes from it.
2. **ML model:** GPU inference, 200 requests per second, all day.
3. **Online store API:** quiet all year, 100× traffic on Black Friday.
4. **Video processing:** each file takes 5 to 90 minutes.
5. **Chat WebSocket server:** thousands of connections open all the time.
6. **Nightly backup:** once a day, 3 minutes.

??? success "Possible directions (not the only answers)"
    1. **Lambda** on an S3 trigger. Short, async, spiky.
    2. **EC2 with a GPU** (or ECS on EC2). Fargate and Lambda don't offer GPUs, and the load is steady.
    3. **Lambda** behind API Gateway. Before Black Friday, check how many copies Lambda may run at once in your account, and how many connections your database can take.
    4. **Fargate** (or AWS Batch). Some files go past 30 minutes.
    5. **Fargate service** behind an ALB, or an API Gateway WebSocket API. Long-lived connections don't fit plain Lambda.
    6. **Lambda + EventBridge Scheduler.** Exactly what we built in stage 2.

➡️ [Cleanup](cleanup.md)
