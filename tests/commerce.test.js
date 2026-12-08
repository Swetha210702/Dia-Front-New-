import test from 'node:test';
import assert from 'node:assert/strict';
import {subscriptionPlans,creditPacks} from '../src/core/commercial-catalog.js';
import {simulateSubscription,simulatePlanRun,simulateCreditTopUp} from '../src/core/business.js';
import {previewWorkspace} from '../src/core/preview-data.js';
import {template,applyPlanTemplate} from '../src/core/diet-plan-template.js';
import {outputDelivery} from '../src/core/output-delivery.js';
import {creditsView} from '../src/modules/credit-view.js';
import {settleOutputCredit} from '../functions/output-credits.js';
test('approved plan order, prices, allowances and packs are exact',()=>{
 assert.deepEqual(Object.keys(subscriptionPlans),['Standard','Plus','Pro']);
 assert.deepEqual(Object.values(subscriptionPlans).map(p=>[p.price,p.credits]),[[10000,100],[20000,400],[30000,1000]]);
 assert.deepEqual(creditPacks[10],{credits:10,price:499});assert.deepEqual(creditPacks[50],{credits:50,price:5999});
});
test('one output costs one credit at every tier; top-ups use only configured packs',()=>{
 for(const tier of Object.keys(subscriptionPlans)){const s=previewWorkspace();simulateSubscription(s,tier,'2026-11-26');const before=s.credits;const p=simulatePlanRun(s,{clientId:s.clients[0].id,actorId:'demo-owner'},'2026-11-26T00:00:00Z','PLAN-NEW');assert.equal(s.credits,before-1);assert.equal(p.cost,1);assert.equal(p.documentPages.length,21);assert.equal(s.usageEvents.at(-1).credits,1);simulateCreditTopUp(s,10,'2026-11-26','I1');assert.equal(s.credits,before+9);assert.equal(s.invoices.at(-1).amount,499);simulateCreditTopUp(s,50,'2026-11-26','I2');assert.equal(s.credits,before+59);assert.equal(s.invoices.at(-1).amount,5999);assert.throws(()=>simulateCreditTopUp(s,100,'2026-11-26','I3'));}
});
test('booklet uses client fields and escaped model sections, not reference client data',()=>{
 const s=previewWorkspace(),p=applyPlanTemplate(s.plans[0],{name:'A < B',age:30},{shopping:'<script>alert(1)</script>'});
 assert.equal(template.pages.length,21);assert.ok(p.documentPages[3].includes('A &lt; B'));assert.ok(!p.documentPages.join('').includes('Gowri'));assert.ok(p.documentPages[13].includes('&lt;script&gt;'));assert.ok(p.documentPages[0].includes('data-image-slot="cover-hero"'));
 assert.deepEqual(outputDelivery().formats,['pdf','editable-document']);assert.equal(outputDelivery().templateId,template.id);
 const html=creditsView(s);assert.ok(!html.includes('Input tokens'));assert.ok(!html.includes('Generator performance'));
});
test('trusted settlement charges once per output, never for failure or downloads',async()=>{
 const data=new Map([['workspaces/W/entitlements/current',{credits:3}],['workspaces/W/plans/P',{payload:{id:'P'}}]]);
 const db={doc:p=>p,runTransaction:async fn=>fn({get:async p=>({exists:data.has(p),data:()=>data.get(p)}),update:(p,v)=>data.set(p,{...data.get(p),...v}),create:(p,v)=>data.set(p,v)})};
 assert.equal((await settleOutputCredit(db,{workspaceId:'W',planId:'P',status:'Failed'},()=>1)).charged,0);
 assert.equal((await settleOutputCredit(db,{workspaceId:'W',planId:'P',status:'Completed'},()=>1)).charged,1);
 assert.equal((await settleOutputCredit(db,{workspaceId:'W',planId:'P',status:'Completed'},()=>1)).charged,0);
 assert.equal(data.get('workspaces/W/entitlements/current').credits,2);
});
