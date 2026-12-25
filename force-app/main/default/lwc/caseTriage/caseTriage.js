import { LightningElement, api, wire } from 'lwc';
import { getRecord, getFieldValue, notifyRecordUpdateAvailable } from 'lightning/uiRecordApi';
import { ShowToastEvent } from 'lightning/platformShowToastEvent';
import TYPE from '@salesforce/schema/Case.Suggested_Type__c';
import URGENCY from '@salesforce/schema/Case.Suggested_Urgency__c';
import FINAL_TYPE from '@salesforce/schema/Case.Repair_Type__c';
import FINAL_URGENCY from '@salesforce/schema/Case.Repair_Urgency__c';
import STATUS from '@salesforce/schema/Case.Triage_Status__c';
import CONFIDENCE from '@salesforce/schema/Case.AI_Confidence__c';
import REASON from '@salesforce/schema/Case.AI_Reason__c';
import confirm from '@salesforce/apex/CaseTriageController.confirm';

const FIELDS = [TYPE, URGENCY, FINAL_TYPE, FINAL_URGENCY, STATUS, CONFIDENCE, REASON];
const options = (values) => values.map((value) => ({ label: value, value }));

export default class CaseTriage extends LightningElement {
    @api recordId;
    typeOptions = options(['Damp and Mould', 'Heating and Hot Water', 'Plumbing and Leaks', 'Electrical', 'Gas Safety', 'Doors Windows and Security']);
    urgencyOptions = options(['Routine', 'Urgent', 'Emergency']);
    record;
    type;
    urgency;
    busy = false;

    @wire(getRecord, { recordId: '$recordId', fields: FIELDS })
    wiredCase({ data }) {
        if (data) {
            this.record = data;
            this.type = this.value(FINAL_TYPE) || this.value(TYPE);
            this.urgency = this.value(FINAL_URGENCY) || this.value(URGENCY);
        }
    }

    value(field) {
        return getFieldValue(this.record, field);
    }
    get hasSuggestion() {
        return Boolean(this.record && this.value(URGENCY));
    }
    get suggestedType() {
        return this.value(TYPE) || 'Type not recognised';
    }
    get suggestedUrgency() {
        return this.value(URGENCY);
    }
    get status() {
        return this.value(STATUS);
    }
    get confidence() {
        return Math.round(this.value(CONFIDENCE) || 0);
    }
    get reason() {
        return this.value(REASON);
    }
    get urgencyClass() {
        const theme = { Emergency: 'slds-theme_error', Urgent: 'slds-theme_warning' }[this.suggestedUrgency] || 'slds-theme_success';
        return `slds-badge ${theme}`;
    }
    handleType(event) {
        this.type = event.detail.value;
    }
    handleUrgency(event) {
        this.urgency = event.detail.value;
    }
    async handleConfirm() {
        this.busy = true;
        try {
            await confirm({ caseId: this.recordId, repairType: this.type, urgency: this.urgency });
            await notifyRecordUpdateAvailable([{ recordId: this.recordId }]);
            this.dispatchEvent(new ShowToastEvent({ title: 'Saved', message: 'The AI will learn from this next time it trains.', variant: 'success' }));
        } catch (error) {
            this.dispatchEvent(new ShowToastEvent({ title: 'Not saved', message: error.body?.message || 'Try again.', variant: 'error' }));
        } finally {
            this.busy = false;
        }
    }
}
