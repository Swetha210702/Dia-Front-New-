import test from 'node:test';
import assert from 'node:assert/strict';
import {JSDOM} from 'jsdom';
import {cleanRichText} from '../src/core/rich-text.js';
import {enhanceTemplateImages} from '../src/modules/template-controls.js';
import {applyPlanTemplate} from '../src/core/diet-plan-template.js';
test('image slots preserve stable identity across saves and discard transient controls and scripts',()=>{
 const dom=new JSDOM('<!doctype html><body></body>',{url:'http://localhost:5184/'});globalThis.DOMParser=dom.window.DOMParser;globalThis.document=dom.window.document;globalThis.location=dom.window.location;
 try{
  const p=applyPlanTemplate({meals:[],style:{}},{name:'Example'});document.body.innerHTML=p.documentPages[0];enhanceTemplateImages(document);
  const slot=document.querySelector('[data-image-slot]');assert.equal(slot.querySelectorAll('button').length,3);
  const image=document.createElement('img');image.src='data:image/png;base64,iVBORw0KGgo=';image.setAttribute('onerror','alert(1)');slot.prepend(image);
  const clean=cleanRichText(document.body.innerHTML);assert.ok(clean.includes('data-image-slot="cover-hero"'));assert.ok(!clean.includes('onerror'));assert.ok(!clean.includes('data-template-controls'));assert.ok(!clean.includes('<button'));
  document.body.innerHTML=clean;enhanceTemplateImages(document);assert.equal(document.querySelectorAll('[data-image-slot] button').length,3);assert.ok(document.body.textContent.includes('Replace image'));
  const malicious=cleanRichText('<div data-image-slot="bad;code()"><script>alert(1)</script><img src="https://evil.example/x"></div>');assert.ok(!malicious.includes('data-image-slot'));assert.ok(!malicious.includes('script'));assert.ok(!malicious.includes('evil.example'));
 } finally {delete globalThis.DOMParser;delete globalThis.document;delete globalThis.location;dom.window.close();}
});
