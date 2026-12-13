# חלק א׳: תיאוריה <span class="time-badge">20 דק׳</span>

המטרה של החלק הזה היא לא לזכור פרמטרים.
המטרה היא להכיר את **השאלות** שארכיטקט שואל לפני שהוא בוחר איפה קוד ירוץ.

## 1. הספקטרום: כמה שליטה אתם רוצים לקנות?

```mermaid
flowchart LR
    A["EC2<br/>you manage: OS, patches,<br/>scaling, capacity"] --> B["ECS on EC2<br/>you manage: the servers<br/>under the containers"]
    B --> C["ECS Fargate<br/>you manage: the image<br/>and the task size"]
    C --> D["Lambda<br/>you manage: the function code"]
    style A fill:#ffebee
    style D fill:#e8f5e9
```

ככל שזזים ימינה:

- **פחות עבודת תפעול.** אין שרתים, אין patching, אין capacity planning.
- **פחות שליטה.** מגבלות זמן ריצה, זיכרון, רשת וסביבת ריצה.
- **מודל תמחור אחר.** משלמים על שימוש בפועל ולא על זמן שהשרת דלוק.

אין צד "נכון". יש התאמה בין הספקטרום לבין **אופי העבודה**.

---

## 2. Lambda

**הרעיון:** אירוע נכנס, פונקציה רצה, תוצאה יוצאת. AWS מנהלת את כל השאר.

### שלוש דרכים להפעיל Lambda

| סוג | דוגמאות | מי מחכה לתשובה? | מה קורה בכישלון? |
|---|---|---|---|
| **סינכרוני** | API Gateway, Function URL, ALB | הלקוח מחכה | השגיאה חוזרת ללקוח |
| **אסינכרוני** | EventBridge, S3, SNS | אף אחד | AWS מנסה שוב (עד 2 פעמים), ואז DLQ / destination |
| **Polling** | SQS, Kinesis, DynamoDB Streams | אף אחד | ההודעה חוזרת לתור |

!!! question "שאלה לכיתה"
    משתמש לוחץ "שלם". האם החיוב צריך לרוץ בטריגר סינכרוני או אסינכרוני? מה המחיר של כל בחירה?

### המגבלות שמעצבות ארכיטקטורה

| מגבלה | ערך | למה זה משנה |
|---|---|---|
| זמן ריצה מקסימלי | **15 דקות** | עבודה ארוכה יותר? צריך לפרק אותה או לעבור לקונטיינר (שלב 3) |
| זיכרון | 128MB עד 10GB | זיכרון קונה גם CPU באופן יחסי |
| Payload סינכרוני | 6MB | קבצים גדולים עוברים דרך S3, לא דרך הפונקציה |
| Concurrency לחשבון | 1,000 ברירת מחדל, **בחשבון חדש לפעמים 10** | זו התקרה של כל הפונקציות יחד |

### Cold start

```mermaid
sequenceDiagram
    participant R as Request
    participant L as Lambda service
    participant E as Execution environment
    R->>L: invoke
    alt no warm environment
        L->>E: create microVM, download code
        E->>E: INIT: imports, clients, globals (cold start)
    end
    L->>E: run handler()
    E-->>R: response
    Note over E: stays warm for a while,<br/>next request skips INIT
```

- **מה זה:** הזמן שלוקח להקים סביבת ריצה חדשה. ב-Python בדרך כלל 100ms עד שניה.
- **מתי זה כואב:** API שמשתמש מחכה לו, עם תעבורה דלילה.
- **מה עושים:** קוד init רזה, Provisioned Concurrency, SnapStart, או לבחור compute שתמיד דלוק.

### Concurrency: הנוסחה היחידה שכדאי לזכור

> **concurrency = בקשות לשנייה × משך בקשה בשניות**

100 בקשות לשנייה × 200ms = **20** סביבות במקביל.
100 בקשות לשנייה × 2 שניות = **200** סביבות במקביל.

שימו לב: הפונקציה **האיטית** צורכת יותר concurrency, לא הפופולרית.
כשעוברים את התקרה, מקבלים **throttling**. נראה את זה בשלב 1.

---

## 3. API Gateway

**הרעיון:** הדלת הקדמית. ניתוב, אימות, הגבלת קצב, ורק אחר כך הקוד שלכם.

