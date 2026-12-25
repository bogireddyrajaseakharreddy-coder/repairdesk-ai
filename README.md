# RepairDesk AI: case classifier for housing repairs

Reads a tenant's repair message in Salesforce, suggests the repair type and urgency, and sends the case to the right team. Inspired by the idea of Einstein Case Classification, but built from scratch in Apex so it runs without an AI licence. All data is made up.

## How it works

1. A new case starts a record-triggered Flow.
2. A Naive Bayes model written in Apex suggests a type and urgency, with a confidence score.
3. Fixed safety rules (Custom Metadata, editable by an admin) check for gas, carbon monoxide, electrical danger, flooding, break-ins and no heating with a vulnerable person. Rules can raise urgency, never lower it.
4. At 80% confidence or more the type is filled in and the case goes to that team. Below that, a person reviews it. Emergencies always go to the emergency queue.
5. The officer confirms or corrects the suggestion on the case page. Only confirmed cases train the next model.

## Results

Measured with `eval/triage.js`, a JavaScript copy of the same algorithm. Training: 72 messages.

| Test set | Type correct | Urgency correct | Emergencies found |
|---|---|---|---|
| Standard (50) | 45/50 | 41/50 | 12/12 |
| Hard wording (15) | 14/15 | 15/15 | 12/12 |
| Fresh check (20) | 19/20 | 19/20 | 11/11 |

**Read these with care.** The first version of the rules found only 3 of 12 emergencies in the hard set and 5 of 11 in the fresh set. The rules were then improved with those messages in view, so the scores above are not independent. The next step is a test set written by someone else. This is a portfolio prototype, not a safety system.

## Salesforce tests

9 of 9 Apex tests pass in a Developer Edition org, including a 200-case bulk test. Running in a real org also found problems the offline test could not: cases were not reaching their team queue, the retraining class would not run, cases were missed when the description was added after saving, and unknown words still got a guess. All are fixed.

## Set up

    sf project deploy start --source-dir force-app --test-level RunSpecifiedTests --tests CaseTriageTest --tests RepairSampleDataTest
    sf org assign permset --name Repair_Triage_Admin
    sf apex run --file scripts/load.apex

Use a personal Developer or scratch org: the Flow runs on every new case, and the package makes **Repair Case Page** the default case page.

A scheduled flow retrains the model each night, only if an officer confirmed or corrected a case. Set its start date to a future date before deploying.

Run the accuracy test: `node eval/triage.js test.txt hard.txt fresh.txt`
