import test from 'node:test';
import assert from 'node:assert/strict';
import {previewWorkspace} from '../src/core/preview-data.js';
import {generatorSummary,clientProgress,assignGenerator} from '../src/core/generator-monitor.js';
import {generatorMonitor,generatorDashboard} from '../src/modules/generator-view.js';
import {canOpenRoute} from '../src/core/access-policy.js';
test('owner monitors generator clients, actual attributed generations, consumption and client progress',()=>{
 const s=previewWorkspace(),one=generatorSummary(s,{actorId:'demo-associate-1'});
 assert.equal(one.clients.length,1);assert.equal(one.generated,1);assert.equal(one.tokens,6000);assert.equal(one.credits,3);assert.equal(one.checkins,2);
 assert.equal(clientProgress(s,'DEMO-1001').change,-.5);
 assert.equal(generatorSummary(s).generated,2);
 assert.equal(generatorSummary(s,{month:'2026-10'}).tokens,0);
 assert.ok(!generatorMonitor(s,{}).includes('Closed deals'));assert.ok(!generatorDashboard(s).includes('revenue'));
});
test('assignments can be reassigned or cleared only by the owner and do not filter shared clinical access',()=>{
 const s=previewWorkspace();assignGenerator(s,'DEMO-1001','demo-associate-2');
 assert.equal(generatorSummary(s,{actorId:'demo-associate-2'}).clients.length,2);
 assert.equal(s.clients.length,2);assignGenerator(s,'DEMO-1001','');
 assert.throws(()=>assignGenerator(s,'DEMO-1001','stranger'));
 s.role='dietPlanGenerator';assert.throws(()=>assignGenerator(s,'DEMO-1001','demo-associate-1'));
 for(const route of ['clients','create','diet-plans','progress','credits'])assert.equal(canOpenRoute(s.role,route),true);
 assert.equal(canOpenRoute(s.role,'generators'),false);
});
