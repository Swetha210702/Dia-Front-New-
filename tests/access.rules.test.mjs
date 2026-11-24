import * as firestoreSdk from 'firebase/firestore';
import {createFirestoreWorkspace} from '../src/services/firestore-workspace.js';
import {recordChange} from '../src/core/workspace-actions.js';
import test, {before, after, beforeEach} from 'node:test';
import assert from 'node:assert/strict';
import {readFile} from 'node:fs/promises';
import {initializeTestEnvironment, assertSucceeds, assertFails} from '@firebase/rules-unit-testing';
import {doc, collection, getDoc, getDocs, setDoc, updateDoc, deleteDoc,
  writeBatch, runTransaction, serverTimestamp, setLogLevel} from 'firebase/firestore';
setLogLevel('silent');
let env;
const owner = 'owner-1', associate = 'sales-1', stranger = 'stranger';
const db = uid => env.authenticatedContext(uid).firestore();
const ref = (store, c, id, w = owner) => doc(store, 'workspaces', w, c, id);
const client = {id: 'DIA-1001', name: 'Client', email: 'client@example.invalid',
  age: 30, height: 170, weight: 70, target: 68, status: 'Active'};
const envelope = (payload, actor = owner, revision = 1) => ({workspaceId: owner,
  id: payload.id, schemaVersion: 1, createdBy: actor, updatedBy: actor,
  createdAt: serverTimestamp(), updatedAt: serverTimestamp(), revision, active: true, payload});
const member = (active = true) => ({role: 'salesAssociate', active, name: 'Associate',
  updatedBy: owner, updatedAt: serverTimestamp()});
async function grant(active = true) {
  const store = db(owner), batch = writeBatch(store);
  batch.set(ref(store, 'members', associate), member(active));
  const directory = doc(store, 'userWorkspaceAccess', associate, 'workspaces', owner);
  if (active) batch.set(directory, {name: 'Practice'}); else batch.delete(directory);
  await assertSucceeds(batch.commit());
}
before(async () => {
  env = await initializeTestEnvironment({projectId: 'demo-dia-roles', firestore: {
    host: '127.0.0.1', port: 8086, rules: await readFile(new URL('../database/firestore.rules', import.meta.url), 'utf8'),
  }});
});
after(async () => {await env?.cleanup();});
beforeEach(async () => {
  await env.clearFirestore();
  await setDoc(doc(db(owner), 'workspaces', owner), {ownerId: owner, schemaVersion: 1, createdAt: serverTimestamp()});
});

