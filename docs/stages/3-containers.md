# Stage 3: Containers & Fargate <span class="time-badge">25 min</span>

!!! abstract "🗺️ Zoom out: where we are"
    - Stage 1 · a user asks for something: curl → API Gateway → λ api → DynamoDB
    - Stage 2 · nothing asks, it runs on its own: Scheduler → λ checker → Event Bus → λ notifier
    - **▶ Stage 3 · a long job:** Dockerfile → ECR → Fargate → S3 report

**The story:** the manager wants a monthly availability report. In production it scans months of history and runs for **about 40 minutes**.
Lambda stops at 30. We need different compute.

```mermaid
flowchart LR
    subgraph build ["build once (Codespace)"]
        DF[Dockerfile] --> IMG[image<br/>uptime-report:v1]
    end
    IMG -->|docker push| ECR[(ECR)]
    subgraph run ["run anywhere"]
        L["docker run<br/>(your Codespace)"]
        F["ECS Fargate task<br/>(AWS)"]
    end
    IMG --> L
    ECR -->|pull| F
    F --> D[(DynamoDB)]
    F --> S3[(S3 report.html)]
    F --> CW[CloudWatch Logs]
```

!!! danger "Leaving early, or giving up on a stage?"
    Run `scripts/cleanup.sh` before you close the Codespace. It removes everything from every stage, and is safe to run at any point.

!!! info "Cost of this stage"
    Fargate has no free tier. One run of our task (0.25 vCPU, 0.5GB, about a minute, plus a public IP) costs **a fraction of a cent**, and the new-account credits cover it.
    Run the task **once**. Running it ten times is still cheap, but there's nothing new to learn from it.

## Decisions in this stage

!!! adr "Decision 3.1: Fargate for the report job"

    | | |
    |---|---|
    | **We chose** | A container running as an ECS task on Fargate |
    | **Alternatives** | Lambda (split into chunks under 30 min) · EC2 · AWS Batch · Step Functions + Lambda |
    | **Why** | No time limit. No server to manage. You pay only for the minutes the job runs |
    | **The cost** | 30 to 60 seconds of startup (download the image + start it), versus milliseconds on Lambda. No free tier. You now manage an image, networking and IAM roles |
    | **When we'd choose differently** | Work splits into small steps → Step Functions + Lambda. Runs 24/7 under steady load → EC2 (or ECS on EC2) is cheaper. Thousands of jobs in a queue → AWS Batch |

!!! adr "Decision 3.2: `run-task`, not an ECS Service"

    | | |
    |---|---|
    | **We chose** | A one-off run that ends when the process exits |
    | **Alternatives** | An ECS Service that keeps N tasks alive at all times |
    | **Why** | A report is a **batch job**: it has a start and an end |
    | **When we'd choose differently** | A web server, an API holding open connections, a worker pulling from a queue → Service (usually behind an ALB) |

!!! adr "Decision 3.3: Public subnet with a public IP"

    | | |
    |---|---|
    | **We chose** | The task runs in the default VPC with `assignPublicIp=ENABLED` |
    | **Alternatives** | Private subnet + NAT Gateway · private subnet + VPC endpoints (private doors into ECR, S3, DynamoDB, Logs) |
    | **Why** | The task has to reach ECR to download the image. This is the only way with no monthly fixed cost |
    | **The cost** | The task has a public internet address. The security group (a firewall that allows nothing in) is the only protection |
    | **When we'd choose differently** | Almost always in production. A NAT Gateway costs ~$35/month **just for existing**, one of the most common billing surprises |

!!! adr "Decision 3.4: Two IAM roles"

    | | |
    |---|---|
    | **Execution role** | Used by **ECS** to start the task: pull the image from ECR and write logs |
    | **Task role** | Used by **your code** inside the container: `dynamodb:Scan` on one table, `s3:PutObject` on one bucket |
    | **Why separate them** | Your code doesn't need permission to pull images, and ECS doesn't need access to your data. Least privilege at every layer |

