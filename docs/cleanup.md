# Cleanup (required)

```bash
scripts/cleanup.sh
```

The script deletes, in order:

1. ECS: stops tasks, deletes the cluster and the task definitions.
2. ECR: deletes the repository and its images.
3. S3: empties the reports bucket. CloudFormation won't delete a bucket that still has files in it.
4. CloudFormation: `sam delete` removes everything else.

!!! question "Why in this order?"
    Everything we created with the CLI is unknown to CloudFormation, so it won't be deleted with the stack.
    That's another cost of "part IaC, part manual": **someone has to remember**.

## Verify

- **CloudFormation → Stacks:** no `uptime-monitor`.
- **ECR:** no `uptime-report`.
- **ECS → Clusters:** no `uptime`.
- **Codespaces:** Stop (or Delete) your Codespace.

Billing can lag up to 24 hours. The Zero spend budget will alert you if anything is left.