test('legacy owner workspace remains readable and keeps immutable ownership', async () => {
  const store = db(owner);
  await assertSucceeds(setDoc(ref(store, 'clients', client.id), envelope(client)));
  await assertSucceeds(getDocs(collection(store, 'workspaces', owner, 'clients')));
  await assertFails(updateDoc(doc(store, 'workspaces', owner), {ownerId: associate}));
  await assertFails(deleteDoc(doc(store, 'workspaces', owner)));
});
test('owner can atomically grant, revoke and restore discoverable access', async () => {
  await grant();
  const store = db(associate), directory = doc(store, 'userWorkspaceAccess', associate, 'workspaces', owner);
  assert.equal((await getDoc(directory)).data().name, 'Practice');
  await grant(false);
  assert.equal((await getDoc(directory)).exists(), false);
  await grant();
  await assertSucceeds(getDoc(doc(store, 'workspaces', owner)));
});
test('associate cannot grant, self-promote or reactivate membership', async () => {
  await grant(); const store = db(associate);
  await assertFails(setDoc(ref(store, 'members', stranger), {...member(), updatedBy: associate}));
  await assertFails(updateDoc(ref(store, 'members', associate), {role: 'owner'}));
  await grant(false);
  await assertFails(updateDoc(ref(store, 'members', associate), {active: true}));
});
test('directory is private and cannot be forged or used to impersonate an owner', async () => {
  await grant(); const store = db(associate);
  await assertSucceeds(getDocs(collection(store, 'userWorkspaceAccess', associate, 'workspaces')));
  await assertFails(getDocs(collection(db(stranger), 'userWorkspaceAccess', associate, 'workspaces')));
  await assertFails(setDoc(doc(store, 'userWorkspaceAccess', associate, 'workspaces', stranger), {name: 'Forged'}));
  await assertFails(setDoc(doc(db(owner), 'userWorkspaceAccess', stranger, 'workspaces', owner), {name: 'No membership'}));
  await assertFails(setDoc(ref(db(owner), 'members', owner), member()));
});
test('anonymous and unrelated users cannot read practice or clinical records', async () => {
  for (const store of [env.unauthenticatedContext().firestore(), db(stranger)]) {
    await assertFails(getDoc(doc(store, 'workspaces', owner)));
    await assertFails(getDocs(collection(store, 'workspaces', owner, 'clients')));
    await assertFails(setDoc(ref(store, 'clients', client.id), envelope(client, stranger)));
  }
});
test('associate clinical subscriptions work but business collections stay private', async () => {
  await grant(); const store = db(associate);
  for (const c of ['clients','assessments','plans','checkins','generations','entitlements','notifications']) {
    await assertSucceeds(getDocs(collection(store, 'workspaces', owner, c)));
  }
  for (const c of ['settings','invoices','creditLedger','files','trash','activity','members']) {
    await assertFails(getDocs(collection(store, 'workspaces', owner, c)));
    if (c == 'activity') {
      await env.withSecurityRulesDisabled(async ctx => setDoc(ref(ctx.firestore(), c, 'current'), envelope({id: 'current'})));
    }
    await assertFails(getDoc(ref(store, c, 'current')));
  }
  await assertSucceeds(getDoc(ref(store, 'members', associate)));
});
test('associate saves a client with an audit event in one transaction', async () => {
  await grant(); const store = db(associate);
  await assertSucceeds(runTransaction(store, async tx => {
    const c = ref(store, 'clients', client.id), a = ref(store, 'activity', 'EVENT-1');
    await tx.get(c); await tx.get(a);
    tx.set(c, envelope(client, associate));
    tx.set(a, envelope({id: 'EVENT-1', action: 'Created', entity: 'Client', label: 'Client', actorId: associate, at: 1}, associate));
  }));
  assert.equal((await getDoc(ref(db(owner), 'clients', client.id))).data().createdBy, associate);
});
test('cross-role edits preserve creator, require next revision and record actor', async () => {
  await grant(); const store = db(associate), target = ref(store, 'clients', client.id);
  await setDoc(ref(db(owner), 'clients', client.id), envelope(client));
  await assertSucceeds(updateDoc(target, {'payload.name': 'Edited by sales', revision: 2, updatedBy: associate, updatedAt: serverTimestamp()}));
  await assertFails(updateDoc(target, {createdBy: associate, revision: 3, updatedAt: serverTimestamp()}));
  await assertFails(updateDoc(target, {'payload.name': 'Stale', revision: 2, updatedAt: serverTimestamp()}));
  await assertSucceeds(updateDoc(ref(db(owner), 'clients', client.id), {'payload.name': 'Owner edit', revision: 3, updatedBy: owner, updatedAt: serverTimestamp()}));
});
test('associate can save assessments and check-ins but cannot delete clients', async () => {
  await grant(); const store = db(associate);
  await setDoc(ref(store, 'clients', client.id), envelope(client, associate));
  await assertSucceeds(setDoc(ref(store, 'assessments', client.id), envelope({id: client.id, answers: {review: true}, step: 4}, associate)));
  await assertSucceeds(setDoc(ref(store, 'checkins', 'CHECK-1'), envelope({id: 'CHECK-1', clientId: client.id, weight: 69, adherence: 80, energy: 4, date: '2026-11-22'}, associate)));
  await assertFails(updateDoc(ref(store, 'clients', client.id), {active: false, revision: 2, updatedAt: serverTimestamp()}));
  await assertFails(deleteDoc(ref(store, 'clients', client.id)));
});
test('owner alone can soft-delete and restore clinical records', async () => {
  const store = db(owner), target = ref(store, 'clients', client.id);
  await setDoc(target, envelope(client));
  await assertSucceeds(updateDoc(target, {active: false, revision: 2, updatedAt: serverTimestamp()}));
  await grant();
  await assertFails(updateDoc(ref(db(associate), 'clients', client.id), {active: true, revision: 3, updatedBy: associate, updatedAt: serverTimestamp()}));
  await assertSucceeds(updateDoc(target, {active: true, revision: 3, updatedAt: serverTimestamp()}));
});
test('no client role can forge server balances, invoices or generation results', async () => {
  await grant();
  for (const uid of [owner, associate]) for (const c of ['entitlements','creditLedger','invoices','generations','files']) {
    await assertFails(setDoc(ref(db(uid), c, 'current'), envelope({id: 'current', credits: 999, status: 'Completed'}, uid)));
  }
});
test('associate may edit and publish server draft but cannot forge a model plan', async () => {
  await grant(); const store = db(associate);
  const plan = {id: 'PLAN-1', name: 'Plan', status: 'Draft', clientId: client.id, model: 'Pro', cost: 5, version: 1};
  await assertFails(setDoc(ref(store, 'plans', plan.id), envelope(plan, associate)));
  await env.withSecurityRulesDisabled(async ctx => setDoc(ref(ctx.firestore(), 'plans', plan.id), envelope(plan)));
  await assertSucceeds(updateDoc(ref(store, 'plans', plan.id), {'payload.name': 'Reviewed', revision: 2, updatedBy: associate, updatedAt: serverTimestamp()}));
  await assertFails(updateDoc(ref(store, 'plans', plan.id), {'payload.model': 'Plus', revision: 3, updatedAt: serverTimestamp()}));
  await assertSucceeds(updateDoc(ref(store, 'plans', plan.id), {'payload.status': 'Published', revision: 3, updatedAt: serverTimestamp()}));
  await assertFails(updateDoc(ref(store, 'plans', plan.id), {'payload.name': 'Changed after publication', revision: 4, updatedAt: serverTimestamp()}));
});
test('sales drafts copied from a plan retain model and credit provenance', async () => {
  await grant(); const store = db(associate);
  const source = {id: 'PLAN-1', name: 'Plan', status: 'Published', clientId: client.id, model: 'Pro', cost: 5, version: 1};
  await env.withSecurityRulesDisabled(async ctx => setDoc(ref(ctx.firestore(), 'plans', source.id), envelope(source)));
  const copy = {...source, id: 'PLAN-2', status: 'Draft', parentId: source.id, version: 2};
  await assertSucceeds(setDoc(ref(store, 'plans', copy.id), envelope(copy, associate)));
  await assertFails(setDoc(ref(store, 'plans', 'PLAN-3'), envelope({...copy, id: 'PLAN-3', model: 'Plus'}, associate)));
});
test('revocation blocks reads and saves immediately, while membership remains observable', async () => {
  await grant(); const store = db(associate);
  await setDoc(ref(store, 'clients', client.id), envelope(client, associate));
  await grant(false);
  await assertFails(getDoc(ref(store, 'clients', client.id)));
  await assertFails(getDocs(collection(store, 'workspaces', owner, 'plans')));
  await assertFails(updateDoc(ref(store, 'clients', client.id), {'payload.name': 'After revocation', revision: 2, updatedAt: serverTimestamp()}));
  assert.equal((await getDoc(ref(store, 'members', associate))).data().active, false);
});
test('membership grants no access to another practice', async () => {
  await grant();
  await setDoc(doc(db(stranger), 'workspaces', stranger), {ownerId: stranger, schemaVersion: 1, createdAt: serverTimestamp()});
  await assertFails(getDocs(collection(db(associate), 'workspaces', stranger, 'clients')));
  await assertFails(setDoc(ref(db(associate), 'clients', client.id, stranger), {...envelope(client, associate), workspaceId: stranger}));
});
test('associate cannot modify profile, scheduling, audit attribution or audit history', async () => {
  await grant(); const store = db(associate);
  await assertFails(setDoc(ref(store, 'settings', 'automation'), envelope({id: 'automation', enabled: true, mode: 'generate', clientIds: [], runs: {}}, associate)));
  const event = {id: 'EVENT-1', action: 'Created', entity: 'Client', label: 'Client', actorId: associate, at: 1};
  await assertFails(setDoc(ref(store, 'activity', event.id), envelope({...event, actorId: owner}, associate)));
  await setDoc(ref(store, 'activity', event.id), envelope(event, associate));
  await assertFails(updateDoc(ref(store, 'activity', event.id), {'payload.label': 'Rewritten', revision: 2, updatedAt: serverTimestamp()}));
});

