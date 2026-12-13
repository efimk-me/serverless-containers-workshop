# מפגש 7: Serverless וקונטיינרים

היום לא כותבים קוד. הקוד כבר כתוב ומחכה בריפו.
היום מחליטים **איפה הקוד ירוץ, מה יפעיל אותו, ומה המחיר של כל החלטה**.

נבנה יחד מערכת אחת, **Uptime Monitor**, שבודקת אם אתרים חיים.
כל שירות שנלמד נכנס אליה כי היה צריך אותו, לא כי הוא ברשימה.

## מה נבנה

```mermaid
flowchart LR
    U([User / curl]) -->|HTTPS + API key| APIGW[API Gateway]
    APIGW --> L1[λ api]
    L1 --> DDB[(DynamoDB<br/>sites)]

    SCH[EventBridge<br/>Scheduler<br/>every 5 min] --> L2[λ checker]
    L2 -->|HTTP probe| WEB((the internet))
    L2 --> DDB
    L2 -->|SiteDown event| BUS{{EventBridge<br/>default bus}}
    BUS -->|rule| L3[λ notifier]

    ECR[(ECR<br/>image registry)] -.image.-> F[ECS Fargate task<br/>report job]
    F --> DDB
    F --> S3[(S3<br/>reports)]

    classDef s1 fill:#ede7f6,stroke:#7e57c2
    classDef s2 fill:#fff8e1,stroke:#ffb300
    classDef s3 fill:#e0f2f1,stroke:#00897b
    class APIGW,L1,DDB s1
    class SCH,L2,BUS,L3 s2
    class ECR,F,S3 s3
```

| שלב | מה מוסיפים | השאלה הארכיטקטונית |
|---|---|---|
| **1** :purple_circle: | API Gateway, Lambda, DynamoDB | איך חושפים פונקציה לעולם, ומי מורשה לקרוא לה? מה קורה כשמגיעים 50 בבת אחת? |
| **2** :yellow_circle: | EventBridge Scheduler, Event Bus | מה מפעיל קוד כשאף משתמש לא לוחץ? איך רכיב אחד מדבר עם אחר בלי להכיר אותו? |
| **3** :green_circle: | Docker, ECR, ECS Fargate | מה עושים כשהעבודה ארוכה מ־15 דקות? |
| **4** | דיון | מתי Lambda, מתי קונטיינר, מתי EC2? |

## לוח זמנים (שעתיים)

| זמן | מה |
|---|---|
| 0:00 – 0:20 | [חלק א׳: תיאוריה](theory.md). מפת השירותים והשאלות הנכונות |
| 0:20 – 0:50 | [שלב 1: API + Lambda](stages/1-api.md) |
| 0:50 – 1:05 | ☕ הפסקה |
| 1:05 – 1:25 | [שלב 2: אירועים ותזמון](stages/2-events.md) |
| 1:25 – 1:48 | [שלב 3: קונטיינרים ו-Fargate](stages/3-containers.md) |
| 1:48 – 2:00 | [שלב 4: מתי מה?](decisions.md) + [ניקוי](cleanup.md) |

## איך עובדים

- **עוקבים או רצים קדימה.** כל שלב עומד בפני עצמו. אפשר לעשות יחד עם המרצה או לבד בקצב שלכם.
- **נתקעתם?** כל שלב מתחיל מתבנית מלאה (`templates/0X-*.yaml`). אפשר תמיד לקפוץ ישר לשלב הבא.
- **הקופסאות הסגולות** :material-file-document-outline: הן העיקר. כל אחת היא החלטה ארכיטקטונית: מה בחרנו, מה החלופות, מה המחיר ומתי היינו בוחרים אחרת.

!!! warning "עלות"
    הכל בשכבה החינמית, חוץ מכמה דקות של Fargate (פחות מסנט).
    חשוב לסיים ב[ניקוי](cleanup.md).
