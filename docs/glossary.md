# Glossary

Every term we use today, in plain words. If a word in the guide isn't here, ask: that's a bug in the guide.

## The big ideas

| Term | In plain words | Think of it as |
|---|---|---|
| **Serverless** | There are servers, but you never see, patch or pay for them while idle. You pay for the time your code actually runs | A taxi instead of owning or leasing a car |
| **Compute** | Wherever your code actually runs: a server, a container, a function | The engine |
| **Trigger** | The thing that makes code run: an HTTP request, a timer, a file upload, a message | A doorbell |
| **Synchronous** | The caller waits for the answer | A phone call |
| **Asynchronous** | The caller sends and moves on. The answer (if any) comes later | A text message |
| **Event** | A short message announcing that something happened ("a site went down") | A news headline |
| **Idempotent** | Running it twice has the same effect as running it once. Needed because AWS may deliver the same event twice | Pressing an elevator button again doesn't call two elevators |
| **Cold start** | The extra delay the first time AWS prepares an environment for your function | Starting a car on a cold morning |
| **Free tier / credits** | What AWS gives new accounts for free. Today's workshop fits inside it, except a fraction of a cent of Fargate, which the credits cover | A welcome voucher |

## AWS services we use

| Service | What it does in our system | Think of it as |
|---|---|---|
| **EC2** | A virtual machine you rent by the hour. AWS owns the hardware, you run everything on it | Leasing a car |
| **Lambda** | Runs a function only when it's triggered: our `api`, `checker` and `notifier` | A light with a motion sensor |
| **API Gateway** | The public address of our API. Checks the API key and the usage limits before Lambda runs | A building's reception desk |
| **DynamoDB** | The database that stores the list of sites and their status | A big shared spreadsheet, looked up by key |
| **EventBridge Scheduler** | Runs the `checker` every 5 minutes | An alarm clock |
| **EventBridge event bus** | Carries `SiteDown` events from the checker to whoever listens | A radio station |
| **Rule** (EventBridge) | "Events that look like X go to target Y" | A mail-sorting rule |
| **ECR** | Stores our container images | A supermarket freezer for ready meals |
| **ECS** | The service that runs containers | A kitchen that heats the meals |
| **Fargate** | ECS mode where AWS supplies the machines too | Renting a car by the hour |
| **S3** | Stores files: our HTML report | A bottomless shared drive |
| **CloudWatch Logs** | Where every `print()` from our code ends up | The system's diary |
| **CloudFormation** | Creates and deletes all the resources described in a template, as one unit (a *stack*) | A builder working from a blueprint |
| **SAM** | A shorter way to write CloudFormation for serverless apps, plus the `sam` command | Shorthand for the blueprint |
| **IAM role** | A set of permissions that a service (not a person) wears | A staff badge that only opens certain doors |

## Words from the hands-on part

| Term | In plain words |
|---|---|
| **Template** | A file (`templates/*.yaml`) that describes the resources we want. The source of truth |
| **Stack** | Everything CloudFormation created from one template. Deleting the stack deletes all of it |
| **Changeset** | The list of what a deploy *will* create, change or delete, shown before it happens |
| **Drift** | When the real resources no longer match the template, because someone changed them by hand |
| **API key** | A string that tells the gateway which client is calling, so it can apply usage limits. **Not a password**: whoever holds it gets in |
| **Usage plan** | The limits attached to an API key: requests per second, and a burst |
| **403 / 429 / 500** | HTTP answers: *forbidden* (no or wrong key), *too many requests* (you hit the limit), *server error* (something broke) |
| **Dead-letter queue (DLQ)** | Where AWS puts events it couldn't deliver after retrying, so they aren't lost |
| **Dockerfile** | The recipe for an image |
| **Image** | The built, sealed package: code + libraries + runtime |
| **Layer** | One step of the recipe, saved separately so Docker can reuse it |
| **Container** | A running copy of an image |
| **Tag / digest** | `v1` is a label you can move. `sha256:…` is the content's fingerprint and never changes |
| **Task definition** | The order form for ECS: image, CPU, memory, settings, roles, logs |
| **Task** | One run of a task definition. Ends when the program exits |
| **Service** (ECS) | "Always keep N tasks running", for websites and workers |
| **Execution role / task role** | The badge ECS uses to start your container / the badge your code uses inside it |
| **VPC / subnet** | Your private network in AWS, and a slice of it |
| **Public IP** | An internet address for the task, so it can reach ECR to download the image |
| **NAT Gateway** | A way for private machines to reach the internet. Costs ~$35/month just for existing: a classic surprise bill |
| **Environment variable** | A setting passed to the program from outside (`TABLE_NAME`), so the same image works anywhere |
| **Codespace** | A ready-made computer in the browser, with all the tools installed |