const opportunity = (id = 'LEAD-1', assignedTo = associate) => ({id, title: 'Nutrition programme', contactName: 'Customer', email: 'customer@example.invalid', phone: '9000000000', clientId: '', source: 'Website', assignedTo,
  valueMinor: 100000, currency: 'INR', stage: 'New', nextFollowUp: '2026-11-23', notes: '', closedBy: '', closedOn: '', lostReason: '', receivedMinor: 0, lastPaymentId: ''});
async function createLead() { await grant(); await setDoc(ref(db(owner), 'salesLeads', 'LEAD-1'), envelope(opportunity())); }
async function wonLead() {
  await createLead();
  await updateDoc(ref(db(owner), 'salesLeads', 'LEAD-1'), {'payload.stage': 'Won', 'payload.closedBy': associate, 'payload.closedOn': '2026-11-22', revision: 2, updatedAt: serverTimestamp()});
}
const employee = {id: associate, name: 'Employee', jobTitle: 'Sales associate', manager: 'Owner', email: 'employee@example.invalid', phone: '9000000000', startOn: '2026-11-01', status: 'Active'};

test('CRM queries are owner-only, even when leads are assigned to an associate', async () => {
  await createLead(); const salesDb = db(associate), ownerDb = db(owner);
  const {query, where} = await import('firebase/firestore');
  await assertFails(getDocs(query(collection(salesDb, 'workspaces', owner, 'salesLeads'), where('payload.assignedTo', '==', associate))));
  await assertFails(getDocs(collection(salesDb, 'workspaces', owner, 'salesLeads')));
  await assertFails(updateDoc(ref(salesDb, 'salesLeads', 'LEAD-1'), {'payload.assignedTo': owner, revision: 2, updatedAt: serverTimestamp()}));
  await assertSucceeds(updateDoc(ref(ownerDb, 'salesLeads', 'LEAD-1'), {'payload.assignedTo': owner, revision: 2, updatedBy: owner, updatedAt: serverTimestamp()}));
  await assertFails(getDoc(ref(salesDb, 'salesLeads', 'LEAD-1')));
  await assertFails(getDocs(query(collection(salesDb, 'workspaces', owner, 'salesLeads'), where('payload.assignedTo', '==', associate))));
});
test('employee profiles and targets are owner-only', async () => {
  await grant(); const ownerDb = db(owner), salesDb = db(associate);
  await assertSucceeds(setDoc(ref(ownerDb, 'employees', associate), envelope(employee)));
  const target = {id: associate+'_2026-11', assignedTo: associate, month: '2026-11', wins: 10, amountMinor: 500000, currency: 'INR'};
  await assertSucceeds(setDoc(ref(ownerDb, 'salesTargets', target.id), envelope(target)));
  const {query, where} = await import('firebase/firestore');
  await assertFails(getDocs(query(collection(salesDb, 'workspaces', owner, 'employees'), where('id', '==', associate))));
  await assertFails(getDocs(query(collection(salesDb, 'workspaces', owner, 'salesTargets'), where('payload.assignedTo', '==', associate))));
  await assertFails(getDocs(collection(salesDb, 'workspaces', owner, 'employees')));
  await assertFails(updateDoc(ref(salesDb, 'employees', associate), {'payload.jobTitle': 'Owner', revision: 2, updatedBy: associate, updatedAt: serverTimestamp()}));
  await assertFails(updateDoc(ref(salesDb, 'salesTargets', target.id), {'payload.wins': 1, revision: 2, updatedBy: associate, updatedAt: serverTimestamp()}));
  await assertFails(setDoc(ref(ownerDb, 'salesTargets', 'wrong-id'), envelope({...target, id: 'wrong-id'})));
});
test('owner records an active employee as closer and cannot forge completed sales on creation', async () => {
  await createLead(); const store = db(owner);
  await assertFails(setDoc(ref(store, 'salesLeads', 'FORGED'), envelope({...opportunity('FORGED'), stage: 'Won', closedBy: associate, closedOn: '2026-11-22'})));
  await assertFails(updateDoc(ref(store, 'salesLeads', 'LEAD-1'), {'payload.stage': 'Won', 'payload.closedBy': stranger, 'payload.closedOn': '2026-11-22', revision: 2, updatedAt: serverTimestamp()}));
  await assertSucceeds(updateDoc(ref(store, 'salesLeads', 'LEAD-1'), {'payload.stage': 'Won', 'payload.closedBy': associate, 'payload.closedOn': '2026-11-22', revision: 2, updatedAt: serverTimestamp()}));
  for (const uid of [owner, associate]) {
    await assertFails(updateDoc(ref(db(uid), 'salesLeads', 'LEAD-1'), {'payload.valueMinor': 200000, revision: 3, updatedBy: uid, updatedAt: serverTimestamp()}));
    await assertFails(updateDoc(ref(db(uid), 'salesLeads', 'LEAD-1'), {active: false, revision: 3, updatedBy: uid, updatedAt: serverTimestamp()}));
  }
});
test('owner-created close credits the owner rather than inventing an employee closer', async () => {
  await createLead();
  await assertSucceeds(updateDoc(ref(db(owner), 'salesLeads', 'LEAD-1'), {'payload.stage': 'Won', 'payload.closedBy': owner, 'payload.closedOn': '2026-11-22', revision: 2, updatedBy: owner, updatedAt: serverTimestamp()}));
});
test('lost deals need a reason and preserve closing attribution on ordinary edits', async () => {
  await createLead(); const target = ref(db(owner), 'salesLeads', 'LEAD-1');
  await assertFails(updateDoc(target, {'payload.stage': 'Lost', 'payload.closedBy': associate, 'payload.closedOn': '2026-11-22', revision: 2, updatedAt: serverTimestamp()}));
  await assertSucceeds(updateDoc(target, {'payload.stage': 'Lost', 'payload.closedBy': associate, 'payload.closedOn': '2026-11-22', 'payload.lostReason': 'Budget', revision: 2, updatedAt: serverTimestamp()}));
  await assertFails(updateDoc(target, {'payload.closedBy': owner, revision: 3, updatedAt: serverTimestamp()}));
});
test('only owner can record and void payments with matching atomic balances', async () => {
  await wonLead(); const store = db(owner), lead = ref(store, 'salesLeads', 'LEAD-1');
  const payment = {id: 'PAY-1', leadId: 'LEAD-1', assignedTo: associate, amountMinor: 40000, paidOn: '2026-11-22', reference: 'Receipt 01', status: 'Recorded', currency: 'INR'};
  await assertFails(setDoc(ref(db(associate), 'salesPayments', payment.id), envelope(payment, associate)));
  await assertFails(getDocs(collection(db(associate), 'workspaces', owner, 'salesPayments')));
  await assertFails(setDoc(ref(store, 'salesPayments', payment.id), envelope(payment)));
  const batch = writeBatch(store);
  batch.set(ref(store, 'salesPayments', payment.id), envelope(payment));
  batch.update(lead, {'payload.receivedMinor': 40000, 'payload.lastPaymentId': payment.id, revision: 3, updatedBy: owner, updatedAt: serverTimestamp()});
  await assertSucceeds(batch.commit());
  await assertFails(updateDoc(lead, {'payload.receivedMinor': 80000, revision: 4, updatedBy: owner, updatedAt: serverTimestamp()}));
  const correction = writeBatch(store);
  correction.update(ref(store, 'salesPayments', payment.id), {'payload.status': 'Voided', revision: 2, updatedAt: serverTimestamp()});
  correction.update(lead, {'payload.receivedMinor': 0, revision: 4, updatedBy: owner, updatedAt: serverTimestamp()});
  await assertSucceeds(correction.commit());
  await assertFails(updateDoc(ref(store, 'salesPayments', payment.id), {'payload.status': 'Recorded', revision: 3, updatedAt: serverTimestamp()}));
  assert.equal((await getDoc(lead)).data().payload.receivedMinor, 0);
});
test('negative amounts, overpayments and false collection totals fail', async () => {
  await wonLead(); const store = db(owner), lead = ref(store, 'salesLeads', 'LEAD-1');
  await assertFails(updateDoc(ref(db(associate), 'salesLeads', 'LEAD-1'), {'payload.receivedMinor': 100000, revision: 3, updatedAt: serverTimestamp()}));
  for (const amount of [-1, 100001]) {
    const payment = {id: 'BAD', leadId: 'LEAD-1', assignedTo: associate, amountMinor: amount, paidOn: '2026-11-22', reference: 'Invalid', status: 'Recorded', currency: 'INR'};
    const batch = writeBatch(store); batch.set(ref(store, 'salesPayments', payment.id), envelope(payment));
    batch.update(lead, {'payload.receivedMinor': amount, 'payload.lastPaymentId': payment.id, revision: 3, updatedBy: owner, updatedAt: serverTimestamp()});
    await assertFails(batch.commit());
  }
});
test('follow-up completion is assigned and attributed, with no cross-employee linking', async () => {
  await createLead(); const store = db(owner);
  const task = {id: 'TASK-1', title: 'Call prospect', assignedTo: associate, leadId: 'LEAD-1', dueOn: '2026-11-23', priority: 'High', status: 'Open', completedBy: '', completedOn: ''};
  await assertSucceeds(setDoc(ref(store, 'salesTasks', task.id), envelope(task)));
  await assertFails(updateDoc(ref(store, 'salesTasks', task.id), {'payload.status': 'Done', 'payload.completedBy': stranger, 'payload.completedOn': '2026-11-22', revision: 2, updatedAt: serverTimestamp()}));
  await assertSucceeds(updateDoc(ref(store, 'salesTasks', task.id), {'payload.status': 'Done', 'payload.completedBy': owner, 'payload.completedOn': '2026-11-22', revision: 2, updatedAt: serverTimestamp()}));
  await assertFails(updateDoc(ref(store, 'salesTasks', task.id), {'payload.assignedTo': owner, revision: 3, updatedAt: serverTimestamp()}));
  await assertFails(setDoc(ref(db(owner), 'salesTasks', 'OTHER'), envelope({...task, id: 'OTHER', assignedTo: owner})));
});
test('associates can query their activity but not the whole audit history', async () => {
  await grant(); const {query, where} = await import('firebase/firestore');
  const store = db(associate);
  await assertSucceeds(getDocs(query(collection(store, 'workspaces', owner, 'activity'), where('createdBy', '==', associate))));
  await assertFails(getDocs(collection(store, 'workspaces', owner, 'activity')));
});
test('revocation also blocks new employee, pipeline, target and follow-up reads', async () => {
  await createLead(); await grant(false);
  await assertFails(getDoc(ref(db(associate), 'salesLeads', 'LEAD-1')));
  const {query, where} = await import('firebase/firestore');
  for (const c of ['salesLeads','salesTasks','salesTargets']) {
    await assertFails(getDocs(query(collection(db(associate), 'workspaces', owner, c), where('payload.assignedTo', '==', associate))));
  }
  await assertFails(getDocs(query(collection(db(associate), 'workspaces', owner, 'employees'), where('id', '==', associate))));
});

