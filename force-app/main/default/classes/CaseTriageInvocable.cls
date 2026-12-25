public with sharing class CaseTriageInvocable {
    public class Request {
        @InvocableVariable(label='Case Id' required=true)
        public Id caseId;
    }

    @InvocableMethod(label='Classify Repair Cases' category='RepairDesk' description='Suggests repair type and urgency, then routes the case.')
    public static void classify(List<Request> requests) {
        Set<Id> ids = new Set<Id>();
        for (Request r : requests) {
            ids.add(r.caseId);
        }
        CaseTriageService.triage(ids);
    }
}
