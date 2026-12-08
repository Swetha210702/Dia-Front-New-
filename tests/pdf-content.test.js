import test from 'node:test';
import assert from 'node:assert/strict';
import {JSDOM} from 'jsdom';
import {jsPDF,AcroFormTextField} from 'jspdf';
import {extractPdfContent,renderEditablePdf} from '../src/core/pdf-content.js';
test('all headings, table fields and empty cells survive image-free extraction',()=>{
 const dom=new JSDOM('<div class="sheet-body"><h1>Client details</h1><div data-image-slot="photo"><p>Image</p><button>Insert</button></div><table><tbody><tr><th>Client name</th><td>Maya Patel (dummy)</td></tr><tr><th>Gender</th><td></td></tr></tbody></table><h2>Meal schedule</h2><table><thead><tr><th>Time</th><th>Meal</th><th>kcal</th></tr></thead><tbody><tr><td>08:00</td><td>Breakfast</td><td>400</td></tr></tbody></table><p>Practitioner notes.</p></div>');
 const blocks=extractPdfContent(dom.window.document);assert.equal(blocks.filter(b=>b.type==='table').length,2);assert.deepEqual(blocks.find(b=>b.type==='table').headers,['Field','Value']);assert.deepEqual(blocks.find(b=>b.type==='table').rows[1],['Gender','']);assert.ok(!JSON.stringify(blocks).includes('Insert'));assert.ok(!blocks.some(b=>b.text==='Image'));
 const pdf=renderEditablePdf(new jsPDF(),blocks,{TextField:AcroFormTextField});const out=pdf.output();assert.match(out,/\/AcroForm/);assert.match(out,/\/FT \/Tx/);assert.ok(!out.includes('/Subtype /Image'));assert.ok(out.includes('Maya Patel'));dom.window.close();
});
test('long tables continue onto further pages without dropping ending fields',()=>{
 const pdf=renderEditablePdf(new jsPDF(),[{type:'table',title:'Complete meal schedule',headers:['Meal','Notes'],rows:Array.from({length:60},(_,i)=>['Meal '+i,'Example meal notes '.repeat(12)+' END-'+i])}],{TextField:AcroFormTextField});assert.ok(pdf.getNumberOfPages()>1);assert.ok(pdf.output().includes('END-59'));
});
