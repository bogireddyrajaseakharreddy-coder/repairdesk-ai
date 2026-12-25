/** Loads the made-up training cases once and trains the first model. Safe to run again. */
public without sharing class RepairSampleData {
    @InvocableMethod(label='Load Repair Sample Data' category='RepairDesk')
    public static void load() {
        if ([SELECT COUNT() FROM Case WHERE Triage_Status__c = 'Training'] > 0) {
            return;
        }
        Id reviewQueue = [SELECT Id FROM Group WHERE Type = 'Queue' AND DeveloperName = 'Repairs_Review'].Id;
        String body = [SELECT Body FROM StaticResource WHERE Name = 'RepairTrainingCases'].Body.toString();
        Map<String, Object> file = (Map<String, Object>) JSON.deserializeUntyped(body);
        List<Case> cases = new List<Case>();
        for (Object item : (List<Object>) file.get('records')) {
            Map<String, Object> row = (Map<String, Object>) item;
            cases.add(new Case(
                Subject = (String) row.get('Subject'),
                Description = (String) row.get('Description'),
                Status = 'Closed',
                Origin = 'Web',
                OwnerId = reviewQueue,
                Triage_Status__c = 'Training',
                Repair_Type__c = (String) row.get('Repair_Type__c'),
                Repair_Urgency__c = (String) row.get('Repair_Urgency__c')
            ));
        }
        insert cases;
        TriageModelTrainer.train();
    }
}
