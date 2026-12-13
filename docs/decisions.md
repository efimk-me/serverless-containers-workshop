# שלב 4: מתי Lambda, מתי קונטיינר, מתי EC2? <span class="time-badge">8 דק׳</span>

בנינו מערכת אחת שמשתמשת בשלושה מודלים של compute. אף אחד מהם לא נבחר "כי הוא טוב יותר".
כל אחד נבחר כי הוא **מתאים לאופי העבודה**.

## הטבלה

| שאלה | Lambda | Fargate | EC2 |
|---|---|---|---|
| **זמן ריצה** | עד 15 דק׳ | ללא הגבלה | ללא הגבלה |
| **זמן עלייה** | מילישניות (cold start עד ~1 שנ׳) | 30 עד 60 שנ׳ | דקות |
| **תעבורה שמתאימה** | קפיצות, דלילה, לא צפויה | יציבה עד בינונית, jobs | קבועה וגבוהה |
| **על מה משלמים** | בקשה + משך | vCPU + GB לשנייה, כל עוד רץ | השרת, גם כשהוא לא עושה כלום |
| **תפעול** | כמעט אפס | image, task def, רשת | OS, patches, scaling, הכל |
| **שליטה** | נמוכה | בינונית | מלאה (GPU, kernel, דיסק מקומי) |
| **אריזה** | zip או image | image | מה שתרצו |
| **ב-Uptime Monitor** | API, checker, notifier | דו"ח ארוך | — |

```mermaid
flowchart TD
    Q1{"runs > 15 min,<br/>or needs to stay up 24/7?"}
    Q1 -->|no| Q2{"traffic spiky / idle<br/>most of the time?"}
    Q2 -->|yes| L[Lambda]
    Q2 -->|"no, steady & high"| Q3
    Q1 -->|yes| Q3{"need GPU, special kernel,<br/>or full host control?"}
    Q3 -->|no| F[Fargate]
    Q3 -->|yes| E[EC2]
    F -.->|"steady load, cost matters,<br/>team can run servers"| E2[ECS on EC2]
    style L fill:#ede7f6
    style F fill:#e0f2f1
    style E fill:#ffebee
```

!!! warning "התרשים הוא נקודת פתיחה, לא תשובה"
    בפועל שוקלים גם מה הצוות כבר יודע להפעיל, איך עושים CI/CD, ואת העלות **בהיקף שלכם**.
    Lambda זולה מאוד ב־1,000 בקשות ביום, ויקרה מאוד ב־1,000 בקשות לשנייה כל היום.

## תרגיל: מה הייתם בוחרים? (בזוגות)

לכל תרחיש: איזה compute, מה מפעיל אותו, ומה ה-trade-off הכי כואב.

1. **תמונת פרופיל:** משתמש מעלה תמונה ל-S3, וצריך ליצור ממנה 3 גדלים.
2. **מודל ML:** הסקה עם GPU, 200 בקשות לשנייה, כל היום.
3. **API לחנות:** שקט כל השנה, ופי 100 בבלאק פריידיי.
4. **עיבוד וידאו:** כל קובץ לוקח בין 5 ל־90 דקות.
5. **שרת WebSocket לצ׳אט:** אלפי חיבורים פתוחים כל הזמן.
6. **גיבוי לילי:** פעם ביום, 3 דקות.

??? success "כיוונים אפשריים (לא התשובה היחידה)"
    1. **Lambda** מטריגר S3. קצר, אסינכרוני, בקפיצות.
    2. **EC2 עם GPU** (או ECS על EC2). Fargate ו-Lambda לא מציעים GPU, והעומס קבוע.
    3. **Lambda** מאחורי API Gateway. לבדוק concurrency limit ו-DB connections לפני בלאק פריידיי.
    4. **Fargate** (או AWS Batch). חלק מהקבצים עוברים 15 דקות.
    5. **Fargate service** מאחורי ALB, או API Gateway WebSocket API. חיבורים ארוכים לא מתאימים ל-Lambda רגילה.
    6. **Lambda + EventBridge Scheduler.** בדיוק מה שבנינו בשלב 2.

➡️ [ניקוי](cleanup.md)
