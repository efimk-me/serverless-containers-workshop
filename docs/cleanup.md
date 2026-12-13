# ניקוי (חובה)

```bash
scripts/cleanup.sh
```

הסקריפט מוחק לפי הסדר:

1. ECS: עוצר tasks, מוחק את ה-cluster ואת ה-task definitions.
2. ECR: מוחק את ה-repository עם ה-images.
3. S3: מרוקן את באקט הדוחות. CloudFormation לא מוחק באקט שיש בו קבצים.
4. CloudFormation: `sam delete` מוחק את כל השאר.

!!! question "למה דווקא בסדר הזה?"
    כל מה שיצרנו ב-CLI לא מוכר ל-CloudFormation, ולכן לא יימחק איתו.
    זה עוד מחיר של "חלק ב-IaC, חלק ידני": **מישהו צריך לזכור**.

## בדיקה

- **CloudFormation → Stacks:** אין `uptime-monitor`.
- **ECR:** אין `uptime-report`.
- **ECS → Clusters:** אין `uptime`.
- **Codespaces:** Stop (או Delete) ל-Codespace.

Billing מתעדכן עד 24 שעות אחורה. ה-Zero spend budget יתריע אם משהו נשאר.
