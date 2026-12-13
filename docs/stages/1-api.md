# שלב 1: API + Lambda <span class="time-badge">30 דק׳</span>

**השאלה:** איך חושפים לוגיקה לעולם, מי מורשה לקרוא לה, ומה קורה כשמגיעים הרבה בבת אחת?

```mermaid
flowchart LR
    U([curl]) -->|"/health, /slow (public)"| APIGW[API Gateway<br/>REST API]
    U -->|"/sites + x-api-key"| APIGW
    APIGW --> L[λ api<br/>one function, 4 routes]
    L --> D[(DynamoDB<br/>sites)]
```

## ההחלטות בשלב הזה

!!! adr "החלטה 1.1: REST API עם API key"

    | | |
    |---|---|
    | **בחרנו** | API Gateway מסוג REST, עם API key ו-usage plan |
    | **חלופות** | HTTP API עם JWT (Cognito) · Lambda Function URL |
    | **למה** | API key + usage plan זה הכי פשוט להדגים "מי קורא לי וכמה". אין צורך במערכת משתמשים |
    | **המחיר** | REST יקר פי 3.5 מ-HTTP API. **API key הוא לא אימות**: הוא מזהה לקוח לצורך מכסות. מפתח שדלף שווה לסיסמה שדלפה, בלי תאריך תפוגה |
    | **מתי נבחר אחרת** | יש משתמשי קצה → HTTP API + JWT. שירות פנימי בין מערכות AWS → IAM auth. endpoint אחד פשוט ל-webhook → Function URL |

!!! adr "החלטה 1.2: פונקציה אחת לכל ה-routes"

    | | |
    |---|---|
    | **בחרנו** | Lambda אחת (`api`) שמנתבת בעצמה בין 4 routes |
    | **חלופות** | פונקציה נפרדת לכל route |
    | **למה** | פחות cold starts (סביבה חמה משרתת את כל ה-routes), פחות משאבים לנהל, deploy אחד |
    | **המחיר** | הרשאות משותפות: גם `/health` מקבל הרשאת כתיבה לטבלה. כל ה-routes חולקים זיכרון, timeout ו-concurrency. route אחד איטי יכול לחנוק את כולם |
    | **מתי נבחר אחרת** | routes עם דרישות שונות מאוד (אחד צריך 3GB ו-60 שניות), צוותים שונים, או דרישות אבטחה מחמירות |

!!! adr "החלטה 1.3: DynamoDB"

    | | |
    |---|---|
    | **בחרנו** | DynamoDB עם provisioned capacity קטן (2/2) |
    | **חלופות** | RDS (Postgres) · DynamoDB on-demand |
    | **למה** | אין חיבורים לנהל (Lambda + RDS = בעיית connection pool), מתרחב עם Lambda, 25 יחידות חינם לתמיד |
    | **המחיר** | אין JOIN ואין שאילתות גמישות. צריך לתכנן את ה-access patterns מראש. `scan` שאנחנו עושים לא יחזיק מיליון אתרים |
    | **מתי נבחר אחרת** | נתונים רלציוניים ודוחות אד-הוק → RDS / Aurora. תעבורה לא צפויה → on-demand |

!!! adr "החלטה 1.4: arm64 ו-256MB"

    | | |
    |---|---|
    | **בחרנו** | Graviton (arm64), 256MB |
    | **למה** | arm64 זול בכ־20% לכל GB-second. ב-Lambda זיכרון קונה גם CPU, אז 256MB מקצר init לעומת 128MB |
    | **המחיר** | תלויות עם קוד native צריכות build ל-arm64 |

## 1. קראו את התבנית (2 דק׳)

