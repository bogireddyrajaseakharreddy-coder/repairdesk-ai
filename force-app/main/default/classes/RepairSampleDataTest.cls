@IsTest
private class RepairSampleDataTest {
    @IsTest
    static void loadsOnceAndTrains() {
        RepairSampleData.load();
        RepairSampleData.load();
        Assert.areEqual(72, [SELECT COUNT() FROM Case WHERE Triage_Status__c = 'Training']);
        Assert.areEqual(1, [SELECT COUNT() FROM Triage_Model__c WHERE Training_Cases__c = 72]);
        CaseTriageService.Result r = new CaseTriageService().classify('Bathroom tap keeps dripping');
        Assert.areEqual('Plumbing and Leaks', r.repairType);
    }
}
