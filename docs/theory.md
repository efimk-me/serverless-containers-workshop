# Part A: Theory <span class="time-badge">25 min</span>

!!! tip "Presenting in class?"
    This part also exists as a slide deck: [**Open the slides**](slides/index.html){ target=_blank }. Press **F** for full screen, **S** for speaker notes, and add `?print-pdf` to the URL to export a PDF.

The goal here isn't to memorize parameters.
The goal is to learn the **questions** an architect asks before choosing where code runs.

New word? Every term is explained the first time it appears, and they're all collected in the [Glossary](glossary.md).

## 0. "Serverless" doesn't mean no servers

There are servers. **You just never see them, patch them, or pay for them while they sit idle.**
You hand AWS your code and say *when* to run it. AWS finds a machine, runs it, and bills you for the time it actually ran.

!!! example "Think of it as: four ways to get around"
    | | 🏠🚗 Owning a car | 🔑🚗 Leasing a car | ⏱️🚙 Renting by the hour | 🚕 Taking a taxi |
    |---|---|---|---|---|
    | **The deal** | You buy, insure, park and fix it. You pay even when it sits in the garage | No buying, but you still fuel, service and park it. Same bill, driven or not | The rental company services it. You drive, and pay for the hours you keep it | Pay per ride. No ride, no bill |
    | **In AWS** | Your own servers, in your own data center | **EC2**: AWS owns the machine, you run it | **Managed services**: for example RDS, a managed database | **Serverless**: Lambda, API Gateway, DynamoDB |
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

Three services you'll meet today. Each gets its own section below.

| Service | In one line | Think of it as |
|---|---|---|
| **API Gateway** | The public front door of your API. Checks who's calling and how much, then hands the request to your code | A building's reception desk |
| **DynamoDB** | A serverless database. Stores and fetches items by key in milliseconds, with no database server to run | A huge shared spreadsheet, looked up by ID |
| **Lambda** | Runs your code only when something triggers it: a request, a schedule, an event. Nothing runs in between | A taxi: you pay per ride |

!!! stop "Stop. Your turn"
    Your side project gets 20 visitors a day. Taxi (Lambda) or a leased car (EC2)? And what if it got 2,000 visitors every second, all day?

---

## 1. Lambda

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
| Max run time | **30 minutes** (it was 15 until November 2026) | Longer work? Break it into steps, or run it on compute with no time limit |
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

## 2. API Gateway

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

## 3. DynamoDB

**The idea:** a database with no server to run. You store **items** in a **table**, and every item has a **key**. Give DynamoDB the key, and you get the item back in milliseconds, whether the table holds 2 items or 2 billion.

!!! example "Think of it as"
    A huge shared spreadsheet where you can only jump to a row by its ID. Jumping is instant. Reading every row to find something is slow, and you pay for every row you read.

| Concept | What it is | In our table |
|---|---|---|
| **Table** | A collection of items | `sites` |
| **Item** | One record, a set of fields | One website |
| **Key** | The field that identifies an item. The only field every item must have | `id` |
| **get-item** | Fetch one item by its key. Fast and cheap at any size | "Give me site `a1b2c3d4`" |
| **Scan** | Read the whole table. Gets slower and pricier as the table grows | "List all sites" |

- **No fixed columns.** Apart from the key, items in the same table can have different fields.
- **No JOINs, no ad-hoc queries.** You decide up front how you'll look data up, and choose the key for it.
- **Two ways to pay:** *provisioned* (you reserve reads and writes per second; a small amount is free forever) or *on-demand* (pay per request, scales on its own).

!!! stop "Stop. Your turn"
    The app now needs "all sites that are DOWN". The only key is `id`. What does that request cost as the table grows, and what would you change?

---

➡️ [On to the hands-on part](hands-on.md)
