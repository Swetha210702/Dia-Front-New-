import test from 'node:test';
import assert from 'node:assert/strict';
import {previewWorkspace} from '../src/core/preview-data.js';
import {consumption,salesSummary,simulateSubscription,simulatePlanRun,validateLead} from '../src/core/business.js';
import {canOpenRoute} from '../src/core/access-policy.js';
import {workspaceRecords} from '../src/services/workspace-records.js';
import {provisionAssociate} from '../functions/owner-service.js';
import {recordGenerationUsage,validateUsage} from '../functions/usage-ledger.js';
test('usage totals count input once, split models and isolate associates',()=>{
 const s=previewWorkspace();const all=consumption(s.usageEvents).totals;
 assert.equal(all.total,16000);assert.equal(all.credits,8);assert.equal(all.cached,1500);
 assert.equal(consumption(s.usageEvents,{actorId:'demo-associate-1'}).totals.total,6000);
 assert.equal(consumption(s.usageEvents,{model:'Pro',month:'2026-11'}).totals.total,10000);
 assert.equal(consumption(s.usageEvents,{month:'2026-10'}).totals.total,0);
 assert.equal(canOpenRoute('salesAssociate','usage'),true);assert.equal(canOpenRoute('salesAssociate','sales'),false);
});
test('owner sales totals distinguish booked, collected and outstanding amounts',()=>{
 const s=previewWorkspace();const t=salesSummary(s.salesLeads,s.salesPayments,s.salesTasks);
 assert.equal(t.booked,1200000);assert.equal(t.received,600000);assert.equal(t.outstanding,600000);assert.equal(t.won,1);assert.equal(t.open,1);
 assert.equal(salesSummary(s.salesLeads,s.salesPayments,s.salesTasks,{associate:'demo-associate-2'}).won,0);
 assert.equal(salesSummary(s.salesLeads,s.salesPayments,s.salesTasks,{month:'2026-10'}).received,0);
});
test('sample checkout creates a sample invoice and cannot activate a live subscription',()=>{
 const s=previewWorkspace();simulateSubscription(s,'Pro','2026-11-24');
 assert.equal(s.tier,'Pro');assert.equal(s.credits,750);assert.equal(s.invoices[0].demo,true);
 assert.equal(s.session,false);assert.equal(s.verified,false);
 assert.throws(()=>simulateSubscription({...s,preview:false},'Plus','2026-11-24'));
 assert.throws(()=>simulateSubscription(s,'Unknown','2026-11-24'));
 assert.equal(workspaceRecords(s).has('usageEvents/DEMO-USAGE-1'),false);
 assert.ok(workspaceRecords(s).has('salesLeads/DEMO-LEAD-1'));
});
test('opportunities require active assignment, valid money and a lost reason',()=>{
 const s=previewWorkspace(),d={title:'Example',contactName:'Example',assignedTo:'demo-associate-1',value:'99.50',stage:'New'};
 assert.equal(validateLead(d,s.teamMembers),9950);
 assert.throws(()=>validateLead({...d,assignedTo:'stranger'},s.teamMembers));
 assert.throws(()=>validateLead({...d,value:'NaN'},s.teamMembers));
 assert.throws(()=>validateLead({...d,stage:'Lost'},s.teamMembers));
});
function adminFixture(fail=false){
 const records=new Map([['workspaces/owner',{ownerId:'owner'}]]),created=[],deleted=[];
 const snapshot=ref=>({exists:records.has(ref),data:()=>records.get(ref)});
 const db={doc:p=>p,runTransaction:async fn=>{const changes=[];const result=await fn({get:async ref=>snapshot(ref),set:(r,d)=>changes.push([r,d]),create:(r,d)=>changes.push([r,d])});if(fail)throw Error('Commit failed');for(const [r,d]of changes)records.set(r,d);return result;}};
 db.doc=p=>({path:p,get:async()=>snapshot(p)});
 const key=r=>typeof r==='string'?r:r.path;
 db.runTransaction=async fn=>{const changes=[];const result=await fn({get:async ref=>snapshot(key(ref)),set:(r,d)=>changes.push([key(r),d]),create:(r,d)=>changes.push([key(r),d])});if(fail)throw Error('Commit failed');for(const [r,d]of changes)records.set(r,d);return result;};
 const auth={createUser:async d=>{created.push(d);return {uid:'new-associate'};},deleteUser:async id=>deleted.push(id)};
 return {db,auth,records,created,deleted,timestamp:()=>123};
}
const accountData={workspaceId:'owner',name:'Example associate',email:'associate@example.invalid',password:'Example-test-only-123!'};
test('associate provisioning requires server-verified ownership and never stores a password in records',async()=>{
 const f=adminFixture();
 await assert.rejects(()=>provisionAssociate({...f,actorId:'stranger',data:accountData}),{code:'permission-denied'});assert.equal(f.created.length,0);
 const result=await provisionAssociate({...f,actorId:'owner',data:accountData});
 assert.equal(result.uid,'new-associate');assert.equal(result.password,undefined);
 assert.equal(f.records.get('workspaces/owner/members/new-associate').active,true);
 assert.ok(!JSON.stringify([...f.records]).includes(accountData.password));
});
test('failed membership provisioning rolls back the newly created auth account',async()=>{
 const f=adminFixture(true);await assert.rejects(()=>provisionAssociate({...f,actorId:'owner',data:accountData}));
 assert.deepEqual(f.deleted,['new-associate']);assert.equal(f.records.has('workspaces/owner/members/new-associate'),false);
});
const usage={workspaceId:'owner',actorId:'associate',generationId:'gen-1',attemptId:'attempt-1',planId:'plan-1',model:'Pro',providerModel:'provider-model-id',inputTokens:1000,outputTokens:500,cachedInputTokens:200,credits:5,status:'Completed',at:'2026-11-24T09:00:00Z'};
test('provider usage is immutable, idempotent and records paid retry attempts separately',async()=>{
 const f=adminFixture();assert.equal(await recordGenerationUsage(f.db,usage,f.timestamp),true);
 assert.equal(await recordGenerationUsage(f.db,usage,f.timestamp),false);
 await assert.rejects(()=>recordGenerationUsage(f.db,{...usage,inputTokens:999},f.timestamp));
 assert.equal(await recordGenerationUsage(f.db,{...usage,attemptId:'attempt-2',status:'Failed',planId:'',credits:0},f.timestamp),true);
 assert.throws(()=>validateUsage({...usage,cachedInputTokens:2000}));assert.throws(()=>validateUsage({...usage,inputTokens:-1}));
});

test('sample plan workflow consumes tier credits, creates a draft and appends attributed simulated usage',()=>{
 const s=previewWorkspace();
 assert.throws(()=>simulatePlanRun(s,{clientId:'DEMO-1001',actorId:'demo-associate-1'},'2026-11-24T00:00:00Z','example'));
 simulateSubscription(s,'Pro','2026-11-24');
 const plan=simulatePlanRun(s,{clientId:'DEMO-1001',actorId:'demo-associate-1'},'2026-11-24T00:00:00Z','DEMO-PLAN-4');
 assert.equal(s.credits,745);assert.equal(plan.status,'Draft');assert.equal(s.usageEvents.at(-1).actorId,'demo-associate-1');assert.equal(s.usageEvents.at(-1).planId,plan.id);assert.equal(s.usageEvents.at(-1).demo,true);
 s.credits=0;assert.throws(()=>simulatePlanRun(s,{clientId:'DEMO-1001',actorId:'demo-associate-1'},'2026-11-24T00:00:00Z','another'));
});
