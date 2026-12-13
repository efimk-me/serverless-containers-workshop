# לפני המפגש (חובה, כ־20 דקות)

במפגש אין זמן להתקנות. מי שמגיע בלי זה, מסתכל על המסך של המרצה.

## 1. חשבון AWS

1. פתחו חשבון ב-[aws.amazon.com/free](https://aws.amazon.com/free/) ובחרו ב-**Free plan**.
   חשבון חדש מקבל קרדיט שמכסה בקלות את כל הוורקשופ.
2. **אל תעבדו עם משתמש ה-root.** צרו משתמש ב-IAM Identity Center או משתמש IAM עם `AdministratorAccess`, והתחברו איתו.
3. **הגדירו התראת תקציב.** Billing → Budgets → Create budget → **Zero spend budget**.
   ככה תקבלו מייל על כל סנט שיוצא מהשכבה החינמית.

!!! tip "למה זה חשוב"
    רוב הסיפורים על "חשבונית של 3,000$" מתחילים במשאב ששכחו למחוק.
    התראת תקציב היא הבקרה הארכיטקטונית הראשונה שכל חשבון צריך.

## 2. סביבת עבודה ב-Codespaces

כולם עובדים באותה סביבה בדיוק: Python, Docker, AWS CLI ו-SAM כבר מותקנים.

1. היכנסו ל[ריפו של הוורקשופ](https://github.com/having-fun-serverless/serverless-containers-workshop).
2. **Code → Codespaces → Create codespace on main.**
3. חכו כ־3 דקות עד שמופיע `Ready.` בטרמינל.

!!! info "עלות Codespaces"
    לחשבון GitHub אישי יש 120 core-hours בחודש בחינם (כ־60 שעות במכונה של 2 ליבות).
    בסוף המפגש: **Codespaces → Stop**.

## 3. התחברות ל-AWS מתוך ה-Codespace

```bash
aws login --remote
```

הפקודה מדפיסה קישור. פתחו אותו בדפדפן, התחברו עם המשתמש שיצרתם, והדביקו בחזרה את הקוד שמתקבל.

??? note "לא עובד? חלופה: access keys כ-Codespaces secrets"
    1. ב-IAM צרו access key למשתמש שלכם.
    2. ב-GitHub: **Settings → Codespaces → Secrets** והוסיפו `AWS_ACCESS_KEY_ID` ו-`AWS_SECRET_ACCESS_KEY`, עם גישה לריפו הזה.
    3. עשו Rebuild ל-Codespace.

    **לעולם לא** מדביקים מפתחות לקובץ בריפו.

## 4. בדיקה

```bash
scripts/check-env.sh
```

צריך לראות רק ✔. שימו לב לשורה האחרונה:

```text
✔ Lambda concurrency limit in this account: 10
```

זכרו את המספר הזה. נחזור אליו.
