const clinical=new Set(['dashboard','clients','diet-plans','create','report-editor','progress','credits','analysis','notifications','settings']);
const ownerActions=new Set(['setup-back','trash-record','confirm-trash-record','restore-record','download-certificate','retry-trigger','choose-tier','buy-credits','view-invoice','download-invoice','billing-csv']);
const ownerForms=new Set(['setup-form','credibility-form','automation-form','settings-form']);
export function canOpenRoute(role,route) {return !['usage','generators','sales'].includes(route)&&(role==='owner'||clinical.has(route));}
export function canUseAction(role,action) {return role==='owner'||!ownerActions.has(action);}
export function canSubmitForm(role,id) {return role==='owner'||!ownerForms.has(id);}
export function canWriteRecord(role,path,active=true) {
 if(role==='owner')return true;
 return active && ['clients','assessments','plans','checkins','activity','personalNotificationReads'].includes(path.split('/')[0]);
}
