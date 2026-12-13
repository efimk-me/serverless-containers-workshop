# Instructor notes

## Before class

- [ ] Send students [Before class](prework.md) **at least two days ahead**. Most problems happen during account sign-up.
- [ ] Run the whole workshop end to end in a clean account the day before. Deploy times vary.
- [ ] Open your own Codespace and leave it running.
- [ ] **Backup:** a full stage 3 stack already running in your account, in case the live deploy gets stuck.
- [ ] Bump the terminal font size and use a dark theme.

## Detailed schedule

| Time | What | Tip |
|---|---|---|
| 0:00 | Opening: "Today we don't write code" | Show the system diagram from the home page |
| 0:03 | Theory 1–2: spectrum and Lambda | Stop on the **concurrency formula**. That's what they'll remember |
| 0:10 | Theory 3–4: API GW and EventBridge | "An API key is not auth" |
| 0:15 | Theory 5–7: containers and ECS | Keep it short. Most of the understanding comes in stage 3 |
| 0:20 | `scripts/check-env.sh` for everyone | Anyone failing: pair up with a neighbor |
| 0:22 | **Stage 1**: read ADRs 1.1–1.2 out loud, then deploy | Cover 1.3–1.4 while it deploys |
| 0:32 | curl, 403, adding sites | Ask "who returned the 403?" |
| 0:38 | Cold start | |
| 0:44 | Concurrency | **The peak of stage 1.** Let them see the throttling |
| 0:50 | ☕ Break | Before the break: whoever is done kicks off the stage 2 deploy |
| 1:05 | **Stage 2**: ADRs 2.1–2.2, deploy | |
| 1:12 | Manual invoke, notifier logs | |
| 1:18 | Jira exercise in pairs | Question 3 (idempotency) is the important one |
| 1:25 | **Stage 3**: "the report takes 40 minutes", ADR 3.1 | The moment Lambda "breaks" |
| 1:28 | Deploy + docker build + local run | |
| 1:35 | ECR push, run-task | While it's PROVISIONING, talk through ADR 3.3 (NAT) |
| 1:45 | Report in the browser | |
| 1:48 | **Stage 4**: the table + 2–3 scenarios from the exercise | |
| 1:56 | Cleanup together | Don't skip it. Run it on screen |

## If you're running late

| Behind by | What to cut |
|---|---|
| 5 min | Stage 1: skip the cold-start `sam logs` |
| 10 min | Stage 2: the Jira exercise becomes a whole-class question |
| 15 min | Stage 3: the instructor runs `scripts/fargate/run-all.sh` on screen. Students do only the local build and run |
| 20+ min | Stage 4 becomes homework. Cleanup stays |

## Common problems

| Problem | Fix |
|---|---|
| `aws login` doesn't exist | Old CLI version. Upgrade the AWS CLI, or use the secrets fallback |
| `sam build` fails on the Python version | Rebuild the Codespace. The image ships with 3.12 |
| `Unable to locate credentials` in `docker run` | The session expired. Run `aws login --remote` again |
| Task stuck in `PENDING`, then fails with `CannotPullContainerError` | No public IP, wrong tag (`v1`), or an account without a default VPC |
| `Value of property ... must be of type String` | They didn't run `source scripts/env.sh` after the deploy |
| `ResourceInUseException` during cleanup | A task is still running. Wait a minute and run it again |
| No throttling in stage 1 | The account limit is 1000. Switch to the reserved concurrency tab |

## Discussion points if there's time left

- **Lambda as a monolith:** where's the line between "one function with a router" and "a container running Flask"?
- **Vendor lock-in:** which parts of the system move to GCP easily, and which don't? (Hint: the image moves, the Event Bus doesn't)
- **Observability:** how do you trace one request through API → Lambda → Bus → Lambda? (X-Ray, correlation IDs)
