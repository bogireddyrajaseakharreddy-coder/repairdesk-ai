public with sharing class CaseTriageController {
    /** Saves the officer's decision. Confirmed cases become training data for the next model. */
    @AuraEnabled
    public static void confirm(Id caseId, String repairType, String urgency) {
        if (String.isBlank(repairType) || String.isBlank(urgency)) {
            throw new AuraHandledException('Choose a repair type and an urgency.');
        }
        Case current = [
            SELECT Suggested_Type__c, Suggested_Urgency__c FROM Case WHERE Id = :caseId WITH USER_MODE
        ];
        Boolean same = current.Suggested_Type__c == repairType && current.Suggested_Urgency__c == urgency;
        update as user new Case(
            Id = caseId,
            Repair_Type__c = repairType,
            Repair_Urgency__c = urgency,
            Triage_Status__c = same ? 'Accepted' : 'Corrected'
        );
    }
}
