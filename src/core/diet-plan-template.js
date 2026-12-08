import template from './diet-plan-template.json' with {type:'json'};
const esc=v=>String(v??'').replace(/[&<>"']/g,c=>({'&':'&amp;','<':'&lt;','>':'&gt;','"':'&quot;',"'":'&#39;'}[c]));
export {template};
const paragraphs=value=>(Array.isArray(value)?value:[value]).filter(Boolean).map(v=>`<p>${esc(v)}</p>`).join('');
export function imageSlot(id){return `<div class="template-image-slot" data-image-slot="${esc(id)}" contenteditable="false" style="min-height:150px;border:1px dashed #8bad58;padding:12px;background-color:#f7faef"><p>Image</p></div>`;}
export function templatePages(plan,client={},sections={}){
 let mealPage=0;const meals=Array.isArray(plan.meals)?plan.meals:[],perPage=Math.max(1,Math.ceil(meals.length/5));
 return template.pages.map(page=>{
  let body='';
  if(page.kind==='cover')body=`<p class="report-kicker">DIETOGRAMS</p><h1>${esc(page.title)}</h1><p>${esc(client.name||'Client name')}</p>${imageSlot(page.imageSlots[0])}`;
  else if(page.kind==='contents')body=`<h1>${esc(page.title)}</h1><ol>${template.pages.slice(11,18).map(p=>`<li>${esc(p.title)}</li>`).join('')}</ol>${imageSlot(page.imageSlots[0])}`;
  else if(page.kind==='client')body=`${imageSlot(page.imageSlots[0])}<h1>Client details</h1><table class="custom-table"><tbody>${[['Client name',client.name],['Age',client.age],['Gender',client.gender],['Height (cm)',client.height],['Weight (kg)',client.weight]].map(([k,v])=>`<tr><th>${esc(k)}</th><td style="background-color:#afe04d">${esc(v||'—')}</td></tr>`).join('')}</tbody></table><p>Here’s your customised diet plan.</p>`;
  else if(page.kind==='meals'){const rows=meals.slice(mealPage*perPage,++mealPage*perPage);body=`<h1>${esc(page.title)}</h1><table class="report-table" data-table-id="${page.id}"><colgroup><col style="width:12%"><col style="width:36%"><col style="width:40%"><col style="width:12%"></colgroup><thead><tr>${template.mealColumns.map(c=>`<th>${c}</th>`).join('')}</tr></thead><tbody>${(rows.length?rows:[{}]).map(m=>`<tr><td>${esc(m.time||'—')}</td><td><strong>${esc(m.name||m.meal||'Meal')}</strong><p>${esc(m.food||m.description||m.items||'')}</p><p>${esc(m.portion||'')}</p></td><td>${esc(m.rationale||m.why||'')}</td><td>${esc(m.calories??'—')}</td></tr>`).join('')}</tbody></table>`;}
  else if(page.kind==='thanks')body='<h1>Thank You</h1><p>Your personalised diet plan.</p><p>dietograms</p>';
  else {const text=sections[page.kind]||(page.kind==='welcome'?'Welcome to Dietograms. Your personalised plan brings your meal schedule, nutrition notes and practical guidance together. Review it with your practitioner.':page.kind==='nutritionistNotes'?plan.instructions:page.kind==='closing'?'Your practitioner can add contact details and feedback information here.':'');body=`<h1>${esc(page.title)}</h1><div class="template-columns"><div class="template-copy">${paragraphs(text)||'<p>Generated guidance will appear here for practitioner review.</p>'}</div><div class="template-images">${page.imageSlots.map(imageSlot).join('')}</div></div>`;}
  return `<div class="template-page" data-template-section="${page.id}">${body}</div>`;
 });
}
export function applyPlanTemplate(plan,client={},sections={}){return {...plan,documentPages:templatePages(plan,client,sections),documentManualBreaks:template.pages.map((_,i)=>i>0),style:{...plan.style,font:'Lato',size:12,colour:template.accent,textColour:'#303039',pageSize:'A4',orientation:'Portrait',margin:12,logoHeight:32,logoAlign:'right',repeatLogo:true}};}