test('automation edits preserve server run history and cannot forge runs', async () => {
  const store = db(owner);
  const config = {id: 'automation', enabled: true, mode: 'remind', clientIds: ['DIA-1001'], runs: {one: {status: 'Completed', clientId: 'DIA-1001'}}};
  await env.withSecurityRulesDisabled(async context => {
    await setDoc(ref(context.firestore(), 'settings', 'automation'), envelope(config));
  });
  await assertSucceeds(updateDoc(ref(store, 'settings', 'automation'), {'payload.enabled':false, revision:2, updatedAt:serverTimestamp(), updatedBy:owner}));
  await assertFails(updateDoc(ref(store, 'settings', 'automation'), {'payload.runs':{}, revision:3, updatedAt:serverTimestamp(), updatedBy:owner}));
  await assertFails(updateDoc(ref(store, 'settings', 'automation'), {'payload.runs':{...config.runs,fake:{status:'Completed'}}, revision:3, updatedAt:serverTimestamp(), updatedBy:owner}));
});

test('original website repository works end to end for owner and associate with canonical rules', async () => {
  await grant();
  const ownerRepository = createFirestoreWorkspace(db(owner), firestoreSdk, () => ({uid:owner}));
  const associateRepository = createFirestoreWorkspace(db(associate), firestoreSdk, () => ({uid:associate}));
  try {
    const initial = await ownerRepository.loadWorkspace({uid:owner,email:'owner@example.invalid'});
    initial.userId=owner;initial.clients.push({...client});
    recordChange(initial,'Created','Client','Client');
    await ownerRepository.saveWorkspace(initial);
    const shared=await associateRepository.loadWorkspace({uid:associate,email:'associate@example.invalid'},{workspaceId:owner,name:'Practice'});
    shared.userId=associate;shared.clients[0].name='Updated through original website';
    recordChange(shared,'Updated','Client',shared.clients[0].name);
    await associateRepository.saveWorkspace(shared);
    await associateRepository.saveWorkspace(shared);
    const stored=(await getDoc(ref(db(owner),'clients',client.id))).data();
    assert.equal(stored.payload.name,'Updated through original website');
    assert.equal(stored.createdBy,owner);assert.equal(stored.updatedBy,associate);
    const events=await getDocs(collection(db(owner),'workspaces',owner,'activity'));
    assert.equal(events.docs.length,2);
    assert.ok(events.docs.some(d=>d.data().payload.actorId===associate));
  } finally {ownerRepository.close();associateRepository.close();}
});

