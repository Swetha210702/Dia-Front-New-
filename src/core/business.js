import {applySelectedTemplate} from './template-library.js';
import {subscriptionPlans,creditPack,outputCreditCost} from './commercial-catalog.js';
export const demoTiers=subscriptionPlans;
export const stages=['New','Contacted','Qualified','Proposal','Won','Lost'];
export function consumption(events,{actorId,month='',model=''}={}){
 const records=(events||[]).filter(e=>(!actorId||e.actorId===actorId)&&(!month||e.at.startsWith(month))&&(!model||e.model===model));
 const totals={requests:records.length,input:0,output:0,total:0,cached:0,credits:0};
 for(const e of records){totals.input+=e.inputTokens;totals.output+=e.outputTokens;totals.total+=e.inputTokens+e.outputTokens;totals.cached+=e.cachedInputTokens||0;totals.credits+=e.credits;}
 return {records,totals};
}
export function salesSummary(leads=[],payments=[],tasks=[],{month='',associate=''}={}){
 const selected=leads.filter(l=>!associate||l.assignedTo===associate);
 const closed=selected.filter(l=>(!month||l.closedOn.startsWith(month))&&l.stage==='Won');
 const lost=selected.filter(l=>(!month||l.closedOn.startsWith(month))&&l.stage==='Lost');
 const receipts=payments.filter(p=>p.status==='Recorded'&&(!month||p.paidOn.startsWith(month))&&(!associate||p.assignedTo===associate));
 const open=selected.filter(l=>!['Won','Lost'].includes(l.stage));
 return {leads:selected,won:closed.length,lost:lost.length,open:open.length,booked:closed.reduce((s,l)=>s+l.valueMinor,0),received:receipts.reduce((s,p)=>s+p.amountMinor,0),outstanding:closed.reduce((s,l)=>s+l.valueMinor-l.receivedMinor,0),pipeline:open.reduce((s,l)=>s+l.valueMinor,0),conversion:closed.length+lost.length?Math.round(closed.length/(closed.length+lost.length)*100):0,openTasks:tasks.filter(t=>t.status==='Open'&&(!associate||t.assignedTo===associate)).length};
}
export function validateLead(data,members){
 if(!data.title?.trim()||!data.contactName?.trim())throw Error('Enter the opportunity and contact name.');
 if(!members.some(m=>m.id===data.assignedTo&&m.active))throw Error('Choose an active associate.');
 const value=Number(data.value);
 if(!Number.isFinite(value)||value<0||value>1e9)throw Error('Enter a valid deal value.');
 if(!stages.includes(data.stage))throw Error('Choose a deal stage.');
 if(data.stage==='Lost'&&!data.lostReason?.trim())throw Error('Add a reason for the lost deal.');
 if(data.nextFollowUp&&!/^20\d\d-\d\d-\d\d$/.test(data.nextFollowUp))throw Error('Choose a follow-up date.');
 return Math.round(value*100);
}
export function simulateSubscription(state,tier,date){
 if(!state.preview)throw Error('Sample subscriptions are only available in preview.');
 if(!Object.hasOwn(demoTiers,tier))throw Error('Choose a valid plan.');
 state.tier=tier;state.credits=demoTiers[tier].credits;
 state.demoSubscription={tier,status:'Active',started:date};
 state.invoices.push({id:'DEMO-INV-'+(state.invoices.length+1),date,description:tier+' sample subscription',amount:demoTiers[tier].price,status:'Paid',demo:true});
}
export function simulatePlanRun(state,{clientId,actorId,templateId='dietograms-booklet-v1'},date,id){
 if(!state.preview||!Object.hasOwn(demoTiers,state.tier))throw Error('Choose a sample subscription before running a sample plan.');
 const cost=outputCreditCost;
 if(state.credits<cost)throw Error('The sample balance is too low. Test a credit top-up first.');
 if(!state.clients.some(c=>c.id===clientId)||!state.teamMembers.some(m=>m.id===actorId&&m.active))throw Error('Choose a sample client and active associate.');
 const template=state.plans[0];if(!template)throw Error('No sample template is available.');
 const plan={...structuredClone(template),id,clientId,model:state.tier,cost,version:1,status:'Draft',created:date.slice(0,10),name:'Example · '+state.tier+' workflow test'};
 delete plan.published;delete plan.parentId;delete plan.rootPlanId;delete plan.documentHtml;delete plan.documentPages;
 const [inputTokens,outputTokens]=({Standard:[4200,1800],Pro:[6800,3200],Plus:[9400,4600]})[state.tier];
 Object.assign(plan,applySelectedTemplate(plan,state.clients.find(c=>c.id===clientId),templateId));
 state.plans.push(plan);state.credits-=cost;
 state.usageEvents.push({id:'USAGE-'+id,generationId:'GEN-'+id,planId:id,actorId,model:state.tier,providerModel:'Simulated '+state.tier+' model',inputTokens,outputTokens,cachedInputTokens:0,credits:cost,status:'Completed',at:date,demo:true});
 return plan;
}

export function simulateCreditTopUp(s,value,date,id){if(!s.preview)throw Error('Sample purchases require preview mode.');if(!s.tier)throw Error('Choose a sample subscription first.');const p=creditPack(value);s.credits+=p.credits;s.invoices.push({id,date,description:`Sample ${p.credits}-credit top-up`,amount:p.price,status:'Paid',demo:true});}
