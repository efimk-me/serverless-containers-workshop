# Part A: Theory <span class="time-badge">20 min</span>

!!! tip "Presenting in class?"
    This part also exists as a slide deck: [**Open the slides**](slides/index.html){ target=_blank }. Press **F** for full screen, **S** for speaker notes, and add `?print-pdf` to the URL to export a PDF.

The goal here isn't to memorize parameters.
The goal is to learn the **questions** an architect asks before choosing where code runs.

New word? Every term is explained the first time it appears, and they're all collected in the [Glossary](glossary.md).

## 0. "Serverless" doesn't mean no servers

There are servers. **You just never see them, patch them, or pay for them while they sit idle.**
You hand AWS your code (or your container) and say *when* to run it. AWS finds a machine, runs it, and bills you for the time it actually ran.

!!! example "Think of it as: four ways to get around"
    | | 🏠🚗 Owning a car | 🔑🚗 Leasing a car | ⏱️🚙 Renting by the hour | 🚕 Taking a taxi |
    |---|---|---|---|---|
    | **The deal** | You buy, insure, park and fix it. You pay even when it sits in the garage | No buying, but you still fuel, service and park it. Same bill, driven or not | The rental company services it. You drive, and pay for the hours you keep it | Pay per ride. No ride, no bill |
    | **In AWS** | Your own servers, in your own data center | **EC2**: AWS owns the machine, you run it | **Managed services**: ECS Fargate, RDS | **Serverless**: Lambda, API Gateway, DynamoDB |
    | **You handle** | Hardware, OS & patches, scaling, idle time | OS & patches, scaling, idle time | Scaling, idle time | Just your code |

### The three pillars of serverless

A service is serverless when it has **all three**:

| Pillar | What it means | 🚕 In the taxi |
|---|---|---|
| **Managed service** | No servers to set up, patch or watch. AWS runs the machines | You don't change the taxi's oil |
| **Scales to zero** | No traffic? Nothing runs. A spike? AWS adds capacity on its own | No taxi idles for you at night. More at rush hour |
| **Pay for usage** | Billed per request and per millisecond. Idle costs nothing | You pay per ride |

Missing a pillar? Then it's *managed*, but not *serverless*. RDS, for example, is managed, but the database runs (and bills) all night.

### Meet the services

Five services you'll meet today. Each gets its own section below.

| Service | In one line | Think of it as |
|---|---|---|
| **API Gateway** | The public front door of your API. Checks who's calling and how much, then hands the request to your code | A building's reception desk |
| **DynamoDB** | A serverless database. Stores and fetches items by key in milliseconds, with no database server to run | A huge shared spreadsheet, looked up by ID |
| **EventBridge** | Runs code on a schedule, and carries "something happened" messages from one part of the system to another | An alarm clock plus a radio station |
| **ECS (with Fargate)** | Runs your containers on AWS. With Fargate, AWS brings the machines too | A kitchen that heats your ready meals |
| **Lambda** | Runs your code only when something triggers it: a request, a schedule, an event. Nothing runs in between | A taxi: you pay per ride |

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

| | EC2 | ECS on EC2 | ECS Fargate | Lambda |
|---|---|---|---|---|
| **Think of it as** | Leasing a car | Leasing a fleet | Renting a car by the hour | A taxi, pay per ride |

There is no "right" end. There is a fit between the spectrum and **the nature of the work**.

!!! stop "Stop. Your turn"
    Your side project gets 20 visitors a day. Taxi (Lambda) or a leased car (EC2)? And what if it got 2,000 visitors every second, all day?

---

## 2. Lambda

**The idea:** an event comes in, a function runs, a result goes out. AWS manages everything else.
You choose what **triggers** the function (an HTTP request, a timer, a file upload, a message). Between triggers nothing runs, and you pay nothing.

!!! example "Think of it as"
    A light with a motion sensor. It turns on when someone walks in, and off when they leave. You pay only for the minutes it was on.

### Three ways to invoke Lambda

| Type | Like… | Examples | What happens on failure? |
|---|---|---|---|
| **Synchronous** | A phone call: the caller waits on the line | API Gateway, Function URL | The error goes back to the caller |
| **Asynchronous** | A text message: send it and move on | EventBridge, S3, SNS | AWS retries twice, then sets the event aside in a *dead-letter queue* (DLQ) |
| **Polling** | A mailbox: Lambda checks it for new letters | SQS, DynamoDB Streams | The message goes back in the box |

!!! question "Question for the class"
    A user clicks "Pay". Should the charge run on a synchronous or an asynchronous trigger? What does each choice cost you?

### The limits that shape architecture

| Limit | Value | Why it matters |
|---|---|---|
| Max run time | **30 minutes** (it was 15 until November 2026) | Longer work? Break it up, or move to a container (stage 3) |
| Memory | 128MB to 10GB | Memory also buys CPU, proportionally |
| Request size | 6MB | Large files go through S3, not through the function |
| Cost when idle | **$0** | You pay per request and per millisecond the code runs |

### Cold start

```mermaid
sequenceDiagram
    participant R as Request
    participant L as Lambda service
    participant E as Execution environment
    R->>L: invoke
    alt no warm environment
        L->>E: prepare a fresh mini-computer, download code
        E->>E: INIT: your startup code, imports, connections (cold start)
    end
    L->>E: run handler()
    E-->>R: response
    Note over E: stays warm for a while,<br/>next request skips INIT
```