test('usage ledger is server-only and associates can query only their own provider usage',async()=>{
 await grant();
 const event=actor=>({id:'usage-'+actor,actorId:actor,inputTokens:100,outputTokens:50,model:'Pro'});
 await env.withSecurityRulesDisabled(async context=>{
  const store=context.firestore();
  for(const actor of [associate,owner])await setDoc(ref(store,'usageEvents','usage-'+actor),envelope(event(actor)));
 });
 await assertSucceeds(getDocs(collection(db(owner),'workspaces',owner,'usageEvents')));
 await assertFails(getDocs(collection(db(associate),'workspaces',owner,'usageEvents')));
 await assertSucceeds(getDocs(firestoreSdk.query(collection(db(associate),'workspaces',owner,'usageEvents'),firestoreSdk.where('payload.actorId','==',associate))));
 await assertFails(getDoc(ref(db(associate),'usageEvents','usage-'+owner)));
 await assertFails(setDoc(ref(db(owner),'usageEvents','forged'),envelope(event(owner))));
 await assertFails(setDoc(ref(db(associate),'usageEvents','forged'),envelope(event(associate),associate)));
 await grant(false);
 await assertFails(getDoc(ref(db(associate),'usageEvents','usage-'+associate)));
});

test('canonical generator role can use all clients but cannot alter owner assignments',async()=>{
 const store=db(owner),batch=writeBatch(store);
 batch.set(ref(store,'members',associate),{...member(),role:'dietPlanGenerator'});
 batch.set(doc(store,'userWorkspaceAccess',associate,'workspaces',owner),{name:'Practice'});await assertSucceeds(batch.commit());
 await assertSucceeds(setDoc(ref(store,'clients',client.id),envelope({...client,assignedGeneratorId:associate})));
 await assertSucceeds(getDocs(collection(db(associate),'workspaces',owner,'clients')));
 await assertSucceeds(updateDoc(ref(db(associate),'clients',client.id),{payload:{...client,name:'Updated',assignedGeneratorId:associate},updatedBy:associate,updatedAt:serverTimestamp(),revision:2}));
 await assertFails(updateDoc(ref(db(associate),'clients',client.id),{payload:{...client,assignedGeneratorId:''},updatedBy:associate,updatedAt:serverTimestamp(),revision:3}));
 await assertSucceeds(updateDoc(ref(store,'clients',client.id),{payload:{...client,assignedGeneratorId:''},updatedBy:owner,updatedAt:serverTimestamp(),revision:3}));
 await assertFails(setDoc(ref(db(associate),'clients','C2'),envelope({...client,id:'C2',assignedGeneratorId:associate},associate)));
});

