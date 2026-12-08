import test from 'node:test';
import assert from 'node:assert/strict';
import {JSDOM} from 'jsdom';
import {templates,applySelectedTemplate} from '../src/core/template-library.js';
import {LayoutHistory,layoutSnapshot,duplicateBlock,moveBlock} from '../src/core/editor-layout.js';
import {saveDocumentToPlan} from '../src/core/document-editor.js';
import {cleanRichText} from '../src/core/rich-text.js';
const plan={id:'sample',clientId:'client',cost:1,version:1,status:'Draft',style:{},meals:[{name:'Breakfast',food:'Example food',calories:300}]};
test('five prebuilt layouts and blank custom preserve records and credit cost',()=>{
 assert.equal(templates.length,6);const before=structuredClone(plan);
 for(const t of templates){const result=applySelectedTemplate(plan,{name:'<Example>'},t.id);assert.equal(result.documentPages.length,t.pages);assert.equal(result.cost,1);assert.deepEqual(result.meals,plan.meals);assert.equal(result.style.templateId,t.id);assert.ok(!result.documentPages.join('').includes('<Example>'));}
 assert.deepEqual(plan,before);assert.throws(()=>applySelectedTemplate(plan,{},'bad'));
 assert.ok(applySelectedTemplate(plan,{},'custom-v1').documentHtml.includes('<p><br></p>'));
});
test('layout undo and redo restore content and styling without changing credit metadata',()=>{
 const h=new LayoutHistory(),a=layoutSnapshot({...plan,documentPages:['first']}),b=layoutSnapshot({...plan,documentPages:['second'],style:{colour:'#333'}});
 h.record(a);assert.deepEqual(h.undo(b),a);assert.deepEqual(h.redo(a),b);assert.ok(!('cost' in a));
 for(let i=0;i<30;i++)h.record({documentPages:[String(i)]});assert.equal(h.past.length,24);
});
test('element duplication and movement retain unique image boxes and discard selection controls',()=>{
 const dom=new JSDOM('<div class="library-page" data-library-page="clinical-v1-0"><p>First</p><div data-image-slot="original" data-editor-selected="true"><p>Image</p><div data-template-controls><button>Delete</button></div></div></div>');globalThis.DOMParser=dom.window.DOMParser;
 try {const root=dom.window.document.querySelector('.library-page'),slot=root.lastElementChild,copy=duplicateBlock(slot);root.append(copy);assert.notEqual(copy.dataset.imageSlot,slot.dataset.imageSlot);assert.equal(copy.querySelector('button'),null);assert.ok(moveBlock(copy,'up'));assert.equal(root.children[1],copy);assert.ok(moveBlock(copy,'down'));const clean=cleanRichText(root.outerHTML);assert.ok(clean.includes('data-library-page'));assert.ok(!clean.includes('data-editor-selected'));}finally{delete globalThis.DOMParser;dom.window.close();}
});
test('saving free-layout documents preserves underlying meal data',()=>{
 const dom=new JSDOM('<article><h1>Custom document</h1><p>Notes</p></article>');globalThis.DOMParser=dom.window.DOMParser;
 try {const copy=structuredClone(plan);saveDocumentToPlan(dom.window.document.querySelector('article'),copy);assert.deepEqual(copy.meals,plan.meals);assert.ok(copy.documentHtml.includes('Notes'));}finally{delete globalThis.DOMParser;dom.window.close();}
});

test('image elements are added on the current/first page, can be resized and moved with the logo',async()=>{
 const {editDocumentBlock,clearDocumentSelection,selectedDocumentBlock,applyElementLayout,moveHeaderLogo,beginDocumentDrag,dropDocumentBlock,enhanceMovableLogos}=await import('../src/modules/editor-toolkit.js');
 const dom=new JSDOM('<button class="sheet-logo-button"><img src="http://localhost/public/assets/dietograms-logo.png" alt="Practice"></button><div class="sheet-body"><p>Start</p></div><div class="sheet-body"><p>Last page</p></div>',{url:'http://localhost/'});
 globalThis.document=dom.window.document;globalThis.window=dom.window;globalThis.DOMParser=dom.window.DOMParser;globalThis.location=dom.window.location;
 try{
  clearDocumentSelection();const added=editDocumentBlock('editor-add-image');assert.equal(added.closest('.sheet-body'),document.querySelector('.sheet-body'));assert.equal(selectedDocumentBlock(),added);
  added.insertAdjacentHTML('afterbegin','<img src="data:image/png;base64,aGVsbG8=">');applyElementLayout(added,{width:40,height:180,align:'right',fit:'contain'});
  const clean=cleanRichText(added.outerHTML);assert.ok(clean.includes('width: 40%'));assert.ok(clean.includes('height: 180px'));assert.ok(clean.includes('object-fit: contain'));assert.throws(()=>applyElementLayout(added,{width:101}));
  const logo=moveHeaderLogo();assert.ok(logo.querySelector('img'));applyElementLayout(logo,{width:25,align:'center'});assert.equal(logo.style.marginLeft,'auto');
  enhanceMovableLogos(document,{style:{hideLogo:true}});assert.equal(document.querySelector('.sheet-logo-button').hidden,true);
  const handle=document.createElement('button');handle.dataset.documentDragHandle='true';document.body.append(handle);const transfer={setData(){},effectAllowed:''};beginDocumentDrag({target:handle,dataTransfer:transfer});
  const last=document.querySelectorAll('.sheet-body')[1];const result=dropDocumentBlock({target:last,clientY:0});assert.equal(result.node,logo);assert.equal(logo.parentElement,last);
 }finally{clearDocumentSelection();for(const key of ['document','window','DOMParser','location'])delete globalThis[key];dom.window.close();}
});