| אפשרות | מתי | מחיר למיליון בקשות |
|---|---|---|
| **REST API** | צריך API keys, usage plans, WAF, transformation | ~3.5$ |
| **HTTP API** | רוב ה-APIs החדשים, אימות JWT מובנה | ~1$ |
| **Lambda Function URL** | endpoint פשוט לפונקציה אחת, בלי gateway | חינם (משלמים רק על Lambda) |

### אימות: מי אתה ומה מותר לך

| מנגנון | מה הוא עושה באמת |
|---|---|
| **API key** | **מזהה** לקוח לצורך מכסות והגבלת קצב. **זה לא אימות.** מפתח שדלף נותן גישה מלאה |
| **IAM (SigV4)** | שירות AWS מדבר עם שירות AWS |
| **JWT / Cognito** | משתמשי קצה. הטוקן נבדק ב-gateway, לפני הקוד |
| **Lambda authorizer** | לוגיקה מותאמת אישית (למשל בדיקה מול מערכת חיצונית) |

---

## 4. EventBridge

לשירות שני פנים:

=== "Scheduler: לפי זמן"

    `rate(5 minutes)` או `cron(0 8 * * ? *)` עם אזור זמן.
    מחליף את ה-cron שהיה פעם יושב על שרת ונופל איתו.

=== "Event Bus: לפי אירוע"

    רכיב מפרסם עובדה ("אתר נפל"). חוקים (rules) מסננים לפי תבנית ומנתבים ליעדים.
    **המפרסם לא יודע מי מאזין.** אפשר להוסיף מאזין חדש בלי לגעת בו.

```mermaid
flowchart LR
    P[checker] -->|"SiteDown"| B{{event bus}}
    B -->|rule: SiteDown| N[notifier]
    B -->|rule: SiteDown| T[create ticket]
    B -->|rule: everything| A[archive / analytics]
```

!!! question "שאלה לכיתה"
    למה לא פשוט לקרוא ל-notifier ישירות מה-checker? מה מרוויחים, ומה מפסידים?

---

## 5. קונטיינרים: image, Dockerfile, ECR

| מושג | במשפט אחד |
|---|---|
| **Image** | צילום קפוא של מערכת קבצים: OS בסיסי, runtime, תלויות, קוד. בנוי משכבות |
| **Dockerfile** | המתכון לבניית ה-image. כל שורה היא שכבה |
| **Container** | image שרץ. תהליך מבודד |
| **Registry (ECR)** | המחסן של ה-images. כמו GitHub, רק ל-images |
| **Tag / Digest** | `v1` הוא שם שאפשר להזיז. `sha256:...` הוא תוכן שלא משתנה |

**הרעיון הארכיטקטוני:** בונים פעם אחת, מריצים בכל מקום.
אותו image רץ על הלפטופ, ב-Fargate, ב-Kubernetes וגם ב-Lambda (container image עד 10GB).
ה-image הוא יחידת האריזה. **איפה** הוא רץ זו החלטה נפרדת.

---

## 6. ECS ו-Fargate

| מושג | מה זה |
|---|---|
| **Cluster** | גבול לוגי. ב-Fargate הוא כמעט ריק, אין בו שרתים |
| **Task definition** | ה"חוזה": איזה image, כמה CPU וזיכרון, משתני סביבה, תפקיד IAM, לוגים |
| **Task** | הרצה אחת של ה-task definition. רצה עד שהתהליך מסתיים |
| **Service** | "תשמור לי N tasks חיים תמיד". בשביל שרתי web ו-workers |
| **Launch type** | **Fargate**: AWS מנהלת את השרתים. **EC2**: אתם מנהלים, ומשלמים פחות בעומס קבוע |

**ב-Fargate אין מגבלת זמן ריצה**, יש עד 16 vCPU ו-120GB זיכרון, ומשלמים לפי שנייה על CPU וזיכרון שהקצאתם.
אין שכבה חינמית.

---

## 7. ארבע השאלות שנשאל לאורך כל הוורקשופ

1. **מה מפעיל את הקוד?** משתמש, שעון, או אירוע?
2. **כמה זמן הוא רץ?** מילישניות, דקות, או לנצח?
3. **איך נראית התעבורה?** קפיצות, דלילה, או קבועה וגבוהה?
4. **מי משלם על הזמן הריק?** אתם, או AWS?

➡️ [לשלב 1](stages/1-api.md)
