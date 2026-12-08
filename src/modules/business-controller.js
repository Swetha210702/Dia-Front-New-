import {simulateCreditTopUp} from '../core/business.js';
import {demoTiers,simulateSubscription,simulatePlanRun,validateLead} from '../core/business.js';
import {opportunityForm,taskForm,checkoutForm,field} from './business-view.js';
import {initializeBusinessService} from '../services/business-service.js';
import {recordChange} from '../core/workspace-actions.js';
import {esc,toast,money,download} from '../core/ui.js';
export function createBusinessController({state:s,ui,render,showModal,closeModal,persist,requireWorkspace,refreshTeam,team}){
 let service;
 const live=async()=>service ||= await initializeBusinessService();
 const isOwner=()=>s.role==='owner';
 const actor=()=>s.preview?s.previewActorId:s.userId;
 async function save(mutate){
  if(!s.preview&&!requireWorkspace())return;
  const backup=structuredClone(s);
  try{mutate();if(!s.preview&&!await persist())throw Error('Changes could not be saved.');closeModal();render();}
  catch(e){Object.assign(s,backup);throw e;}
 }
 async function action(action,el,id){
  if(!['new-opportunity','edit-opportunity','new-sales-task','complete-sales-task','record-sales-payment','refresh-business','demo-checkout','demo-cancel','demo-topup','demo-invoice','download-demo-invoice','preview-role'].includes(action))return false;
  try{
   if(action==='preview-role'&&s.preview){s.role=s.role==='owner'?'dietPlanGenerator':'owner';s.previewActorId=s.role==='owner'?'demo-owner':'demo-associate-1';ui.usageAssociate='';location.hash='#dashboard';render();return true;}
   if(action==='refresh-business'){if(!s.preview){const workspace=s.workspaceId,uid=s.userId;const rows=await (await live()).usage(workspace,s.role);if(workspace!==s.workspaceId||uid!==s.userId)return true;s.usageEvents=rows;}render();return true;}
   if(!isOwner())throw Error('Only the practice owner can manage sales, team access and billing.');
   if(action==='new-opportunity'||action==='edit-opportunity')showModal(id?'Update opportunity':'New opportunity',opportunityForm(s,s.salesLeads?.find(l=>l.id===id)),'',true);
   if(action==='new-sales-task')showModal('Add follow-up',taskForm(s));
   if(action==='complete-sales-task')await save(()=>{const t=s.salesTasks.find(t=>t.id===id);if(!t||t.status!=='Open')throw Error('This follow-up is no longer open.');Object.assign(t,{status:'Done',completedBy:actor(),completedOn:new Date().toISOString().slice(0,10)});});
   if(action==='record-sales-payment'){const l=s.salesLeads.find(l=>l.id===id);showModal('Record a received payment',`<form id="sales-payment-form" class="business-form form-grid" data-id="${esc(id)}"><p class="full">${esc(l.title)} · ${money((l.valueMinor-l.receivedMinor)/100)} outstanding. Record a payment already received; this does not collect money.</p>${field('Amount received (INR)','amount','','number',`required min="0.01" max="${(l.valueMinor-l.receivedMinor)/100}" step="0.01"`)}${field('Payment date','paidOn',new Date().toISOString().slice(0,10),'date','required')}${field('Receipt / reference','reference','','text','required maxlength="200"')}<button class="btn primary">Record receipt</button></form>`);}
   if(action.startsWith('demo-')&&!s.preview)throw Error('Sample billing is available only in preview.');
   if(action==='demo-checkout'){const tier=el.dataset.tier;if(!demoTiers[tier])throw Error('Choose a valid plan.');showModal('Sample checkout',checkoutForm(tier));}
   if(action==='demo-cancel')await save(()=>{s.demoSubscription={...s.demoSubscription,status:'Cancelled'};s.tier=null;s.credits=0;toast('Sample subscription cancelled. No real subscription changed.');});
   if(action==='demo-topup')await save(()=>simulateCreditTopUp(s,el.dataset.pack,new Date().toISOString().slice(0,10),'DEMO-INV-'+crypto.randomUUID()));
   if(action==='demo-invoice'){const invoice=s.invoices.find(i=>i.id===id&&i.demo);if(!invoice)throw Error('Sample invoice not found.');showModal('Sample invoice',`<div class="notice">SAMPLE ONLY · Not a tax invoice. No payment collected.</div><h3>${esc(invoice.id)}</h3><p>${esc(invoice.date)} · ${esc(invoice.description)}</p><strong>${money(invoice.amount)} · ${esc(invoice.status)}</strong><p><button class="btn secondary" data-action="download-demo-invoice" data-id="${esc(id)}">Download sample invoice</button></p>`);}
   if(action==='download-demo-invoice'){const i=s.invoices.find(i=>i.id===id&&i.demo);if(!i)throw Error('Sample invoice not found.');download(i.id+'.txt',`SAMPLE ONLY — NOT A TAX INVOICE\n${i.id}\n${i.date}\n${i.description}\n${money(i.amount)}\nNo payment was collected.\n`,'text/plain');}
  }catch(e){toast(e.message||'Could not complete this action.');}
  return true;
 }
 async function submit(form){
  if(!['sales-filter-form','usage-filter-form','opportunity-form','sales-task-form','sales-payment-form','demo-checkout-form','create-associate-form','demo-generation-form'].includes(form.id))return false;
  const data=Object.fromEntries(new FormData(form));
  try{
   if(form.id==='usage-filter-form'){ui.usageMonth=data.month;ui.usageAssociate=isOwner()?data.associate:'';ui.usageModel=data.model;render();return true;}
   if(form.id==='demo-generation-form'){await save(()=>{const plan=simulatePlanRun(s,{clientId:data.clientId,actorId:isOwner()?data.actorId:actor(),templateId:data.templateId||'dietograms-booklet-v1'},new Date().toISOString(),'DEMO-PLAN-'+crypto.randomUUID());ui.planId=plan.id;ui.pendingPdfPlan=plan.id;sessionStorage.setItem('dia-selected-plan',plan.id);location.hash='#report-editor';toast('Sample output created using 1 sample credit. No live model was called.');});return true;}
   if(!isOwner())throw Error('Only the practice owner can use this form.');
   if(form.id==='sales-filter-form'){ui.salesMonth=data.month;ui.salesAssociate=data.associate;render();return true;}
   if(form.id==='demo-checkout-form')await save(()=>{simulateSubscription(s,data.tier,new Date().toISOString().slice(0,10));toast('Sample subscription activated. A sample invoice was added to Billing.');});
   if(form.id==='opportunity-form')await save(()=>{
    const valueMinor=validateLead(data,s.teamMembers||[]);s.salesLeads ||= [];
    const old=s.salesLeads.find(l=>l.id===form.dataset.id);if(old?.stage==='Won')throw Error('Closed won deals are locked; use Record payment for collections.');
    const closed=['Won','Lost'].includes(data.stage);
    const lead={id:old?.id||'LEAD-'+crypto.randomUUID(),title:data.title.trim(),contactName:data.contactName.trim(),email:data.email||'',phone:data.phone||'',clientId:old?.clientId||'',source:data.source,assignedTo:data.assignedTo,valueMinor,currency:'INR',stage:data.stage,nextFollowUp:data.nextFollowUp||'',notes:data.notes||'',closedBy:closed?(old?.stage===data.stage?old.closedBy:data.assignedTo):'',closedOn:closed?(old?.stage===data.stage?old.closedOn:new Date().toISOString().slice(0,10)):'',lostReason:data.lostReason||'',receivedMinor:old?.receivedMinor||0,lastPaymentId:old?.lastPaymentId||''};
    if(old)Object.assign(old,lead);else s.salesLeads.push(lead);recordChange(s,old?'Updated':'Created','Sales opportunity',lead.title);
   });
   if(form.id==='sales-task-form')await save(()=>{if(!s.teamMembers?.some(m=>m.id===data.assignedTo&&m.active))throw Error('Choose an active generator.');s.salesTasks ||= [];s.salesTasks.push({id:'TASK-'+crypto.randomUUID(),title:data.title.trim(),assignedTo:data.assignedTo,leadId:'',dueOn:data.dueOn,priority:data.priority,status:'Open',completedBy:'',completedOn:''});});
   if(form.id==='sales-payment-form')await save(()=>{const l=s.salesLeads.find(l=>l.id===form.dataset.id),amountMinor=Math.round(Number(data.amount)*100);if(!l||l.stage!=='Won'||!Number.isSafeInteger(amountMinor)||amountMinor<=0||amountMinor>l.valueMinor-l.receivedMinor)throw Error('Enter an amount within the outstanding balance.');const id='PAY-'+crypto.randomUUID();s.salesPayments ||= [];s.salesPayments.push({id,leadId:l.id,assignedTo:l.closedBy,amountMinor,paidOn:data.paidOn,reference:data.reference.trim(),currency:'INR',status:'Recorded'});l.receivedMinor+=amountMinor;l.lastPaymentId=id;});
   if(form.id==='create-associate-form'){
    const submit=form.querySelector('button[type=submit]');if(submit.disabled)return true;submit.disabled=true;
    try{
     if(data.password.length<12)throw Error('Use a temporary password of at least 12 characters.');
     if(s.preview){const id='demo-associate-'+crypto.randomUUID();s.teamMembers.push({id,name:data.name,email:data.email,active:true,role:'dietPlanGenerator'});form.reset();toast('Sample generator added. No real login was created.');render();}
     else{if(!requireWorkspace())return true;const workspace=s.workspaceId;await (await live()).createAssociate({workspaceId:workspace,name:data.name,email:data.email,password:data.password});if(s.workspaceId!==workspace)return true;form.reset();await refreshTeam();toast('Generator login created and practice access granted.');}
    }catch(e){toast(e.code==='functions/not-found'?'Account creation needs the prepared server function to be deployed.':e.message||'Account creation failed.');}
    finally{form.querySelector('[name=password]').value='';submit.disabled=false;}
   }
  }catch(e){toast(e.message||'Could not save these changes.');}
  return true;
 }
 return {action,submit};
}