!!! adr "Decision 3.5: Part in SAM, part in the CLI"

    | | |
    |---|---|
    | **We chose** | Bucket, roles and log group in SAM. ECR, cluster, task definition and run-task by hand with the CLI |
    | **Why** | So you can **see** every moving part. This is a teaching decision, not an industry one |
    | **In industry** | Everything is in IaC. CI builds the image, pushes it to ECR tagged with the commit, and updates the task definition. Nobody runs `docker push` from a laptop |

## 1. Deploy the supporting infrastructure

```bash
sam build -t templates/03-container-infra.yaml
sam deploy
source scripts/env.sh
```

!!! checkpoint "Checkpoint: the supporting infrastructure exists"
    `REPORTS_BUCKET` now has a value instead of `(not deployed yet)`.

## 2. The image

Open [`report/Dockerfile`](https://github.com/having-fun-serverless/serverless-containers-workshop/blob/main/report/Dockerfile).
Each instruction is a layer. Why is `requirements.txt` copied **before** the code?

```bash
docker build --platform linux/amd64 -t uptime-report:local report/
docker history uptime-report:local
docker images uptime-report
```

(`--platform linux/amd64` builds for the same processor type the Fargate task uses. In the Codespace it changes nothing; on an Apple-silicon Mac it's what makes the image run on Fargate.)

!!! checkpoint "Checkpoint: you have an image"
    `docker images uptime-report` shows one image tagged `local`, around 150–200MB. `docker history` shows one line per Dockerfile instruction.

    **Doesn't match?** `Cannot connect to the Docker daemon` → Docker isn't running in your Codespace: raise your hand (a Codespace rebuild usually fixes it).

!!! question "Change a line in `report.py` and build again"
    Which layers were rebuilt, and which came from the cache? What would happen if `COPY report.py` came before `pip install`?

## 3. Build once, run anywhere: first on your machine

```bash
docker run --rm \
  --env-file <(aws configure export-credentials --format env-no-export) \
  -e AWS_REGION -e TABLE_NAME -e REPORTS_BUCKET \
  uptime-report:local
```

The container ran in your Codespace, read from DynamoDB and wrote to S3. Notice `host=` in the output.
**All configuration came from environment variables.** In a moment, the same image will run on AWS with no changes.

!!! checkpoint "Checkpoint: the container ran locally"
    Two lines: `report job started on host=...` and `wrote s3://.../reports/....html (3 sites)`.

    **Doesn't match?** `Unable to locate credentials` → your AWS session expired, run `aws login --remote`. `NoSuchBucket` or an empty bucket name → run `source scripts/env.sh`.

## 4. Registry: ECR

```bash
aws ecr create-repository --repository-name $ECR_REPO \
  --image-scanning-configuration scanOnPush=true
```

```bash
aws ecr get-login-password | docker login --username AWS --password-stdin ${ECR_URI%%/*}
docker tag uptime-report:local $ECR_URI:v1
docker push $ECR_URI:v1
```

In the console: **ECR → uptime-report**. Find the digest (`sha256:...`) and the security scan results.

!!! checkpoint "Checkpoint: the image is in ECR"
    `docker login` printed `Login Succeeded`, and `docker push` ended with a line like `v1: digest: sha256:... size: ...`.

    **Doesn't match?** `RepositoryAlreadyExistsException` on create → fine, you already created it, carry on. `no basic auth credentials` on push → run the `docker login` line again.

!!! tip "Tag or digest?"
    `v1` is a name that another push can move to different content. `sha256:...` is the content itself.
    In production, set ECR to **immutable tags**, or deploy by digest.

## 5. ECS: cluster, task definition, task

```bash
aws ecs create-cluster --cluster-name uptime
```

The task definition is the contract: image, CPU, memory, roles, env vars and logs.
Open [`report/taskdef.template.json`](https://github.com/having-fun-serverless/serverless-containers-workshop/blob/main/report/taskdef.template.json) and find each of them.

```bash
scripts/fargate/render-taskdef.sh > /tmp/taskdef.json
aws ecs register-task-definition --cli-input-json file:///tmp/taskdef.json \
  --query 'taskDefinition.taskDefinitionArn'
```

!!! checkpoint "Checkpoint: the task definition is registered"
    You get an ARN ending in `task-definition/uptime-report:1` (or a higher number if you ran it before).

    **Doesn't match?** An error about an empty role or image → `source scripts/env.sh` and render again.

Run it on Fargate. First, find a subnet in your account's default network (the *default VPC*):

```bash
SUBNET=$(aws ec2 describe-subnets --filters Name=default-for-az,Values=true \
  --query 'Subnets[0].SubnetId' --output text)
echo $SUBNET
```

!!! checkpoint "Checkpoint: you have a subnet"
    `echo $SUBNET` prints something like `subnet-0abc123...`.

    **Prints `None`?** Your account has no default VPC (some accounts delete it). Create one; it's free, and `cleanup.sh` doesn't need to remove it:

    ```bash
    aws ec2 create-default-vpc
    ```

    Then run the `SUBNET=...` line again.

Now start the task:

```bash

TASK_ARN=$(aws ecs run-task --cluster uptime --launch-type FARGATE \
  --task-definition uptime-report \
  --network-configuration "awsvpcConfiguration={subnets=[$SUBNET],assignPublicIp=ENABLED}" \
  --query 'tasks[0].taskArn' --output text)
echo $TASK_ARN
```

Watch the lifecycle. Run this a few times:

```bash
aws ecs describe-tasks --cluster uptime --tasks $TASK_ARN --query 'tasks[0].lastStatus'
```

`PROVISIONING` → `PENDING` → `RUNNING` → `STOPPED`. **That's the startup time Lambda doesn't have.**

```bash
aws logs tail $REPORT_LOG_GROUP --follow
```

(The task "works hard" for 30 seconds, via `SIMULATED_WORK_SECONDS`. Press **Ctrl+C** once you see the `wrote s3://...` line.)

!!! checkpoint "Checkpoint: the task ran on Fargate"
    `lastStatus` went to `STOPPED`, and the logs show `report job started on host=ip-...` and `wrote s3://...`.

    **Doesn't match?** Stuck in `PENDING` for minutes, then `STOPPED`. Read why:

    ```bash
    aws ecs describe-tasks --cluster uptime --tasks $TASK_ARN --query 'tasks[0].stoppedReason'
    ```

    - `ResourceInitializationError ... i/o timeout` or `CannotPullContainerError` → the task couldn't reach ECR: no public IP, or a security group with no outbound rules. Raise your hand.
    - `... not found` / `manifest unknown` → the `v1` tag isn't in ECR: push it again.
    - `AccessDenied` → the execution role.

    No logs yet, but `RUNNING` → the task is still starting, wait 30 seconds.

## 6. The report

```bash
KEY=$(aws s3 ls s3://$REPORTS_BUCKET/reports/ | sort | tail -1 | awk '{print $4}')
aws s3 presign s3://$REPORTS_BUCKET/reports/$KEY --expires-in 600
```

Open the link in your browser. Look at `Generated on`: the hostname differs from your local run.

!!! checkpoint "Checkpoint: the report is in your browser"
    An HTML page with your sites and their availability. `Generated on` shows an `ip-...` host, not your Codespace.

!!! note "Stuck?"
    `scripts/fargate/run-all.sh` runs steps 4 and 5 in one go.

## Check yourself

1. The task fails with `CannotPullContainerError`. Which three things would you check? (Hint: network, role, tag)
2. The code got `AccessDenied` on S3. Which of the two roles is missing a permission?
3. The report has to run every day at 06:00. What do you add? (Hint: the same Scheduler from stage 2 can trigger ECS RunTask)
4. Could you run the same image on Lambda? What would you need to change, and what would still limit you?

!!! abstract "🗺️ Zoom out: the whole system"
    One system, three kinds of compute: Lambda for the short work a user or a clock triggers, and a container on Fargate for the long job.
    Same image on your Codespace and on AWS. Next: how to choose between them, in general.

➡️ [On to stage 4: When to use what](../decisions.md)
