/** Trains only on cases a person has confirmed, so the model never learns from its own guesses. */
public without sharing class TriageModelTrainer implements Schedulable {
    private static final Integer MAX_CASES = 1000;
    private static final Integer FIELD_LIMIT = 131072;

    public void execute(SchedulableContext context) {
        train();
    }

    /** Called every night by a scheduled flow. Skips the run when nobody has confirmed a case since the last model. */
    @InvocableMethod(label='Retrain Repair Classifier' category='RepairDesk')
    public static void retrain() {
        List<Triage_Model__c> latest = [SELECT CreatedDate FROM Triage_Model__c ORDER BY CreatedDate DESC LIMIT 1];
        if (!latest.isEmpty() && [
            SELECT COUNT() FROM Case
            WHERE Triage_Status__c IN ('Accepted', 'Corrected') AND LastModifiedDate >= :latest[0].CreatedDate
        ] == 0) {
            return;
        }
        train();
    }

    public static Triage_Model__c train() {
        TriageModel typeModel = new TriageModel();
        TriageModel urgencyModel = new TriageModel();
        for (Case c : [
            SELECT Description, Repair_Type__c, Repair_Urgency__c
            FROM Case
            WHERE Triage_Status__c IN ('Training', 'Accepted', 'Corrected')
            AND Repair_Type__c != NULL AND Repair_Urgency__c != NULL
            ORDER BY LastModifiedDate DESC
            LIMIT :MAX_CASES
        ]) {
            if (String.isNotBlank(c.Description)) {
                typeModel.learn(c.Repair_Type__c, c.Description);
                urgencyModel.learn(c.Repair_Urgency__c, c.Description);
            }
        }
        if (typeModel.docs == 0) {
            return null;
        }
        Triage_Model__c row = new Triage_Model__c(
            Type_Model__c = serialize(typeModel),
            Urgency_Model__c = serialize(urgencyModel),
            Training_Cases__c = typeModel.docs
        );
        insert row;
        return row;
    }

    private static String serialize(TriageModel model) {
        String body = JSON.serialize(model);
        if (body.length() > FIELD_LIMIT) {
            model.prune();
            body = JSON.serialize(model);
        }
        return body;
    }
}