- **What it is:** the time AWS needs to prepare a new environment for your function. For Python, usually 0.1 to 1 second.
- **When it hurts:** users are waiting, and traffic is rare.
- **What you can do:** keep startup code small, pay to keep environments warm, or pick compute that's always on.

!!! example "Think of it as"
    Starting a car on a cold morning. The first start is slow; after that it's ready to go.

!!! stop "Stop. Your turn"
    Your function calls a slow external service and takes **45 minutes**. Can it run on Lambda? What would you do?

---

## 3. API Gateway

**The idea:** the front door. It checks who's calling and how much, and only then runs your code.

!!! example "Think of it as"
    A building's reception desk. It checks your badge and sends you to the right floor. Bad visitors never reach the offices, and never cost the offices any time.

| Option | When | Price per million requests |
|---|---|---|
| **REST API** | You need API keys, usage limits, a firewall (WAF), request rewriting | ~$3.50 |
| **HTTP API** | Most new APIs, built-in user login tokens (JWT) | ~$1 |
| **Lambda Function URL** | One simple address for one function, no gateway | Free (you pay only for Lambda) |

### Who's calling? An API key is not a login

| Mechanism | Think of it as | What it really does |
|---|---|---|
| **API key** | A gym membership card | Says **which client** you are, for usage limits. **It is not authentication**: anyone holding it gets in, and it never expires |
| **IAM** | An AWS staff badge | One AWS service calling another |
| **JWT token** (e.g. from Cognito) | A boarding pass | Issued when a user logs in, checked at the gateway before your code runs, expires |
| **Lambda authorizer** | A bouncer with your own rules | Custom logic, for example checking against your customer system |

!!! stop "Stop. Your turn"
    Someone pushed your API key to a public GitHub repo. What can they do? What would you change?

---

## 4. EventBridge

The service has two faces:

=== "Scheduler: by time"

    `rate(5 minutes)` or `cron(0 8 * * ? *)` with a time zone.
    An **alarm clock** for your code. Replaces the cron job that used to live on a server and die with it.

=== "Event Bus: by event"

    A component announces a fact ("a site went down"). Rules decide who gets it.
    Like a **radio station**: it broadcasts, and **doesn't know who's tuned in.** You can add a new listener without touching it.

```mermaid
flowchart LR
    P[checker] -->|"SiteDown"| B{{event bus}}
    B -->|rule: SiteDown| N[notifier]
    B -->|rule: SiteDown| T[create ticket]
    B -->|rule: everything| A[archive / analytics]
```

!!! stop "Stop. Your turn"
    Why not just call the notifier directly from the checker? What do you gain with the bus, and what do you lose?

---

## 5. Containers: image, Dockerfile, ECR

A container packages your code with everything it needs (runtime, libraries, settings), so it runs the same everywhere.

| Concept | Think of it as | In one sentence |
|---|---|---|
| **Dockerfile** | The recipe | Instructions for building the image. Each instruction adds a layer |
| **Image** | A frozen ready meal | Code + libraries + runtime, sealed. Built from layers |
| **Container** | The meal heating up | A running copy of an image. An isolated process |
| **Registry (ECR)** | The supermarket freezer | Where images are stored. Like GitHub, but for images |
| **Tag / Digest** | A label / a fingerprint | `v1` is a label you can move to other content. `sha256:...` is the content itself and never changes |

**The architectural idea:** build once, run anywhere.
The same image runs on a laptop, on Fargate, on Kubernetes, and even on Lambda (container images up to 10GB).
The image is the unit of packaging. **Where** it runs is a separate decision.

!!! stop "Stop. Your turn"
    You changed one line in `report.py` and rebuilt. Which layers does Docker build again, and which does it reuse?

---

## 6. ECS and Fargate

**ECS** is the AWS service that runs containers for you. **Fargate** means AWS also supplies the machines underneath.

| Concept | What it is |
|---|---|
| **Cluster** | A named group for your containers. On Fargate it has no servers you can see |
| **Task definition** | The **order form**: which image, how much CPU and memory, settings (env vars), permissions (IAM role), where logs go |
| **Task** | One run of that order. Runs until the program exits (our report) |
| **Service** | "Always keep N copies running", like a shop that always keeps 2 cashiers open (web servers) |
| **Launch type** | **Fargate**: AWS supplies the machines. **EC2**: you do, and pay less under steady load |

**Fargate has no run-time limit**, goes up to 16 vCPU and 120GB memory, and you pay per second for the CPU and memory you allocate.
There is no free tier, but our one-minute run costs a fraction of a cent.

!!! stop "Stop. Your turn"
    The monthly report takes 40 minutes and runs once a month. Fargate task, Fargate service, or EC2? Why?

---

## 7. The four questions we'll keep asking

1. **What triggers the code?** A user, a clock, or an event?
2. **How long does it run?** Milliseconds, minutes, or forever?
3. **What does the traffic look like?** Spiky, sparse, or steady and high?
4. **Who pays for idle time?** You, or AWS?

➡️ [On to stage 1](stages/1-api.md)
