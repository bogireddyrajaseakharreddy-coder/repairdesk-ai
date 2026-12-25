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

<p align="center">
  <img src="assets/flow-chart.svg" width="720" alt="Flow chart. A tenant sends a repair message. A Flow starts. The AI model suggests type and urgency, then safety rules check it. Emergencies go to the emergency queue, cases the AI is at least 80% sure of go to the right repair team, and the rest go to a review queue. An officer confirms or corrects, and the AI learns at night from checked cases.">
</p>

### Step by step

1. **Tenant sends a repair message.** It arrives in Salesforce as a case.
2. **Flow starts by itself.** It runs when an open case has a description, even if the description is added later.
3. **AI model suggests.** It compares the words with past repair messages, then suggests a type and an urgency with a confidence score.
4. **Safety rules check.** They look for danger, such as a gas smell, sparks, flooding, or no heating with a baby or older person at home.
5. **The case is sent to a queue.**
   - 🔴 **Emergency:** straight to the emergency queue, even when the AI is not sure of the type.
   - 🟢 **80% sure or more:** straight to the right repair team.
   - 🟡 **Not sure:** to the review queue, where a person chooses.
6. **Officer confirms or corrects.** They use a panel on the case page, so a person always has the final say.
7. **AI learns at night.** It retrains only on cases a person has checked, so it never learns from its own guesses.

**Example:** *"Tap is dripping and I can smell gas"* sounds like a plumbing job. The gas rule sees "smell gas", changes the type to Gas Safety, raises the urgency to Emergency and sends it to the emergency queue.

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
