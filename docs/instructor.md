# Instructor notes

## Before class

- [ ] Send students [Before class](prework.md) **at least two days ahead**. Most problems happen during account sign-up.
- [ ] Run the whole workshop end to end in a clean account the day before, **from a Codespace**, exactly as a student would. Deploy times vary.
    - Check the region: `check-env.sh` should print `region eu-central-1`, and `sam deploy` should end with `... in eu-central-1`. A previous run of a similar course broke on exactly this.
    - Finish with `scripts/cleanup.sh` and make sure every line under `Verify` is ✔.
- [ ] Open your own Codespace and leave it running.
- [ ] Open two tabs: the [theory slides](slides/index.html) and the [hands-on slides](slides/hands-on.html). The hands-on deck has one step per slide, with the command, the expected result, and the troubleshooting in the speaker notes (press **S**).
- [ ] **Backup:** the stack already deployed in your account, in case the live deploy gets stuck.
- [ ] Bump the terminal font size and use a dark theme.

## Two rules for the whole session

1. **✋ Stop. Your turn.** Every theory section ends with a stop slide. Really stop: ask the pair question, count to 10 in silence, and don't move on until you've heard at least two questions. If nobody talks, ask someone by name, kindly. This is what kept previous classes engaged.
2. **✅ Checkpoints.** After every hands-on step, ask "did it work?" and look around the room. Anyone with a ✋ gets help **before** you continue: if you run ahead, nobody finishes, and lost students start clicking around the console (which is how surprise bills start). A TA walking the room helps a lot.

Switch between zoom levels on purpose: the hands-on part starts and ends with the "🗺️ Zoom out" map. Show it, say where we are, then go into detail.

## Detailed schedule

| Time | What | Tip |
|---|---|---|
| 0:00 | Opening: "Today we don't write code", what "serverless" means, the three pillars | Answer "will this cost me?" right away: no, it's all free tier |
| 0:07 | Lambda + stop | The taxi analogy carries the whole session |
| 0:14 | API Gateway, then DynamoDB + stop | "An API key is not a login". Scan vs get-item comes back in step 7 |
| 0:23 | "Nobody gets left behind" slide, `scripts/check-env.sh` for everyone | First checkpoint: everyone green before the deploy |
| 0:25 | **Hands-on**: read Decisions 1–2 out loud, then deploy | Cover Decisions 3–4 while it deploys |
| 0:37 | Cold start, right after `source scripts/env.sh` | Before anything else calls the API, or the function is already warm |
| 0:42 | No key (403), then adding sites | Ask "who returned the 403?" |
| 1:00 | ☕ Break | |
| 1:10 | Step 7: scan vs get-item | Connect it to the DynamoDB stop question |
| 1:18 | Step 8: the logs | "Which calls are missing?" The 403s never reached Lambda |
| 1:26 | Step 9: change the code, deploy again | Make everyone read the changeset before `y`: only the function changes |
| 1:40 | Step 10: the 429 | "Who stopped us, and did it cost anything?" |
| 1:45 | Check yourself, in pairs | |
| 1:50 | Cleanup together | Don't skip it. Run it on screen, and wait until everyone's `Verify` lines are ✔ |

## If you're running late

| Behind by | What to cut |
|---|---|
| 5 min | Skip the console look in step 7 |
| 10 min | Step 8 (logs) becomes a demo on your screen |
| 15 min | Step 9 (change and redeploy) becomes a demo on your screen. Students skip it |
| 20+ min | "Check yourself" becomes homework. Cleanup stays |

## Common problems

| Problem | Fix |
|---|---|
| `aws login` doesn't exist | Old CLI version. Upgrade the AWS CLI, or use the secrets fallback |
| `sam build` fails on the Python version | Rebuild the Codespace. The image ships with 3.12 |
| No `added_at` after the redeploy in step 9 | The file wasn't saved, or they ran `sam deploy` without `sam build` first |
| `sam logs` prints nothing | The window is too short or logs are still arriving. Use `--start-time '2h ago'`, wait a few seconds |
| Only `200`s in the 429 step | The calls weren't fast enough. Run the loop again right away |
| `sam deploy` goes to the wrong region | They ran it outside the Codespace, or overrode `AWS_REGION`. The repo pins `eu-central-1` in `samconfig.toml` and the Codespace |

## Discussion points if there's time left

- **Lambda as a monolith:** where's the line between "one function with a router" and a web server running Flask?
- **Vendor lock-in:** which parts of what we built move to another cloud easily, and which don't? (Hint: the Python code moves, the API Gateway usage plan and DynamoDB's API don't)
- **What's next for the Uptime Monitor:** what would it take to check every site every 5 minutes, without a user asking?
