<div align="center">

# 🏠 RepairDesk AI

### Reads a tenant's repair message, works out what is wrong and how urgent it is, and sends it to the right team

![Salesforce](https://img.shields.io/badge/Salesforce-00A1E0?style=for-the-badge&logo=salesforce&logoColor=white)
![Apex](https://img.shields.io/badge/Apex-1B96FF?style=for-the-badge)
![Flow](https://img.shields.io/badge/Flow-7F56D9?style=for-the-badge)
![LWC](https://img.shields.io/badge/Lightning_Web_Components-F59E0B?style=for-the-badge)
![Tests](https://img.shields.io/badge/Apex_tests-9_of_9_pass-16A34A?style=for-the-badge)

</div>

A housing team gets messages like *"Tap is dripping and I can smell gas"*. Someone has to read each one, and the gas leak must not wait behind the dripping tap. RepairDesk AI does the first sort inside Salesforce, and a person stays in charge.

It is inspired by the idea of Einstein Case Classification, but the classifier is written from scratch in Apex, so it runs in a free Developer org with no AI licence. All data is made up.

## 🔄 How it works

```mermaid
flowchart TD
    A["📩 Tenant reports a repair"] --> B["⚡ Flow starts when the case<br/>has a description"]
    B --> C["🧠 AI model in Apex suggests<br/>type, urgency and confidence"]
    C --> D["🛡️ Safety rules check for gas, CO, electrics,<br/>flooding, break-ins and no heating"]
    D --> E{"🚨 Emergency?"}
    E -- Yes --> F["🔴 Emergency queue"]
    E -- No --> G{"🎯 At least 80%<br/>confident?"}
    G -- Yes --> H["🟢 Right repair team"]
    G -- No --> I["🟡 Review queue"]
    F --> J["👷 Officer confirms or corrects"]
    H --> J
    I --> J
    J --> K["🌙 Model retrains at night<br/>on confirmed cases"]
    K -. learns .-> C

    classDef start fill:#0EA5E9,stroke:#0369A1,color:#fff
    classDef ai fill:#7C3AED,stroke:#5B21B6,color:#fff
    classDef ask fill:#1E293B,stroke:#0F172A,color:#fff
    classDef red fill:#DC2626,stroke:#991B1B,color:#fff
    classDef green fill:#15803D,stroke:#14532D,color:#fff
    classDef amber fill:#FACC15,stroke:#A16207,color:#1F2937
    classDef person fill:#0F766E,stroke:#134E4A,color:#fff
    class A,B start
    class C,K ai
    class D amber
    class E,G ask
    class F red
    class H green
    class I amber
    class J person
```

**Why rules as well as AI?** A model can be wrong. The safety rules can raise urgency but never lower it, and an admin can edit them in Custom Metadata without code.

## 👀 Examples

| Tenant writes | Type | Urgency | Goes to |
|---|---|---|---|
| Tap is dripping and I can smell gas | Gas Safety | 🔴 Emergency | Repairs Emergency |
| Boiler died this morning, no hot water | Heating and Hot Water | 🟠 Urgent | Repairs Heating |
| Bathroom tap keeps dripping | Plumbing and Leaks | 🟢 Routine | Repairs Plumbing |
| Zebra xylophone | Not recognised | 🟠 Urgent | Repairs Review |

The first three are cases from the org. The last one is checked by an Apex test.

## 🧩 What is inside

| Part | What it does |
|---|---|
| `TriageModel` | Naive Bayes text classifier in Apex |
| `CaseTriageService` | Combines the model and the rules, then routes the case |
| `TriageModelTrainer` | Retrains only on cases a person confirmed |
| `Triage_New_Repair_Case` | Record-triggered Flow |
| `Triage_Safety_Rule__mdt` | 7 safety rules an admin can edit |
| `caseTriage` | Lightning Web Component on the case page |
| Queues and permission sets | 8 team queues, 2 permission sets |

## 📊 Accuracy

Trained on 72 messages. Measured with `eval/triage.js`, a JavaScript copy of the same algorithm.

| Test set | Type correct | Urgency correct | Emergencies found |
|---|---|---|---|
| Standard (50) | 45 | 41 | 12 of 12 |
| Hard wording (15) | 14 | 15 | 12 of 12 |
| Fresh check (20) | 19 | 19 | 11 of 11 |

> [!IMPORTANT]
> The first version found only **3 of 12** emergencies in the hard set and **5 of 11** in the fresh set. I improved the rules with those messages in view, so the scores above are not independent. The next step is a test set written by other people. This is a portfolio prototype, not a safety system.

## 🐞 What testing in a real org taught me

| Problem found | Fix |
|---|---|
| Cases did not reach their team queue | Corrected the queue lookup |
| The retraining class would not run | Removed an unsupported mix of job types and scheduled it with a Flow |
| A description added after saving was missed | The Flow now runs on create and update |
| Unknown words still got a guess | It now suggests nothing and asks a person |

## 🚀 Set up

Use a personal Developer or scratch org. The Flow runs on every open case with a description, and **Repair Case Page** becomes the default case page.

First set the start date in `Retrain_Repair_Classifier.flow-meta.xml` to a future date, then run:

```bash
sf project deploy start --source-dir force-app --test-level RunSpecifiedTests --tests CaseTriageTest --tests RepairSampleDataTest
sf org assign permset --name Repair_Triage_Admin
sf apex run --file scripts/load.apex
```

Run the accuracy test:

```bash
node eval/triage.js test.txt hard.txt fresh.txt
```

---

<div align="center">

Built by **Bogireddy Rajaseakhar Reddy**, Salesforce Developer and Administrator

[GitHub](https://github.com/bogireddyrajaseakharreddy-coder) · [LinkedIn](https://www.linkedin.com/in/raja-seakhar-reddy-bogireddy-60a17b397)

</div>