פתחו את [`templates/01-api.yaml`](https://github.com/having-fun-serverless/serverless-containers-workshop/blob/main/templates/01-api.yaml).
אל תקראו את הקוד של הפונקציה. קראו את **החיבורים**: מי מפעיל את מי, ומה כל אחד רשאי לעשות.

- איפה מוגדר שהמפתח נדרש? איפה מוגדר שהוא **לא** נדרש?
- למה יש `DynamoDBCrudPolicy` על טבלה אחת ולא הרשאה לכל DynamoDB?

## 2. Deploy

```bash
sam build -t templates/01-api.yaml
sam deploy
```

כש-SAM מציג את ה-**changeset**, עצרו ותספרו.

!!! question "כמה משאבים כתבנו, וכמה נוצרים?"
    כתבנו 3 משאבים. ב-changeset יש יותר מ־15.
    SAM יצר בשבילנו roles, permissions, stage, deployment, usage plan ו-API key.
    זו העוצמה של IaC ברמת הפשטה גבוהה, וגם הסכנה שלה: **מה שלא רואים, קשה לדבג**.

אשרו עם `y`. בזמן שזה רץ (כ־2 דקות), פתחו בקונסול את **CloudFormation → Stacks → uptime-monitor → Events**.

## 3. נסו את ה-API

```bash
source scripts/env.sh
```

```bash
curl -s $API_URL/health
```

```bash
# בלי מפתח
curl -s $API_URL/sites
```

!!! question "מה קיבלתם, ומי החזיר את זה?"
    `403 Forbidden`. ה-Lambda **לא רצה בכלל**. API Gateway דחה את הבקשה לפני שהגיעה לקוד, ולכן גם לא שילמנו על Lambda.

```bash
# עם מפתח: מוסיפים אתר חי ואתר מת
curl -s -X POST $API_URL/sites -H "x-api-key: $API_KEY" -d '{"url": "https://www.google.com"}'
curl -s -X POST $API_URL/sites -H "x-api-key: $API_KEY" -d '{"url": "https://this-site-does-not-exist.invalid"}'
curl -s $API_URL/sites -H "x-api-key: $API_KEY"
```

## 4. Cold start בעיניים

```bash
scripts/cold-start.sh
```

הסתכלו על `instance_age_seconds` ו-`invocations_on_this_instance`, ועל הזמן של הקריאה הראשונה מול האחרות.

עכשיו נכריח סביבות חדשות. שינוי קונפיגורציה זורק את כל הסביבות החמות:

```bash
aws lambda update-function-configuration --function-name $API_FN --memory-size 512 > /dev/null
aws lambda wait function-updated --function-name $API_FN
scripts/cold-start.sh
```

ועכשיו מה Lambda עצמה מדווחת:

```bash
sam logs --stack-name uptime-monitor -n ApiFunction --start-time '5min ago' | grep "Init Duration"
```

!!! warning "שימו לב: יצרנו drift"
    שינינו זיכרון ידנית. התבנית עדיין אומרת 256.
    ב-deploy הבא SAM יחזיר את זה ל-256. **התבנית היא מקור האמת**, לא הקונסול ולא ה-CLI.

## 5. Concurrency ו-throttling

זוכרים את המספר מ-`check-env.sh`?

```bash
aws lambda get-account-settings --query AccountLimit
```

`/slow` ישן 2 שניות. לפי הנוסחה מהתיאוריה, כל קריאה תופסת סביבה שלמה ל־2 שניות.

```bash
python scripts/load.py 5
python scripts/load.py 50
```

=== "החשבון שלי מוגבל ל־10"

    עם 50 קריאות במקביל תראו קודים שאינם 200. אלה בקשות שנזרקו כי עברתם את התקרה של **כל החשבון**.
    בפרודקשן, אותה תקרה משותפת לכל הפונקציות. פונקציה אחת עמוסה יכולה להפיל את כל השאר.

=== "החשבון שלי מוגבל ל־1000"

    הכל יעבור. נדמה חשבון קטן עם **reserved concurrency** על הפונקציה:

    ```bash
    aws lambda put-function-concurrency --function-name $API_FN --reserved-concurrent-executions 3
    python scripts/load.py 20
    aws lambda delete-function-concurrency --function-name $API_FN
    ```

    reserved concurrency הוא גם **הגנה** (מבטיח לפונקציה קיבולת) וגם **בלם** (לא נותן לה לחנוק את השאר, או את ה-DB שמאחוריה).

בקונסול: **Lambda → api function → Monitor → Concurrent executions / Throttles**.

## בדקו את עצמכם

1. הלקוח מקבל `403`. האם שילמתם על Lambda? למה?
2. `/slow` עובר ל־10 שניות, עם 20 בקשות לשנייה. כמה concurrency צריך?
3. המפתח דלף ל-GitHub. מה הנזק? מה הייתם משנים בארכיטקטורה כדי שזה יכאב פחות?
4. למה ה-API Gateway לא מחכה יותר מ־29 שניות כברירת מחדל, ומה זה אומר על סוג העבודה שמתאים ל-API סינכרוני?

➡️ [לשלב 2](2-events.md)
