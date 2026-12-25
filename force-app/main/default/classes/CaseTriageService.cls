/** Classifies repair cases: the model suggests, fixed safety rules can only raise urgency. */
public without sharing class CaseTriageService {
    public static final Double AUTO_FILL_AT = 0.8;
    private static final List<String> LEVELS = new List<String>{ 'Routine', 'Urgent', 'Emergency' };
    private static final Map<String, String> QUEUE_BY_TYPE = new Map<String, String>{
        'Damp and Mould' => 'Repairs_Damp',
        'Heating and Hot Water' => 'Repairs_Heating',
        'Plumbing and Leaks' => 'Repairs_Plumbing',
        'Electrical' => 'Repairs_Electrical',
        'Gas Safety' => 'Repairs_Gas',
        'Doors Windows and Security' => 'Repairs_Doors'
    };

    private static final Set<String> QUEUE_NAMES = new Set<String>{ 'Repairs_Emergency', 'Repairs_Review' };
    static {
        QUEUE_NAMES.addAll(QUEUE_BY_TYPE.values());
    }

    public class Result {
        public String repairType;
        public String urgency;
        public Double confidence;
        public String reason;
    }

    private TriageModel typeModel = new TriageModel();
    private TriageModel urgencyModel = new TriageModel();
    private List<Triage_Safety_Rule__mdt> rules;

    public CaseTriageService() {
        List<Triage_Model__c> latest = [
            SELECT Type_Model__c, Urgency_Model__c FROM Triage_Model__c
            ORDER BY CreatedDate DESC, Name DESC LIMIT 1
        ];
        if (!latest.isEmpty()) {
            typeModel = (TriageModel) JSON.deserialize(latest[0].Type_Model__c, TriageModel.class);
            urgencyModel = (TriageModel) JSON.deserialize(latest[0].Urgency_Model__c, TriageModel.class);
        }
        // SOQL, because getAll() cuts long text fields to 255 characters.
        rules = [
            SELECT Pattern__c, Also_Pattern__c, Minimum_Urgency__c, Repair_Type__c, Reason__c
            FROM Triage_Safety_Rule__mdt ORDER BY Sort_Order__c
        ];
    }

    public Result classify(String text) {
        String cleaned = TriageModel.clean(text);
        TriageModel.Prediction type = typeModel.predict(text);
        TriageModel.Prediction level = urgencyModel.predict(text);
        Result result = new Result();
        // Zero confidence means no word was recognised: suggest nothing and stay cautious on urgency.
        result.repairType = type.confidence == 0 ? null : type.label;
        result.confidence = type.confidence;
        result.urgency = level.confidence == 0 ? 'Urgent' : level.label;
        if (result.urgency == 'Emergency' && level.confidence < 0.5) {
            result.urgency = 'Urgent';
        }
        List<String> reasons = new List<String>();
        Boolean typeFixed = false;
        for (Triage_Safety_Rule__mdt rule : rules) {
            if (!found(rule.Pattern__c, cleaned)
                || (rule.Also_Pattern__c != null && !found(rule.Also_Pattern__c, cleaned))) {
                continue;
            }
            reasons.add(rule.Reason__c);
            if (LEVELS.indexOf(rule.Minimum_Urgency__c) > LEVELS.indexOf(result.urgency)) {
                result.urgency = rule.Minimum_Urgency__c;
            }
            if (rule.Repair_Type__c != null && !typeFixed) {
                result.repairType = rule.Repair_Type__c;
                result.confidence = 1;
                typeFixed = true;
            }
        }
        result.reason = reasons.isEmpty()
            ? (result.repairType == null
                ? 'Not recognised. A person needs to choose the type.'
                : 'Similar to past ' + result.repairType + ' cases')
            : 'Safety rule: ' + String.join(reasons, '; ');
        return result;
    }

    public static void triage(Set<Id> caseIds) {
        CaseTriageService service = new CaseTriageService();
        Map<String, Id> queues = new Map<String, Id>();
        for (Group q : [SELECT Id, DeveloperName FROM Group WHERE Type = 'Queue' AND DeveloperName IN :QUEUE_NAMES]) {
            queues.put(q.DeveloperName, q.Id);
        }
        List<Case> updates = new List<Case>();
        for (Case c : [
            SELECT Id, Subject, Description FROM Case
            WHERE Id IN :caseIds AND Triage_Status__c = NULL
        ]) {
            String text = String.isBlank(c.Description) ? c.Subject : c.Description;
            if (String.isBlank(text)) {
                continue;
            }
            Result r = service.classify(text);
            Boolean confident = r.repairType != null && r.confidence >= AUTO_FILL_AT;
            Case change = new Case(
                Id = c.Id,
                Suggested_Type__c = r.repairType,
                Suggested_Urgency__c = r.urgency,
                Repair_Urgency__c = r.urgency,
                Repair_Type__c = confident ? r.repairType : null,
                AI_Confidence__c = (Decimal.valueOf(r.confidence) * 100).setScale(2),
                AI_Reason__c = r.reason.left(255),
                Triage_Status__c = confident ? 'Auto-filled' : 'Needs review'
            );
            String queue = r.urgency == 'Emergency' ? 'Repairs_Emergency'
                : confident ? QUEUE_BY_TYPE.get(r.repairType) : 'Repairs_Review';
            if (queues.containsKey(queue)) {
                change.OwnerId = queues.get(queue);
            }
            updates.add(change);
        }
        update updates;
    }

    private static Boolean found(String expression, String text) {
        return Pattern.compile(expression).matcher(text).find();
    }
}
