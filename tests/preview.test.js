import test from 'node:test';
import assert from 'node:assert/strict';
import {previewWorkspace} from '../src/core/preview-data.js';
import {applyAccountSession} from '../src/core/account-session.js';

test('fictional plans are linked, isolated and never authenticated',()=>{
 const preview=previewWorkspace();
 assert.equal(preview.session,false);
 assert.equal(preview.verified,false);
 assert.equal(preview.workspaceId,null);
 assert.equal(preview.userId,null);
 assert.equal(preview.plans.length,3);
 assert.ok(preview.plans.some(plan=>plan.status==='Draft'));
 assert.ok(preview.plans.some(plan=>plan.status==='Published'));
 for(const plan of preview.plans){
  assert.ok(preview.clients.some(client=>client.id===plan.clientId));
  assert.equal(plan.meals.reduce((sum,meal)=>sum+meal.calories,0),plan.calories);
  assert.match(plan.instructions,/Fictional/);
  assert.equal(plan.style.pageColour,'#ffffff');
 }
 assert.equal(preview.credits,0);
 assert.deepEqual(preview.jobs,[]);
 preview.plans[0].meals[0].food='Changed';
 assert.notEqual(preview.plans[1].meals[0].food,'Changed');
 assert.notEqual(previewWorkspace().plans[0].meals[0].food,'Changed');
});
test('signing in removes every fictional client and plan',()=>{
 const preview=previewWorkspace();
 applyAccountSession(preview,{uid:'real-account',email:'real@example.invalid'});
 assert.deepEqual(preview.clients,[]);
 assert.deepEqual(preview.plans,[]);
 assert.equal(preview.verified,false);
});
