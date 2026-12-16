# Before class (required, ~20 min)

There's no time for installs during class. If you show up without this done, you'll be watching the instructor's screen.

## 1. AWS account

1. Sign up at [aws.amazon.com/free](https://aws.amazon.com/free/) and choose the **Free plan**.
   A new account gets credits that easily cover the whole workshop.
2. **Don't work as the root user.** Create a user in IAM Identity Center, or an IAM user with `AdministratorAccess`, and sign in with it.
3. **Set a budget alert.** Billing → Budgets → Create budget → **Zero spend budget**.
   You'll get an email for every cent that leaves the free tier.

!!! tip "Why this matters"
    Most "$3,000 bill" stories start with a resource someone forgot to delete.
    A budget alert is the first architectural control every account needs.

## 2. Workspace in Codespaces

Everyone works in exactly the same environment: Python, Docker, AWS CLI and SAM are preinstalled.

1. Go to the [workshop repo](https://github.com/having-fun-serverless/serverless-containers-workshop).
2. **Code → Codespaces → Create codespace on main.**
3. Wait ~3 minutes until `Ready.` appears in the terminal.

!!! info "Codespaces cost"
    A personal GitHub account gets 120 free core-hours a month (~60 hours on a 2-core machine).
    After class: **Codespaces → Stop**.

## 3. Sign in to AWS from the Codespace

```bash
aws login --remote
```

The command prints a link. Open it in your browser, sign in with the user you created, and paste the code you get back into the terminal.

??? note "Not working? Fallback: access keys as Codespaces secrets"
    1. In IAM, create an access key for your user.
    2. In GitHub: **Settings → Codespaces → Secrets**, add `AWS_ACCESS_KEY_ID` and `AWS_SECRET_ACCESS_KEY`, with access to this repo.
    3. Rebuild the Codespace.

    **Never** paste keys into a file in the repo.

## 4. Check

```bash
scripts/check-env.sh
```

You should see only ✔, and the last line says `All good — see you in class 🚀`.
Any ✘? Fix it now using the hint on that line. If you can't, email the instructor **before** class, not during it.
