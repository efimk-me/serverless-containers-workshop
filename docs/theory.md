# Part A: Theory <span class="time-badge">20 min</span>

!!! tip "Presenting in class?"
    This part also exists as a slide deck: [**Open the slides**](slides/index.html){ target=_blank }. Press **F** for full screen, **S** for speaker notes, and add `?print-pdf` to the URL to export a PDF.

The goal here isn't to memorize parameters.
The goal is to learn the **questions** an architect asks before choosing where code runs.

## 1. The spectrum: how much control do you want to buy?

```mermaid
flowchart LR
    A["EC2<br/>you manage: OS, patches,<br/>scaling, capacity"] --> B["ECS on EC2<br/>you manage: the servers<br/>under the containers"]
    B --> C["ECS Fargate<br/>you manage: the image<br/>and the task size"]
    C --> D["Lambda<br/>you manage: the function code"]
    style A fill:#ffebee
    style D fill:#e8f5e9
```

As you move right:

- **Less operational work.** No servers, no patching, no capacity planning.
- **Less control.** Limits on run time, memory, networking and the runtime environment.
- **A different pricing model.** You pay for actual use, not for the time a server is on.

There is no "right" end. There is a fit between the spectrum and **the nature of the work**.

---

## 2. Lambda

**The idea:** an event comes in, a function runs, a result goes out. AWS manages everything else.

### Three ways to invoke Lambda

| Type | Examples | Who waits for the answer? | What happens on failure? |
|---|---|---|---|
| **Synchronous** | API Gateway, Function URL, ALB | The caller waits | The error goes back to the caller |
| **Asynchronous** | EventBridge, S3, SNS | Nobody | AWS retries (up to 2 times), then DLQ / destination |
| **Polling** | SQS, Kinesis, DynamoDB Streams | Nobody | The message goes back to the queue |

!!! question "Question for the class"
    A user clicks "Pay". Should the charge run on a synchronous or an asynchronous trigger? What does each choice cost you?

### The limits that shape architecture

| Limit | Value | Why it matters |
|---|---|---|
| Max run time | **15 minutes** | Longer work? Break it up, or move to a container (stage 3) |
| Memory | 128MB to 10GB | Memory also buys CPU, proportionally |
| Sync payload | 6MB | Large files go through S3, not through the function |
| Account concurrency | 1,000 by default, **sometimes 10 in new accounts** | That's the ceiling for all functions combined |

### Cold start

```mermaid
sequenceDiagram
    participant R as Request
    participant L as Lambda service
    participant E as Execution environment
    R->>L: invoke
    alt no warm environment
        L->>E: create microVM, download code
        E->>E: INIT: imports, clients, globals (cold start)
    end
    L->>E: run handler()
    E-->>R: response
    Note over E: stays warm for a while,<br/>next request skips INIT
```

- **What it is:** the time to set up a new execution environment. For Python, usually 100ms to 1s.
- **When it hurts:** a user-facing API with sparse traffic.
- **What you can do:** keep init code lean, Provisioned Concurrency, SnapStart, or pick compute that's always on.

### Concurrency: the one formula worth remembering

> **concurrency = requests per second × request duration in seconds**

100 requests/second × 200ms = **20** environments in parallel.
100 requests/second × 2 seconds = **200** environments in parallel.

Notice: it's the **slow** function that eats concurrency, not the popular one.
When you hit the ceiling, you get **throttled**. We'll see it in stage 1.

---

## 3. API Gateway

**The idea:** the front door. Routing, authentication and rate limiting happen first, and only then your code.

| Option | When | Price per million requests |
|---|---|---|
| **REST API** | You need API keys, usage plans, WAF, transformations | ~$3.50 |
| **HTTP API** | Most new APIs, built-in JWT auth | ~$1 |
| **Lambda Function URL** | A simple endpoint for one function, no gateway | Free (you pay only for Lambda) |

### Auth: who are you and what are you allowed to do

| Mechanism | What it really does |
|---|---|
| **API key** | **Identifies** a client for quotas and rate limits. **It is not authentication.** A leaked key gives full access |
| **IAM (SigV4)** | An AWS service talks to another AWS service |
| **JWT / Cognito** | End users. The token is verified at the gateway, before your code runs |
| **Lambda authorizer** | Custom logic (for example, checking against an external system) |

---

## 4. EventBridge

The service has two faces:

=== "Scheduler: by time"

    `rate(5 minutes)` or `cron(0 8 * * ? *)` with a time zone.
    Replaces the cron job that used to live on a server and die with it.

=== "Event Bus: by event"

    A component publishes a fact ("a site went down"). Rules filter by pattern and route to targets.
    **The publisher doesn't know who's listening.** You can add a new listener without touching it.

```mermaid
flowchart LR
    P[checker] -->|"SiteDown"| B{{event bus}}
    B -->|rule: SiteDown| N[notifier]
    B -->|rule: SiteDown| T[create ticket]
    B -->|rule: everything| A[archive / analytics]
```

!!! question "Question for the class"
    Why not just call the notifier directly from the checker? What do you gain, and what do you lose?

---

## 5. Containers: image, Dockerfile, ECR

| Concept | In one sentence |
|---|---|
| **Image** | A frozen snapshot of a filesystem: base OS, runtime, dependencies, code. Built from layers |
| **Dockerfile** | The recipe for building the image. Each instruction is a layer |
| **Container** | A running image. An isolated process |
| **Registry (ECR)** | The warehouse for images. Like GitHub, but for images |
| **Tag / Digest** | `v1` is a name you can move. `sha256:...` is content that never changes |

**The architectural idea:** build once, run anywhere.
The same image runs on a laptop, on Fargate, on Kubernetes, and even on Lambda (container images up to 10GB).
The image is the unit of packaging. **Where** it runs is a separate decision.

---

## 6. ECS and Fargate

| Concept | What it is |
|---|---|
| **Cluster** | A logical boundary. On Fargate it's almost empty: no servers in it |
| **Task definition** | The "contract": which image, how much CPU and memory, env vars, IAM role, logs |
| **Task** | One run of a task definition. Runs until the process exits |
| **Service** | "Keep N tasks alive at all times". For web servers and workers |
| **Launch type** | **Fargate**: AWS manages the servers. **EC2**: you manage them, and pay less under steady load |

**Fargate has no run-time limit**, goes up to 16 vCPU and 120GB memory, and you pay per second for the CPU and memory you allocate.
There is no free tier.

---

## 7. The four questions we'll keep asking

1. **What triggers the code?** A user, a clock, or an event?
2. **How long does it run?** Milliseconds, minutes, or forever?
3. **What does the traffic look like?** Spiky, sparse, or steady and high?
4. **Who pays for idle time?** You, or AWS?

➡️ [On to stage 1](stages/1-api.md)
