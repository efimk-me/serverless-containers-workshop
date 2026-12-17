# Cleanup (required)

```bash
scripts/cleanup.sh
```

Safe to run at any point, and more than once: at the end of class, or if you're leaving early.

The script deletes, in order:

1. CloudFormation: `sam delete` removes the stack (API Gateway, the function, the table, the role, the API key), and the build files SAM uploaded for it.
2. CloudWatch Logs: deletes the log group the function created on its own. It isn't part of the stack, so CloudFormation doesn't know about it.
3. Checks that nothing is left, and prints ✔ or ✘ for each.

!!! question "Why is the log group a separate step?"
    Lambda creates its log group the first time the function writes a log line, not CloudFormation. So the stack doesn't know it exists, and won't delete it.
    Anything a template didn't create, **someone has to remember** to delete.

## Verify

The last lines of the script should all be ✔:

```text
== Verify: is anything left?
  ✔ no CloudFormation stack uptime-monitor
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