test('generators read practice notifications and keep read receipts private',async()=>{
 await grant();
 await env.withSecurityRulesDisabled(async c=>{await setDoc(ref(c.firestore(),'notifications','N1'),envelope({id:'N1',title:'Plan ready'}));});
 const store=db(associate),id=associate+'--N1';
 await assertSucceeds(getDocs(collection(store,'workspaces',owner,'notifications')));
 const payload={id,notificationId:'N1',actorId:associate,read:true};
 await assertSucceeds(setDoc(ref(store,'personalNotificationReads',id),envelope(payload,associate)));
 await assertSucceeds(getDocs(firestoreSdk.query(collection(store,'workspaces',owner,'personalNotificationReads'),firestoreSdk.where('payload.actorId','==',associate))));
 await assertFails(getDocs(collection(store,'workspaces',owner,'personalNotificationReads')));
 await assertFails(getDoc(ref(db(owner),'personalNotificationReads',id)));
 await assertFails(setDoc(ref(store,'personalNotificationReads','forged'),envelope({...payload,id:'forged',actorId:owner},associate)));
 await assertFails(setDoc(ref(store,'notificationReads','N1'),envelope({id:'N1',read:true},associate)));
 await grant(false);
 await assertFails(getDoc(ref(store,'personalNotificationReads',id)));
});

 test('generator repository saves and reloads personal read status without changing owner receipts',async()=>{
 await grant();
 await env.withSecurityRulesDisabled(async c=>{await setDoc(ref(c.firestore(),'notifications','N1'),envelope({id:'N1',title:'Plan ready'}));});
 const account={uid:associate,email:'generator@example.invalid'};
 const repo=createFirestoreWorkspace(db(associate),firestoreSdk,()=>account);
 let state=await repo.loadWorkspace(account,{workspaceId:owner});state.userId=associate;
 assert.equal(state.notifications[0].read,false);
 state.notifications[0].read=true;await repo.saveWorkspace(state);repo.close();
 const again=createFirestoreWorkspace(db(associate),firestoreSdk,()=>account);
 state=await again.loadWorkspace(account,{workspaceId:owner});assert.equal(state.notifications[0].read,true);again.close();
 assert.equal((await getDoc(ref(db(owner),'notificationReads','N1'))).exists(),false);
 });
