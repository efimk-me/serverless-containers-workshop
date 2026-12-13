# שלב 3: קונטיינרים ו-Fargate <span class="time-badge">23 דק׳</span>

**הסיפור:** המנהלת רוצה דו"ח זמינות חודשי. בפרודקשן הוא סורק חודשים של היסטוריה ורץ **כ־40 דקות**.
Lambda נעצרת אחרי 15. צריך compute אחר.

```mermaid
flowchart LR
    subgraph build ["build once (Codespace)"]
        DF[Dockerfile] --> IMG[image<br/>uptime-report:v1]
    end
    IMG -->|docker push| ECR[(ECR)]
    subgraph run ["run anywhere"]
        L["docker run<br/>(your Codespace)"]
        F["ECS Fargate task<br/>(AWS)"]
    end
    IMG --> L
    ECR -->|pull| F
    F --> D[(DynamoDB)]
    F --> S3[(S3 report.html)]
    F --> CW[CloudWatch Logs]
```

## ההחלטות בשלב הזה

!!! adr "החלטה 3.1: Fargate לעבודת הדו״ח"

    | | |
    |---|---|
    | **בחרנו** | קונטיינר שרץ כ-ECS task על Fargate |
    | **חלופות** | Lambda (לפרק לחתיכות של פחות מ־15 דק׳) · EC2 · AWS Batch · Step Functions + Lambda |
    | **למה** | אין מגבלת זמן. אין שרת לנהל. משלמים רק על הדקות שהעבודה רצה |
    | **המחיר** | זמן עלייה של 30 עד 60 שניות (pull + start), לעומת מילישניות ב-Lambda. אין שכבה חינמית. צריך לנהל image, רשת ו-IAM roles |
    | **מתי נבחר אחרת** | אפשר לפרק לצעדים קטנים → Step Functions + Lambda. רץ 24/7 בעומס קבוע → EC2 (או ECS על EC2) זול יותר. אלפי jobs בתור → AWS Batch |

!!! adr "החלטה 3.2: `run-task` ולא ECS Service"

    | | |
    |---|---|
    | **בחרנו** | הרצה חד-פעמית שמסתיימת כשהתהליך מסתיים |
    | **חלופות** | ECS Service שמחזיק N tasks חיים תמיד |
    | **למה** | דו"ח הוא **batch job**: יש לו התחלה וסוף |
    | **מתי נבחר אחרת** | שרת web, API שמחזיק חיבורים פתוחים, worker שמושך מתור → Service (בדרך כלל מאחורי ALB) |

!!! adr "החלטה 3.3: Subnet ציבורי עם public IP"

    | | |
    |---|---|
    | **בחרנו** | ה-task רץ ב-default VPC עם `assignPublicIp=ENABLED` |
    | **חלופות** | subnet פרטי + NAT Gateway · subnet פרטי + VPC endpoints ל-ECR, S3, DynamoDB, Logs |
    | **למה** | ה-task צריך להגיע ל-ECR כדי למשוך את ה-image. זו הדרך היחידה שלא עולה כסף קבוע |
    | **המחיר** | ל-task יש IP ציבורי. ה-security group (בלי inbound) הוא ההגנה היחידה |
    | **מתי נבחר אחרת** | כמעט תמיד בפרודקשן. NAT Gateway עולה כ־35$ בחודש **רק כי הוא קיים**, וזו אחת ההפתעות הנפוצות בחשבונית |

!!! adr "החלטה 3.4: שני IAM roles"

    | | |
    |---|---|
    | **Execution role** | משמש את **ECS** כדי להפעיל את ה-task: למשוך image מ-ECR ולכתוב לוגים |
    | **Task role** | משמש את **הקוד שלכם** בתוך הקונטיינר: `dynamodb:Scan` על טבלה אחת, `s3:PutObject` על באקט אחד |
    | **למה להפריד** | הקוד לא צריך הרשאה למשוך images, ו-ECS לא צריך גישה לנתונים. Least privilege בכל שכבה |

!!! adr "החלטה 3.5: חלק ב-SAM, חלק ב-CLI"

    | | |
    |---|---|
    | **בחרנו** | bucket, roles ו-log group ב-SAM. ECR, cluster, task definition ו-run-task ידנית ב-CLI |
    | **למה** | כדי **לראות** כל חלק נע. זו החלטה פדגוגית, לא תעשייתית |
    | **בתעשייה** | הכל ב-IaC. ה-CI בונה image, דוחף ל-ECR עם tag של ה-commit, ומעדכן את ה-task definition. אף אחד לא מריץ `docker push` מהלפטופ |

## 1. Deploy של התשתית התומכת

```bash
sam build -t templates/03-container-infra.yaml
sam deploy
source scripts/env.sh
```

## 2. ה-image

