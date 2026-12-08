import test from 'node:test';import assert from 'node:assert/strict';import {JSDOM} from 'jsdom';
import {addTableTitles} from '../src/core/table-titles.js';import {cleanRichText} from '../src/core/rich-text.js';
test('existing website draft gets visible captions and column headers without losing data or blank fields',()=>{
 const dom=new JSDOM('');globalThis.DOMParser=dom.window.DOMParser;
 try{const p={name:'Example plan',documentPages:['<h1>Client details</h1><table><tbody><tr><th>Client name</th><td>Maya Patel</td></tr><tr><th>Gender</th><td></td></tr></tbody></table>','<h2>Meals</h2><table><thead><tr><th>Time</th><th>Meal</th></tr></thead><tbody><tr><td>8 AM</td><td>Breakfast</td></tr></tbody></table>']};
 assert.equal(addTableTitles(p),true);const a=new dom.window.DOMParser().parseFromString(p.documentPages[0],'text/html');assert.match(a.querySelector('caption').textContent,/Table 1: Client details/);assert.deepEqual([...a.querySelectorAll('thead th')].map(n=>n.textContent),['Field','Value']);assert.equal(a.querySelectorAll('tbody tr').length,2);assert.equal(a.querySelectorAll('tbody td')[1].textContent,'');
 assert.match(p.documentPages[1],/Table 2: Daily meal schedule/);assert.ok(cleanRichText(p.documentPages[0]).includes('<caption class="report-table-title">'));assert.equal(addTableTitles(p),false);
 }finally{delete globalThis.DOMParser;dom.window.close();}
});

test('corrected source draft reflects the PDF text and every field in website HTML, without images',async()=>{
 const {extractedSourceDraft}=await import('../src/core/extracted-plan.js');const p=extractedSourceDraft({id:'sample',style:{}});const dom=new JSDOM(p.documentHtml);
 assert.equal(dom.window.document.querySelectorAll('table').length,2);assert.equal(dom.window.document.querySelectorAll('caption').length,2);assert.equal(dom.window.document.querySelectorAll('img,[data-image-slot]').length,0);assert.ok(dom.window.document.body.textContent.includes('Maya Patel (dummy)'));assert.ok(dom.window.document.body.textContent.includes('74.6'));assert.equal(dom.window.document.querySelectorAll('thead th').length,8);assert.equal(p.meals.length,4);assert.equal(p.calories,1800);dom.window.close();
});
