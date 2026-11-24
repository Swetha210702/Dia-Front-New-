export function addBusinessPreview(workspace){
 workspace.preview=true;workspace.previewActorId='demo-owner';
 workspace.teamMembers=[{id:'demo-owner',name:'Preview practitioner',active:true,role:'owner'},{id:'demo-associate-1',name:'Jordan Lee',email:'jordan@example.invalid',active:true,role:'salesAssociate'},{id:'demo-associate-2',name:'Casey Patel',email:'casey@example.invalid',active:true,role:'salesAssociate'}];
 workspace.salesLeads=[
  {id:'DEMO-LEAD-1',title:'Monthly nutrition programme',contactName:'Alex Morgan (example)',email:'alex@example.invalid',phone:'',clientId:'DEMO-1001',source:'Referral',assignedTo:'demo-associate-1',valueMinor:1200000,currency:'INR',stage:'Won',nextFollowUp:'',notes:'Fictional closed deal',closedBy:'demo-associate-1',closedOn:'2026-11-10',lostReason:'',receivedMinor:600000,lastPaymentId:'DEMO-PAY-1'},
  {id:'DEMO-LEAD-2',title:'Personalised meal planning',contactName:'Sam Taylor (example)',email:'sam@example.invalid',phone:'',clientId:'DEMO-1002',source:'Website',assignedTo:'demo-associate-2',valueMinor:850000,currency:'INR',stage:'Proposal',nextFollowUp:'2026-11-28',notes:'Example proposal awaiting a decision',closedBy:'',closedOn:'',lostReason:'',receivedMinor:0,lastPaymentId:''}
 ];
 workspace.salesPayments=[{id:'DEMO-PAY-1',leadId:'DEMO-LEAD-1',assignedTo:'demo-associate-1',amountMinor:600000,paidOn:'2026-11-10',reference:'EXAMPLE-RECEIPT',status:'Recorded',currency:'INR'}];
 workspace.salesTasks=[{id:'DEMO-TASK-1',title:'Follow up on proposal',assignedTo:'demo-associate-2',leadId:'DEMO-LEAD-2',dueOn:'2026-11-28',priority:'Normal',status:'Open',completedBy:'',completedOn:''}];
 workspace.usageEvents=[
  {id:'DEMO-USAGE-1',generationId:'DEMO-GEN-1',planId:'DEMO-PLAN-001',actorId:'demo-associate-1',model:'Standard',providerModel:'Example Standard model',inputTokens:4200,outputTokens:1800,cachedInputTokens:500,credits:3,status:'Completed',at:'2026-11-10T09:00:00Z',demo:true},
  {id:'DEMO-USAGE-2',generationId:'DEMO-GEN-2',planId:'DEMO-PLAN-003',actorId:'demo-associate-2',model:'Pro',providerModel:'Example Pro model',inputTokens:6800,outputTokens:3200,cachedInputTokens:1000,credits:5,status:'Completed',at:'2026-11-13T09:00:00Z',demo:true}
 ];
 workspace.employees=[];workspace.salesTargets=[];
 return workspace;
}
