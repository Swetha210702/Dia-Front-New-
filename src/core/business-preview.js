export function addBusinessPreview(workspace){
 workspace.preview=true;workspace.previewActorId='demo-owner';
 workspace.teamMembers=[{id:'demo-owner',name:'Preview practitioner',active:true,role:'owner'},{id:'demo-associate-1',name:'Jordan Lee',email:'jordan@example.invalid',active:true,role:'dietPlanGenerator'},{id:'demo-associate-2',name:'Casey Patel',email:'casey@example.invalid',active:true,role:'dietPlanGenerator'}];
 workspace.salesLeads=[];workspace.salesPayments=[];workspace.salesTasks=[];
 workspace.clients[0].assignedGeneratorId='demo-associate-1';workspace.clients[1].assignedGeneratorId='demo-associate-2';
 workspace.clients[0].weight=69.5;workspace.clients[1].weight=74.6;
 workspace.progress=[{id:'DEMO-CHECK-1',clientId:'DEMO-1001',date:'2026-11-10',weight:70,adherence:78,energy:4,notes:'Example check-in'},{id:'DEMO-CHECK-2',clientId:'DEMO-1001',date:'2026-11-24',weight:69.5,adherence:85,energy:4,notes:'Example follow-up'},{id:'DEMO-CHECK-3',clientId:'DEMO-1002',date:'2026-11-10',weight:75,adherence:80,energy:4,notes:'Example check-in'},{id:'DEMO-CHECK-4',clientId:'DEMO-1002',date:'2026-11-24',weight:74.6,adherence:88,energy:4,notes:'Example follow-up'}];
 workspace.usageEvents=[
  {id:'DEMO-USAGE-1',generationId:'DEMO-GEN-1',planId:'DEMO-PLAN-001',actorId:'demo-associate-1',model:'Standard',providerModel:'Example Standard model',inputTokens:4200,outputTokens:1800,cachedInputTokens:500,credits:3,status:'Completed',at:'2026-11-10T09:00:00Z',demo:true},
  {id:'DEMO-USAGE-2',generationId:'DEMO-GEN-2',planId:'DEMO-PLAN-003',actorId:'demo-associate-2',model:'Pro',providerModel:'Example Pro model',inputTokens:6800,outputTokens:3200,cachedInputTokens:1000,credits:5,status:'Completed',at:'2026-11-13T09:00:00Z',demo:true}
 ];
 workspace.employees=[];workspace.salesTargets=[];
 return workspace;
}
