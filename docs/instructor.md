# Instructor notes

## Before class

- [ ] Send students [Before class](prework.md) **at least two days ahead**. Most problems happen during account sign-up.
- [ ] Run the whole workshop end to end in a clean account the day before, **from a Codespace**, exactly as a student would. Deploy times vary.
    - Check the region: `check-env.sh` should print `region eu-central-1`, and `sam deploy` should end with `... in eu-central-1`. A previous run of a similar course broke on exactly this.
    - Finish with `scripts/cleanup.sh` and make sure every line under `Verify` is ✔.
- [ ] Open your own Codespace and leave it running.
- [ ] Open two tabs: the [theory slides](slides/index.html) and the [hands-on slides](slides/hands-on.html). The hands-on deck has one step per slide, with the command, the expected result, and the troubleshooting in the speaker notes (press **S**).
- [ ] **Backup:** a full stage 3 stack already running in your account, in case the live deploy gets stuck.
- [ ] Bump the terminal font size and use a dark theme.

## Two rules for the whole session

1. **✋ Stop. Your turn.** Every theory section ends with a stop slide. Really stop: ask the pair question, count to 10 in silence, and don't move on until you've heard at least two questions. If nobody talks, ask someone by name, kindly. This is what kept previous classes engaged.
2. **✅ Checkpoints.** After every hands-on step, ask "did it work?" and look around the room. Anyone with a ✋ gets help **before** you continue: if you run ahead, nobody finishes, and lost students start clicking around the console (which is how surprise bills start). A TA walking the room helps a lot.

Switch between zoom levels on purpose: every section and stage starts and ends with the "🗺️ Zoom out" map. Show it, say where we are, then go into detail.

## Detailed schedule

| Time | What | Tip |
|---|---|---|
| 0:00 | Opening: "Today we don't write code", what "serverless" means, the system, the demo and its cost | Answer "will this cost me?" right away |
| 0:05 | Theory 1–2: spectrum and Lambda + 2 stops | The taxi vs car analogy carries the whole session |
| 0:13 | Theory 3–4: API GW and EventBridge + 2 stops | "An API key is not a login" |
| 0:19 | Theory 5–6: containers and ECS + 2 stops | Keep it short. Most of the understanding comes in stage 3 |
| 0:24 | "Nobody gets left behind" slide, `scripts/check-env.sh` for everyone | First checkpoint: everyone green before stage 1 |
| 0:25 | **Stage 1**: read ADRs 1.1–1.2 out loud, then deploy | Cover 1.3–1.4 while it deploys |
| 0:35 | Cold start, right after `source scripts/env.sh` | Before anything else calls the API, or the function is already warm |
| 0:38 | curl, 403, adding sites | Ask "who returned the 403?" |
| 0:44 | The 429 from the usage plan | "Who stopped us, and did it cost anything?" |
| 0:50 | ☕ Break | Before the break: whoever is done kicks off the stage 2 deploy |
| 1:05 | **Stage 2**: ADRs 2.1–2.2, deploy | |
| 1:12 | Manual invoke, notifier logs | |
| 1:18 | Jira exercise in pairs | Question 3 (idempotency) is the important one |
| 1:25 | **Stage 3**: "the report takes 40 minutes", ADR 3.1 | The moment Lambda "breaks" |
| 1:28 | Deploy + docker build + local run | |
| 1:36 | ECR push, run-task | While it's PROVISIONING, talk through ADR 3.3 (NAT) |
| 1:46 | Report in the browser | |
| 1:50 | **Stage 4**: the "pick by the shape of the work" slide | The scenarios stay on the "When to use what" page, as homework |
| 1:55 | Cleanup together | Don't skip it. Run it on screen, and wait until everyone's `Verify` lines are ✔ |

## If you're running late

| Behind by | What to cut |
|---|---|
| 5 min | Stage 1: skip the cold start |
| 10 min | Stage 2: the Jira exercise becomes a whole-class question |
| 15 min | Stage 3: the instructor runs `scripts/fargate/run-all.sh` on screen. Students do only the local build and run |
| 20+ min | Stage 4 becomes homework. Cleanup stays |

## Common problems

| Problem | Fix |
|---|---|
| `aws login` doesn't exist | Old CLI version. Upgrade the AWS CLI, or use the secrets fallback |
| `sam build` fails on the Python version | Rebuild the Codespace. The image ships with 3.12 |
| `Unable to locate credentials` in `docker run` | The session expired. Run `aws login --remote` again |
| Task stuck in `PENDING`, then `ResourceInitializationError ... i/o timeout` (or `CannotPullContainerError`) | The task can't reach ECR: no public IP, or a security group with **no outbound rules**. That happens in org-managed (Control Tower) accounts, where the default security group is locked down. Students' own new accounts are fine |
| `SUBNET` is `None` | No default VPC in the account. `aws ec2 create-default-vpc` (free) |
| `Value of property ... must be of type String` | They didn't run `source scripts/env.sh` after the deploy |
| `ResourceInUseException` during cleanup | A task is still running. Wait a minute and run it again |
| Only `200`s in the 429 step | The calls weren't fast enough. Run the loop again right away |
| `sam deploy` goes to the wrong region | They ran it outside the Codespace, or overrode `AWS_REGION`. The repo pins `eu-central-1` in `samconfig.toml` and the Codespace |

## Discussion points if there's time left

- **Lambda as a monolith:** where's the line between "one function with a router" and "a container running Flask"?
- **Vendor lock-in:** which parts of the system move to GCP easily, and which don't? (Hint: the image moves, the Event Bus doesn't)
- **Observability:** how do you trace one request through API → Lambda → Bus → Lambda? (X-Ray, correlation IDs)
