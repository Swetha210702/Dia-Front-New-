import test from 'node:test';
import assert from 'node:assert/strict';
import {createFirestoreWorkspace} from '../src/services/firestore-workspace.js';
import {createWorkspaceAccess} from '../src/services/workspace-access.js';
import {canOpenRoute,canUseAction,canSubmitForm} from '../src/core/access-policy.js';
import {recordChange} from '../src/core/workspace-actions.js';
function fixture(uid='owner-1') {
 let user={uid,email:uid+'@example.invalid'};
 const data=new Map(),reads=[],watches=new Map();
 const snapshot=path=>({id:path.split('/').at(-1),exists:()=>data.has(path),data:()=>structuredClone(data.get(path))});
 const apply=changes=>{for(const [key,value] of changes){if(value===null)data.delete(key);else data.set(key,structuredClone(value));for(const f of watches.get(key)||[])f(snapshot(key));}};
 const sdk={
  doc:(_, ...p)=>p.join('/'),collection:(_, ...p)=>p.join('/'),serverTimestamp:()=>123,
  where:(field,operator,value)=>({field,operator,value}),query:(ref,filter)=>({ref,filter}),
  getDoc:async path=>{reads.push(path);return snapshot(path);},
  getDocs:async query=>{const path=query.ref||query;reads.push(query);return {docs:[...data.keys()].filter(k=>k.startsWith(path+'/')&&k.split('/').length===path.split('/').length+1).filter(k=>!query.filter||data.get(k)[query.filter.field]===query.filter.value).map(snapshot)};},
  runTransaction:async (_,fn)=>{const writes=[];const result=await fn({get:async path=>{reads.push(path);return snapshot(path);},set:(path,value)=>writes.push([path,value])});apply(writes);return result;},
  writeBatch:()=>{const writes=[];return {set:(p,v)=>writes.push([p,v]),delete:p=>writes.push([p,null]),commit:async()=>apply(writes)};},
  onSnapshot:(path,callback)=>{const listeners=watches.get(path)||new Set();listeners.add(callback);watches.set(path,listeners);return ()=>listeners.delete(callback);},
 };
 const envelope=(id,payload,creator='owner-1')=>({id,workspaceId:'owner-1',createdBy:creator,createdAt:123,updatedAt:123,revision:1,active:true,payload});
 data.set('workspaces/owner-1',{ownerId:'owner-1',schemaVersion:1,createdAt:123});
 data.set('workspaces/owner-1/settings/profile',envelope('profile',{profile:{name:'Owner',company:'Clinic',timezone:'Asia/Kolkata'},setup:{},setupStep:3,onboarded:true,tourDone:true,lastIntakeClientId:null}));
 data.set('workspaces/owner-1/clients/C1',envelope('C1',{id:'C1',name:'Client',age:30,email:'client@example.invalid',height:170,weight:70,target:65,status:'Active'}));
 data.set('workspaces/owner-1/members/sales-1',{name:'Associate',role:'salesAssociate',active:true});
 data.set('userWorkspaceAccess/sales-1/workspaces/owner-1',{name:'Clinic'});
 return {data,reads,sdk,envelope,user:()=>user,setUser:value=>user=value,repository:createFirestoreWorkspace({},sdk,()=>user),access:createWorkspaceAccess({},sdk,()=>user),emit:apply};
}
test('owner loads the existing practice and saves without changing its identity',async()=>{
 const f=fixture(),state=await f.repository.loadWorkspace(f.user());
 assert.equal(state.role,'owner');assert.equal(state.profile.company,'Clinic');assert.equal(state.clients[0].name,'Client');
 state.userId='owner-1';state.clients[0].name='Updated';recordChange(state,'Updated','Client','Updated');
 await f.repository.saveWorkspace(state);
 assert.equal(f.data.get('workspaces/owner-1/clients/C1').payload.name,'Updated');
 assert.equal(f.data.get('workspaces/owner-1/clients/C1').createdBy,'owner-1');
});
test('associate uses canonical membership and only subscribes to clinical data and own activity',async()=>{
 const f=fixture('sales-1');const state=await f.repository.loadWorkspace(f.user(),{workspaceId:'owner-1',name:'Clinic'});
 assert.equal(state.role,'dietPlanGenerator');assert.equal(state.workspaceId,'owner-1');assert.equal(state.onboarded,true);assert.equal(state.clients.length,1);
 const collections=f.reads.filter(x=>typeof x==='string');assert.ok(!collections.some(x=>x.endsWith('/settings')||x.endsWith('/invoices')||x.endsWith('/trash')));
 assert.ok(f.reads.some(x=>x.filter?.field==='createdBy'&&x.filter.value==='sales-1'));
 state.clients[0].name='Edited by associate';state.userId='sales-1';recordChange(state,'Updated','Client','Edited');
 await f.repository.saveWorkspace(state);
 const client=f.data.get('workspaces/owner-1/clients/C1');assert.equal(client.createdBy,'owner-1');assert.equal(client.updatedBy,'sales-1');
 const event=[...f.data].find(([key])=>key.includes('/activity/'))[1];assert.equal(event.payload.actorId,'sales-1');assert.equal(event.createdBy,'sales-1');
 assert.equal(f.data.get('workspaces/owner-1/settings/profile').payload.profile.name,'Owner');
 await f.repository.saveWorkspace(state); // A subsequent ordinary save must not rewrite audit history.
});
test('directory entries alone cannot authorize membership or impersonate an owner',async()=>{
 const f=fixture('stranger');f.data.set('userWorkspaceAccess/stranger/workspaces/owner-1',{name:'Forged label'});
 assert.equal((await f.access.list()).length,1);
 await assert.rejects(()=>f.repository.loadWorkspace(f.user(),{workspaceId:'owner-1'}),{code:'permission-denied'});
 await assert.rejects(()=>f.access.members('owner-1'),{code:'permission-denied'});
 await assert.rejects(()=>f.access.setMember('owner-1',{uid:'stranger',name:'Me'}),{code:'permission-denied'});
});
test('associate deletion is refused before transaction writes',async()=>{
 const f=fixture('sales-1'),state=await f.repository.loadWorkspace(f.user(),{workspaceId:'owner-1'});state.clients=[];
 await assert.rejects(()=>f.repository.saveWorkspace(state),{code:'permission-denied'});assert.equal(f.data.get('workspaces/owner-1/clients/C1').active,true);
});
test('revocation clears repository access and blocks later saves',async()=>{
 const f=fixture('sales-1');let lost=false;
 const state=await f.repository.loadWorkspace(f.user(),{workspaceId:'owner-1',onAccessLost:()=>lost=true});
 f.emit([['workspaces/owner-1/members/sales-1',{name:'Associate',role:'salesAssociate',active:false}]]);
 assert.equal(lost,true);await assert.rejects(()=>f.repository.saveWorkspace(state),{code:'account-changed'});
});
test('owner grants/revokes/restores both canonical membership and discovery atomically',async()=>{
 const f=fixture();await f.access.setMember('owner-1',{uid:'sales-2',name:'New associate'},'Clinic');
 assert.equal(f.data.get('workspaces/owner-1/members/sales-2').active,true);assert.equal(f.data.get('userWorkspaceAccess/sales-2/workspaces/owner-1').name,'Clinic');
 await f.access.setMember('owner-1',{uid:'sales-2',name:'New associate',active:false});assert.equal(f.data.has('userWorkspaceAccess/sales-2/workspaces/owner-1'),false);
 await f.access.setMember('owner-1',{uid:'sales-2',name:'New associate'});assert.equal(f.data.get('workspaces/owner-1/members/sales-2').active,true);
});
test('sales route, form and action policy preserves clinical work and hides owner administration',()=>{
 for(const route of ['dashboard','clients','diet-plans','create','report-editor','progress','analysis','settings','notifications'])assert.equal(canOpenRoute('salesAssociate',route),true);
 for(const route of ['team-access','subscriptions','billing','generators'])assert.equal(canOpenRoute('salesAssociate',route),false);
 for(const action of ['add-client','edit-client','client-create','edit-plan','save-draft','publish-plan','add-checkin'])assert.equal(canUseAction('salesAssociate',action),true);
 for(const action of ['trash-record','confirm-trash-record','choose-tier','buy-credits'])assert.equal(canUseAction('salesAssociate',action),false);
 assert.equal(canSubmitForm('salesAssociate','settings-form'),false);assert.equal(canSubmitForm('salesAssociate','intake-form'),true);
});
