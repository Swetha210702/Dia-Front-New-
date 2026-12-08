// One generated output has two representations; it is charged once, not twice.
export function outputDelivery(){return {formats:['pdf','editable-document'],destination:'diet-plan-editor',creditPolicy:'one-credit-per-completed-output-v1',templateId:'dietograms-booklet-v1',representationsPerOutput:2};}
export function readyOutputPlan(job,plans){if(job?.status!=='Completed'||!job.planId)return null;return plans.find(p=>p.id===job.planId)||null;}
