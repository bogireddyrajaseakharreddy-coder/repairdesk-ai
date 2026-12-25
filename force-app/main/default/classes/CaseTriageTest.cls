@IsTest
private class CaseTriageTest {
    @TestSetup
    static void setup() {
        System.runAs(new User(Id = UserInfo.getUserId())) {
            Id permSet = [SELECT Id FROM PermissionSet WHERE Name = 'Repair_Triage_Admin'].Id;
            if ([SELECT COUNT() FROM PermissionSetAssignment WHERE PermissionSetId = :permSet AND AssigneeId = :UserInfo.getUserId()] == 0) {
                insert new PermissionSetAssignment(PermissionSetId = permSet, AssigneeId = UserInfo.getUserId());
            }
        }
        insert new List<Case>{
            example('Damp and Mould', 'Routine', 'Mould patch on the bathroom ceiling'),
            example('Damp and Mould', 'Urgent', 'Black mould and damp on the bedroom wall'),
            example('Plumbing and Leaks', 'Routine', 'Kitchen tap is dripping'),
            example('Plumbing and Leaks', 'Urgent', 'Toilet is blocked and the pipe leaks'),
            example('Gas Safety', 'Routine', 'Book the annual gas certificate visit')
        };
        TriageModelTrainer.train();
    }

    static Case example(String type, String urgency, String text) {
        return new Case(Subject = text, Description = text, Repair_Type__c = type, Repair_Urgency__c = urgency, Triage_Status__c = 'Training');
    }

    static Id queueId(String name) {
        return [SELECT Id FROM Group WHERE Type = 'Queue' AND DeveloperName = :name].Id;
    }

    static Case report(String text) {
        Case c = new Case(Subject = 'New report', Description = text);
        insert c; // The flow runs the classifier.
        return [
            SELECT Id, OwnerId, Repair_Type__c, Repair_Urgency__c, Suggested_Type__c, Suggested_Urgency__c, Triage_Status__c, AI_Reason__c
            FROM Case WHERE Id = :c.Id
        ];
    }

    @IsTest
    static void confidentCaseIsFilledAndRouted() {
        Case c = report('Kitchen tap dripping, kitchen tap dripping');
        Assert.areEqual('Plumbing and Leaks', c.Repair_Type__c);
        Assert.areEqual('Auto-filled', c.Triage_Status__c);
        Assert.areEqual(queueId('Repairs_Plumbing'), c.OwnerId);
    }

    @IsTest
    static void descriptionAddedLaterIsClassified() {
        Case c = new Case(Subject = 'Added later');
        insert c;
        Assert.isNull([SELECT Triage_Status__c FROM Case WHERE Id = :c.Id].Triage_Status__c);
        c.Description = 'Tap is dripping and I can smell gas';
        update c;
        Assert.areEqual('Emergency', [SELECT Repair_Urgency__c FROM Case WHERE Id = :c.Id].Repair_Urgency__c);
    }

    @IsTest
    static void unknownWordsGoToAPerson() {
        Case c = report('Zebra xylophone');
        Assert.isNull(c.Repair_Type__c);
        Assert.isNull(c.Suggested_Type__c);
        Assert.areEqual('Urgent', c.Repair_Urgency__c);
        Assert.areEqual(queueId('Repairs_Review'), c.OwnerId);
        Assert.areEqual('Needs review', c.Triage_Status__c);
    }

    @IsTest
    static void gasSmellIsAlwaysAnEmergency() {
        Case c = report('Tap is dripping and I can smell gas');
        Assert.areEqual('Emergency', c.Repair_Urgency__c);
        Assert.areEqual('Gas Safety', c.Repair_Type__c);
        Assert.areEqual(queueId('Repairs_Emergency'), c.OwnerId);
        Assert.isTrue(c.AI_Reason__c.startsWith('Safety rule'));
    }

    @IsTest
    static void handlesTwoHundredCases() {
        List<Case> cases = new List<Case>();
        for (Integer i = 0; i < 200; i++) {
            cases.add(new Case(Subject = 'Bulk', Description = 'Kitchen tap dripping'));
        }
        Test.startTest();
        insert cases;
        Test.stopTest();
        Assert.areEqual(200, [SELECT COUNT() FROM Case WHERE Subject = 'Bulk' AND Triage_Status__c != NULL]);
    }

    @IsTest
    static void officerDecisionIsSavedAndUsedForTraining() {
        Case c = report('Kitchen tap dripping, kitchen tap dripping');
        CaseTriageController.confirm(c.Id, c.Suggested_Type__c, c.Suggested_Urgency__c);
        Assert.areEqual('Accepted', [SELECT Triage_Status__c FROM Case WHERE Id = :c.Id].Triage_Status__c);
        CaseTriageController.confirm(c.Id, 'Damp and Mould', 'Urgent');
        Assert.areEqual('Corrected', [SELECT Triage_Status__c FROM Case WHERE Id = :c.Id].Triage_Status__c);
        Test.startTest();
        new TriageModelTrainer().execute(null);
        Test.stopTest();
        Assert.areEqual(1, [SELECT COUNT() FROM Triage_Model__c WHERE Training_Cases__c = 6]);
    }

    @IsTest
    static void nightlyRetrainRunsOnlyWhenNeeded() {
        TriageModelTrainer.retrain();
        Assert.areEqual(1, [SELECT COUNT() FROM Triage_Model__c], 'Nothing new was confirmed');
        Case c = report('Kitchen tap dripping, kitchen tap dripping');
        CaseTriageController.confirm(c.Id, 'Plumbing and Leaks', 'Routine');
        TriageModelTrainer.retrain();
        Assert.areEqual(1, [SELECT COUNT() FROM Triage_Model__c WHERE Training_Cases__c = 6]);
    }

    @IsTest
    static void emptyChoiceIsRejected() {
        Case c = report('Kitchen tap dripping');
        try {
            CaseTriageController.confirm(c.Id, '', 'Urgent');
            Assert.fail('Expected an error');
        } catch (AuraHandledException ex) {
            Assert.isNotNull(ex);
        }
    }
}