פתחו את [`report/Dockerfile`](https://github.com/having-fun-serverless/serverless-containers-workshop/blob/main/report/Dockerfile).
כל שורה היא שכבה. למה `requirements.txt` מועתק **לפני** הקוד?

```bash
docker build -t uptime-report:local report/
docker history uptime-report:local
docker images uptime-report
```

!!! question "שנו שורה ב-`report.py` ובנו שוב"
    אילו שכבות נבנו מחדש, ואילו הגיעו מה-cache? מה היה קורה אם `COPY report.py` היה לפני `pip install`?

## 3. Build once, run anywhere: קודם אצלכם

```bash
docker run --rm \
  --env-file <(aws configure export-credentials --format env-no-export) \
  -e AWS_REGION -e TABLE_NAME -e REPORTS_BUCKET \
  uptime-report:local
```

הקונטיינר רץ ב-Codespace, קרא מ-DynamoDB וכתב ל-S3. שימו לב ל-`host=` בפלט.
**כל הקונפיגורציה הגיעה ממשתני סביבה.** אותו image ירוץ עוד רגע ב-AWS בלי שום שינוי.

## 4. Registry: ECR

```bash
aws ecr create-repository --repository-name $ECR_REPO \
  --image-scanning-configuration scanOnPush=true
```

```bash
aws ecr get-login-password | docker login --username AWS --password-stdin ${ECR_URI%%/*}
docker tag uptime-report:local $ECR_URI:v1
docker push $ECR_URI:v1
```

בקונסול: **ECR → uptime-report**. מצאו את ה-digest (`sha256:...`) ואת תוצאות סריקת האבטחה.

!!! tip "Tag או digest?"
    `v1` הוא שם שאפשר להזיז לתוכן אחר עם push נוסף. `sha256:...` הוא התוכן עצמו.
    בפרודקשן מגדירים ב-ECR **immutable tags**, או מריצים לפי digest.

## 5. ECS: cluster, task definition, task

```bash
aws ecs create-cluster --cluster-name uptime
```

ה-task definition הוא החוזה: image, CPU, זיכרון, roles, משתני סביבה ולוגים.
פתחו את [`report/taskdef.template.json`](https://github.com/having-fun-serverless/serverless-containers-workshop/blob/main/report/taskdef.template.json) ותזהו כל אחד מהם.

```bash
scripts/fargate/render-taskdef.sh > /tmp/taskdef.json
aws ecs register-task-definition --cli-input-json file:///tmp/taskdef.json \
  --query 'taskDefinition.taskDefinitionArn'
```

מריצים על Fargate:

```bash
SUBNET=$(aws ec2 describe-subnets --filters Name=default-for-az,Values=true \
  --query 'Subnets[0].SubnetId' --output text)

TASK_ARN=$(aws ecs run-task --cluster uptime --launch-type FARGATE \
  --task-definition uptime-report \
  --network-configuration "awsvpcConfiguration={subnets=[$SUBNET],assignPublicIp=ENABLED}" \
  --query 'tasks[0].taskArn' --output text)
echo $TASK_ARN
```

צפו במחזור החיים. הריצו כמה פעמים:

```bash
aws ecs describe-tasks --cluster uptime --tasks $TASK_ARN --query 'tasks[0].lastStatus'
```

`PROVISIONING` → `PENDING` → `RUNNING` → `STOPPED`. **זה זמן העלייה שאין ב-Lambda.**

```bash
aws logs tail $REPORT_LOG_GROUP --follow
```

(ה-task "עובד קשה" 30 שניות, דרך `SIMULATED_WORK_SECONDS`.)

## 6. הדו״ח

```bash
KEY=$(aws s3 ls s3://$REPORTS_BUCKET/reports/ | sort | tail -1 | awk '{print $4}')
aws s3 presign s3://$REPORTS_BUCKET/reports/$KEY --expires-in 600
```

פתחו את הקישור בדפדפן. שימו לב ל-`Generated on`: ה-hostname שונה מזה של ההרצה המקומית.

!!! note "נתקעתם?"
    `scripts/fargate/run-all.sh` מריץ את סעיפים 4 עד 5 ברצף.

## בדקו את עצמכם

1. ה-task נכשל עם `CannotPullContainerError`. אילו שלושה דברים הייתם בודקים? (רמז: רשת, role, tag)
2. הקוד קיבל `AccessDenied` על S3. איזה מבין שני ה-roles חסר הרשאה?
3. הדו״ח צריך לרוץ כל יום ב־06:00. מה מוסיפים? (רמז: אותו Scheduler משלב 2 יודע להפעיל ECS RunTask)
4. האם אפשר להריץ את אותו image ב-Lambda? מה היה צריך לשנות, ומה עדיין היה מגביל?

➡️ [לשלב 4: מתי מה?](../decisions.md)
