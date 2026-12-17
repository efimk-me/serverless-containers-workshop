# Session 7: Serverless

Today we don't write code. The code is already written and waiting in the repo.
Today we decide **where the code runs, what triggers it, and what each decision costs**.

We'll build the API of an **Uptime Monitor**, a system that checks whether websites are alive: the part where a user adds sites and lists them.
Every service we cover goes into it because the system needed it, not because it was on a list.

## What we're building

```mermaid
flowchart LR
    U([User / curl]) -->|HTTPS + API key| APIGW[API Gateway]
    APIGW --> L1[λ api]
    L1 --> DDB[(DynamoDB<br/>sites)]

    classDef s1 fill:#ede7f6,stroke:#7e57c2
    class APIGW,L1,DDB s1
```

**The architecture question:** how do you put a function on the internet, who is allowed to call it, where does it keep its data, and what happens when one client calls too much?

## Schedule (2 hours)

| Time | What |
|---|---|
| 0:00 – 0:25 | [Part A: Theory](theory.md) ([slides](slides/index.html)). What serverless means, Lambda, API Gateway and DynamoDB, with a ✋ stop after every section |
| 0:25 – 1:00 | [Part B: Hands-on](hands-on.md) ([slides](slides/hands-on.html)), steps 1–6: deploy, cold start, the locked door, adding sites |
| 1:00 – 1:10 | ☕ Break |
| 1:10 – 1:50 | Hands-on, steps 7–10: inside the table, the logs, changing the code, too many calls |
| 1:50 – 2:00 | [Cleanup](cleanup.md), together, on screen |

## How we work

- **We move together.** After every step there's a green **Checkpoint** box with what you should see. It matches? Thumbs up. It doesn't? Raise your hand **right away**: we fix it before anyone moves on.
- **Every theory section ends with ✋ Stop. Your turn.** A question to answer in pairs, and time for your questions. We don't skip it.
- **New word?** Check the [Glossary](glossary.md), or ask. If a word isn't explained, that's our bug, not yours.
- **The purple boxes** :material-file-document-outline: are the point. Each one is an architecture decision: what we chose, the alternatives, the cost, and when we'd choose differently.
- **The console is for looking only.** Everything is created from the templates and scripts, so cleanup can find it. Things you create by clicking can cost money and won't be cleaned up.

!!! warning "What it costs: $0"
    API Gateway, Lambda and DynamoDB all stay inside the free tier for everything we do today.

    Always finish with [Cleanup](cleanup.md): it returns the account to how it was before class.
    Leaving early? Run `scripts/cleanup.sh` before you go.
