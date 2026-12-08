import test from 'node:test';
import assert from 'node:assert/strict';
import {previewWorkspace} from '../src/core/preview-data.js';
import {validateIntake} from '../src/core/intake.js';
import {demoAssessment,completeClientDemo,DemoAccounts,isInteractiveDemo} from '../src/core/client-demo.js';
import {createDemoWebsite} from '../src/modules/demo-website.js';
const fixture=()=>{const s=previewWorkspace();s.tier='Standard';s.credits=100;return s;};
test('prefilled fictional assessment validates and completed booklet contains all sections',()=>{
 const s=fixture(),input=demoAssessment(s.clients[0]);assert.deepEqual(validateIntake(input),{});
 const p=completeClientDemo(s,{clientId:s.clients[0].id,id:'demo-test',date:'2026-11-27T12:00:00Z',assessment:{...input,clientName:'Fictional presentation client'}});
 assert.equal(p.documentPages.length,2);assert.equal(s.credits,99);assert.equal(s.usageEvents.at(-1).credits,1);assert.equal(p.meals.length,5);
 const text=p.documentPages.join('');for(const value of ['Fictional presentation client','Breakfast','Preparation','Shopping','DEMONSTRATION','not an assessment'])assert.ok(text.toLowerCase().includes(value.toLowerCase())||p.instructions.includes(value),value);
 assert.ok(!text.includes('Generated guidance will appear here'));assert.equal(p.meals.reduce((n,m)=>n+m.calories,0),p.calories);
 assert.equal(completeClientDemo(s,{clientId:s.clients[0].id,id:'demo-test',date:'later'}),p);assert.equal(s.credits,99);
 assert.throws(()=>completeClientDemo({...s,preview:false},{clientId:s.clients[0].id,id:'no',date:'now'}));
});
test('owner creates a fictional employee, authenticates it locally, and employee cannot create others',()=>{
 const accounts=new DemoAccounts(),owner=accounts.login('owner@demo.invalid','DemoOwner123!');
 accounts.create(owner,{name:'Demo employee',email:'new@demo.invalid',password:'DemoOnly123!'});
 const employee=accounts.login('new@demo.invalid','DemoOnly123!');assert.equal(employee.role,'dietPlanGenerator');assert.ok(!('password'in employee));
 assert.throws(()=>accounts.create(employee,{name:'Other',email:'other@demo.invalid',password:'demo-pass'}));assert.throws(()=>accounts.login('new@demo.invalid','wrong'));
 assert.throws(()=>accounts.create(owner,{name:'Real',email:'person@gmail.com',password:'DoNotUse123!'}));
});
test('simulated stages finish once, auto-open the template, and cancellation uses no credits',()=>{
 const s=fixture(),ui={},queue=[],opened=[];let route='';const controller=createDemoWebsite({state:s,ui,render(){},go(r){route=r;},openPlan(id){opened.push(id);},toast(){},schedule(fn){queue.push(fn);return fn;},cancel(fn){const i=queue.indexOf(fn);if(i>=0)queue.splice(i,1);}});
 controller.initialize();controller.start(ui.createDraft,s.clients[0].id);assert.equal(route,'create');assert.equal(s.credits,100);assert.equal(ui.demoRun.phase,0);assert.match(controller.progressView(),/SIMULATED GENERATION/);
 while(queue.length)queue.shift()();assert.equal(ui.demoRun.status,'Completed');assert.equal(opened.length,1);assert.equal(s.credits,99);assert.equal(s.plans.at(-1).documentPages.length,2);
 controller.start(ui.createDraft,s.clients[0].id);controller.action('demo-cancel-generation');assert.equal(queue.length,0);assert.equal(s.credits,99);
 controller.start(ui.createDraft,s.clients[0].id);controller.action('demo-signout');assert.equal(queue.length,0);assert.equal(ui.demoSignedIn,false);assert.equal(s.credits,99);
});

test('demo write gate requires explicit demo mode and a signed-in fake identity',()=>{
 const s=fixture(),ui={demoMode:true,demoSignedIn:true};assert.equal(isInteractiveDemo(s,ui),true);
 for(const [state,view] of [[{...s,preview:false},ui],[s,{...ui,demoMode:false}],[s,{...ui,demoSignedIn:false}],[{...s,role:'unknown'},ui]])assert.equal(isInteractiveDemo(state,view),false);
});