test('nested JSON renders readable meal items and distinct layouts without mutating source',async()=>{
 const {planContent}=await import('../src/core/plan-content.js');
 const input={...structuredClone(plan),meals:[],generatedOutput:{days:[{day:'Monday',meals:[{type:'Breakfast',items:[{name:'Oats',quantity:'50 g'},{name:'Yoghurt',quantity:'100 g'}],serving:'1 bowl',kcal:350,macros:{protein:20,carbs:45,fat:9}}]}],sections:{shopping:['Oats','Yoghurt'],training:'Training context',followUp:'Review next week'}}};
 const before=structuredClone(input),content=planContent(input,{name:'Bound client'});assert.equal(content.meals[0].protein,'20');assert.equal(content.client.name,'Bound client');assert.ok(content.meals[0].food.includes('Oats · 50 g'));assert.ok(!content.meals[0].food.includes('[object Object]'));
 const weekly=applySelectedTemplate(input,{},'weekly-v1');assert.equal(weekly.style.orientation,'Landscape');assert.ok(weekly.documentHtml.includes('Monday'));assert.ok(weekly.documentHtml.includes('Oats'));
 const wellness=applySelectedTemplate(input,{},'wellness-v1');assert.ok(wellness.documentHtml.includes('Small habits'));assert.ok(!wellness.documentHtml.includes('Fuelling timeline'));
 const performance=applySelectedTemplate(input,{},'performance-v1');assert.ok(performance.documentHtml.includes('Protein'));assert.ok(performance.documentHtml.includes('Training context'));
 assert.deepEqual(input,before);
});

test('long nested template tables paginate by rows without losing or reordering meal content',async()=>{
 const {renderPages,paginateDocument,capturePages}=await import('../src/core/paged-editor.js');
 const rows=Array.from({length:35},(_,i)=>`<tr><td>Meal-${i}</td><td>${'Detailed example portion description. '.repeat(12)}</td></tr>`).join('');
 const p={style:{font:'Lato',size:12,margin:15},documentPages:[`<div class="library-page"><h1>Meal guide</h1><table><thead><tr><th>Meal</th><th>Portion</th></tr></thead><tbody>${rows}</tbody></table></div>`],documentManualBreaks:[false],meals:[],status:'Draft',version:1};
 const dom=new JSDOM('<div class="document-canvas"></div>',{url:'http://localhost/'});globalThis.document=dom.window.document;globalThis.window=dom.window;globalThis.DOMParser=dom.window.DOMParser;globalThis.NodeFilter=dom.window.NodeFilter;globalThis.location=dom.window.location;
 const height=node=>{if(node.nodeType===3)return node.textContent.trim()?20:0;if(node.tagName==='TABLE')return [...node.rows].reduce((n,row)=>n+Math.max(...[...row.cells].map(c=>Math.ceil(c.textContent.length/40)*12+14)),0);if(node.children.length)return [...node.childNodes].reduce((n,c)=>n+height(c),0);return node.textContent.trim()?25:0;};
 Object.defineProperty(dom.window.HTMLElement.prototype,'clientHeight',{get(){return 500;}});Object.defineProperty(dom.window.HTMLElement.prototype,'clientWidth',{get(){return 850;}});Object.defineProperty(dom.window.HTMLElement.prototype,'scrollHeight',{get(){return height(this);}});
 try{
  document.querySelector('.document-canvas').innerHTML=renderPages(p,'');paginateDocument(p);capturePages(p);
  assert.ok(p.documentPages.length>1);assert.ok([...document.querySelectorAll('.sheet-body')].every(b=>b.scrollHeight<=502));
  const names=[...document.querySelectorAll('tbody tr')].map(row=>row.cells[0].textContent);assert.deepEqual(names,Array.from({length:35},(_,i)=>'Meal-'+i));
 }finally{for(const key of ['document','window','DOMParser','NodeFilter','location'])delete globalThis[key];dom.window.close();}
});

test('Word-compatible export removes hidden header logos after moving them into the document',async()=>{
 const {printableDocument}=await import('../src/core/document-editor.js');const dom=new JSDOM('');globalThis.DOMParser=dom.window.DOMParser;
 try{const result=printableDocument('<button class="sheet-logo-button" hidden><img src="header.png"></button><p><img src="body.png"></p>');assert.ok(!result.includes('header.png'));assert.ok(result.includes('body.png'));}finally{delete globalThis.DOMParser;dom.window.close();}
});
