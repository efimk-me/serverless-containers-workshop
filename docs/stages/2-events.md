# שלב 2: אירועים ותזמון <span class="time-badge">20 דק׳</span>

**השאלה:** מה מפעיל קוד כשאף משתמש לא לוחץ? ואיך רכיב אחד מודיע לאחר בלי להכיר אותו?

```mermaid
flowchart LR
    SCH[EventBridge Scheduler<br/>rate 5 minutes] -->|time| C[λ checker]
    C --> D[(DynamoDB)]
    C -->|HTTP| W((sites))
    C -->|"PutEvents: SiteDown"| B{{default event bus}}
    B -->|"rule: source=uptime.monitor"| N[λ notifier]
    B -.->|"tomorrow: add more consumers<br/>without touching checker"| X[λ ticketing?]
    style X stroke-dasharray: 5 5
```

## ההחלטות בשלב הזה

!!! adr "החלטה 2.1: EventBridge Scheduler במקום שרת עם cron"

    | | |
    |---|---|
    | **בחרנו** | Scheduler מפעיל Lambda כל 5 דקות |
    | **חלופות** | cron על EC2 · ECS scheduled task · לולאה אינסופית בקונטיינר |
    | **למה** | אין שרת שצריך להיות דלוק 24/7 כדי להריץ 10 שניות של עבודה. 288 הרצות ביום הן חינם |
    | **המחיר** | רזולוציה של דקה לכל היותר. המסירה היא **at-least-once**: הקוד חייב לעמוד בהרצה כפולה (idempotent) |
    | **מתי נבחר אחרת** | בדיקה כל שנייה, או עבודה ארוכה מ־15 דקות → קונטיינר שרץ כל הזמן או ECS scheduled task |

!!! adr "החלטה 2.2: Event Bus בין checker ל-notifier"

    | | |
    |---|---|
    | **בחרנו** | checker מפרסם `SiteDown` ל-bus. חוק מנתב ל-notifier |
    | **חלופות** | checker קורא ל-notifier ישירות · SNS topic · SQS queue |
    | **למה** | **צימוד רופף**: checker לא יודע מי מאזין. מחר מוסיפים מאזין לטיקטים או ל-Slack בלי deploy ל-checker |
    | **המחיר** | קשה יותר לעקוב אחרי זרימה ("מי בכלל מטפל באירוע הזה?"). עוד שירות לנטר. אין סדר מובטח |
    | **מתי נבחר אחרת** | צריך תשובה מיד → קריאה ישירה. צריך לאגור עומס ולעבד בקצב קבוע → SQS. fan-out פשוט עם מעט סינון → SNS |

!!! adr "החלטה 2.3: לפרסם רק שינוי סטטוס"

    | | |
    |---|---|
    | **בחרנו** | אירוע נשלח רק כשאתר **משנה** מצב (UP→DOWN, DOWN→UP) |
    | **חלופות** | אירוע על כל בדיקה |
    | **למה** | אירוע הוא **עובדה עסקית** ("האתר נפל"), לא לוג. פחות רעש, פחות עלות |
    | **המחיר** | צרכן חדש שרוצה היסטוריה מלאה לא יקבל אותה מה-bus |

!!! adr "החלטה 2.4: checker אחד שעובר על כל האתרים"

    | | |
    |---|---|
    | **בחרנו** | Lambda אחת בודקת את כל האתרים בלולאה |
    | **חלופות** | fan-out: checker שולח הודעה ל-SQS לכל אתר, ו-Lambda נפרדת בודקת כל אחד |
    | **למה** | פשוט. עם 10 אתרים זה מסתיים בשניות |
    | **המחיר** | עם 10,000 אתרים וזמן תגובה של 5 שניות לאתר נגיע ל־14 שעות, **הרבה מעבר ל־15 דקות**. זה המקום שבו Lambda נשברת אם לא משנים את הצורה |

## 1. מה השתנה בתבנית?

```bash
diff templates/01-api.yaml templates/02-events.yaml
```

שני משאבים חדשים, ושני סוגי טריגרים: `ScheduleV2` (זמן) ו-`EventBridgeRule` (אירוע).
שימו לב ל-`Timeout: 120` של ה-checker, לעומת 10 של ה-API.

## 2. Deploy

```bash
sam build -t templates/02-events.yaml
sam deploy
```

הפעם ה-changeset מראה רק **Add**. אף משאב קיים לא משתנה.

```bash
source scripts/env.sh
```

## 3. לא מחכים 5 דקות

מפעילים את ה-checker ידנית, בדיוק כמו שה-Scheduler היה עושה:

```bash
aws lambda invoke --function-name $CHECKER_FN /tmp/out.json && cat /tmp/out.json
curl -s $API_URL/sites -H "x-api-key: $API_KEY"
```

האתר הלא קיים עבר ל-`DOWN`, וזה מעבר סטטוס. האם האירוע הגיע ל-notifier?

```bash
sam logs --stack-name uptime-monitor -n NotifierFunction --start-time '5min ago'
```

אתם אמורים לראות `🔴 SiteDown`.

!!! question "הריצו את ה-checker שוב. האם יש אירוע נוסף?"
    לא. הסטטוס לא השתנה. זו החלטה 2.3 בפעולה.

## 4. צפו ב-Scheduler

בקונסול: **Amazon EventBridge → Scheduler → Schedules**.
מצאו את ה-schedule ותראו מתי ההרצה הבאה. בעוד כמה דקות ה-checker ירוץ לבד:

```bash
sam logs --stack-name uptime-monitor -n CheckerFunction --tail
```

## 5. תרגיל חשיבה (בזוגות, 3 דק׳)

הצוות של ה-SRE רוצה שכל `SiteDown` גם יפתח טיקט ב-Jira.

1. אילו קבצים משתנים? (רמז: לא `src/checker`)
2. Jira נפל לשעה. מה קורה לאירועים? איפה הייתם מוסיפים DLQ?
3. ה-checker רץ פעמיים באותה דקה בגלל retry. האם ייפתחו שני טיקטים? איך מונעים את זה?

➡️ [לשלב 3](3-containers.md)
