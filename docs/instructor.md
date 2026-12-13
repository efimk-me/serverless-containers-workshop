# הערות למרצה

## לפני המפגש

- [ ] לשלוח לסטודנטים את [לפני המפגש](prework.md) **לפחות יומיים מראש**. רוב התקלות קורות בפתיחת חשבון.
- [ ] להריץ את כל הוורקשופ מקצה לקצה בחשבון נקי, יום לפני. זמן deploy משתנה.
- [ ] לפתוח Codespace משלך ולהשאיר אותו דלוק.
- [ ] **גיבוי:** stack מלא של שלב 3 שכבר רץ בחשבון שלך, למקרה שה-deploy החי נתקע.
- [ ] להגדיל פונט בטרמינל ולהחשיך את ה-theme.

## לוח זמנים מפורט

| זמן | מה | טיפ |
|---|---|---|
| 0:00 | פתיחה: "היום לא כותבים קוד" | להציג את דיאגרמת המערכת בעמוד הראשי |
| 0:03 | תיאוריה 1–2: ספקטרום ו-Lambda | לעצור על **נוסחת ה-concurrency**. זה מה שיזכרו |
| 0:10 | תיאוריה 3–4: API GW ו-EventBridge | "API key זה לא אימות" |
| 0:15 | תיאוריה 5–7: קונטיינרים ו-ECS | קצר. רוב ההבנה תגיע בשלב 3 |
| 0:20 | `scripts/check-env.sh` לכולם | מי שנכשל: זוג עם שכן |
| 0:22 | **שלב 1**: לקרוא ADRs 1.1–1.2 בקול, ואז deploy | בזמן ה-deploy לעבור על 1.3–1.4 |
| 0:32 | curl, 403, הוספת אתרים | לשאול "מי החזיר את ה-403?" |
| 0:38 | cold start | |
| 0:44 | concurrency | **השיא של שלב 1.** לתת להם לראות את ה-throttle |
| 0:50 | ☕ הפסקה | לפני ההפסקה: מי שסיים מריץ את ה-deploy של שלב 2 |
| 1:05 | **שלב 2**: ADRs 2.1–2.2, deploy | |
| 1:12 | invoke ידני, לוגים של notifier | |
| 1:18 | תרגיל ה-Jira בזוגות | שאלה 3 (idempotency) היא החשובה |
| 1:25 | **שלב 3**: "הדו״ח לוקח 40 דקות", ADR 3.1 | הרגע ש-Lambda "נשברת" |
| 1:28 | deploy + docker build + run מקומי | |
| 1:35 | ECR push, run-task | בזמן PROVISIONING לדבר על ADR 3.3 (NAT) |
| 1:45 | הדו״ח בדפדפן | |
| 1:48 | **שלב 4**: הטבלה + 2–3 תרחישים מהתרגיל | |
| 1:56 | ניקוי ביחד | לא לדלג. להריץ על המסך |

## אם מאחרים

| איחור | מה מקצרים |
|---|---|
| 5 דק׳ | שלב 1: לדלג על `sam logs` של cold start |
| 10 דק׳ | שלב 2: תרגיל ה-Jira הופך לשאלה לכל הכיתה |
| 15 דק׳ | שלב 3: המרצה מריץ `scripts/fargate/run-all.sh` על המסך. הסטודנטים עושים רק build ו-run מקומי |
| 20 דק׳+ | שלב 4 עובר לשיעורי בית, הניקוי נשאר |

## תקלות נפוצות

| תקלה | פתרון |
|---|---|
| `aws login` לא קיים | גרסת CLI ישנה. `pip install -U awscli` או החלופה עם secrets |
| `sam build` נכשל על גרסת Python | Rebuild ל-Codespace. ה-image מגיע עם 3.12 |
| `Unable to locate credentials` ב-`docker run` | פג תוקף ה-session. `aws login --remote` שוב |
| ה-task נתקע ב-`PENDING` ונופל עם `CannotPullContainerError` | אין public IP, או tag שגוי (`v1`), או חשבון בלי default VPC |
| `Value of property ... must be of type String` | לא הריצו `source scripts/env.sh` אחרי ה-deploy |
| `ResourceInUseException` ב-cleanup | task עדיין רץ. לחכות דקה ולהריץ שוב |
| אין throttling בשלב 1 | החשבון מוגבל ל־1000. לעבור ללשונית ה-reserved concurrency |

## נקודות לדיון אם נשאר זמן

- **Lambda כ-monolith:** איפה עובר הגבול בין "פונקציה אחת עם router" לבין "קונטיינר עם Flask"?
- **Vendor lock-in:** מה מהמערכת עובר ל-GCP בקלות, ומה לא? (רמז: ה-image עובר, ה-Event Bus לא)
- **Observability:** איך עוקבים אחרי בקשה אחת שעוברת API → Lambda → Bus → Lambda? (X-Ray, correlation IDs)
