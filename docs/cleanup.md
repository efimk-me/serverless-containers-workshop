# Cleanup (required)

```bash
scripts/cleanup.sh
```

Safe to run at any point, and more than once: after stage 1, after stage 3, or if you're leaving early.

The script deletes, in order:

1. ECS: stops tasks, deletes the cluster and the task definitions.
2. ECR: deletes the repository and its images.
3. S3: empties the reports bucket. CloudFormation won't delete a bucket that still has files in it.
4. CloudFormation: `sam delete` removes the stack, and the build files SAM uploaded for it.
5. CloudWatch Logs: deletes the log groups the Lambda functions created on their own. They aren't part of the stack, so CloudFormation doesn't know about them.
6. Checks that nothing is left, and prints ✔ or ✘ for each kind of resource.

!!! question "Why in this order?"
    Everything we created with the CLI is unknown to CloudFormation, so it won't be deleted with the stack.
    That's another cost of "part IaC, part manual": **someone has to remember**.

## Verify

The last lines of the script should all be ✔:

```text
== Verify: is anything left?
  ✔ no CloudFormation stack uptime-monitor
  ✔ no ECS cluster uptime
  ✔ no ECR repository uptime-report
  ✔ no workshop log groups
```

Then: **Codespaces → Stop** (or Delete) your Codespace.

!!! info "One thing SAM leaves on purpose"
    The first `sam deploy` in an account creates a small helper stack, `aws-sam-cli-managed-default`, with a bucket for build files. SAM reuses it for **every** SAM project in that region, so the script doesn't delete it by default: if you use SAM for anything else, deleting it would break those deploys. It costs nothing when empty.

    If this account was **only** for the workshop and you want it completely empty:

    ```bash
    scripts/cleanup.sh --include-sam-bucket
    ```

Billing can lag up to 24 hours. The Zero spend budget will alert you if anything is left.
