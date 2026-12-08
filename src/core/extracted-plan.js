import content from './extracted-plan.json' with {type:'json'};
const esc=v=>String(v??'').replace(/[&<>"']/g,c=>({'&':'&amp;','<':'&lt;','>':'&gt;','"':'&quot;',"'":'&#39;'}[c]));
export function extractedSourceDraft(plan){
 const groups=[[],[],[]];let page=0;
 for(const b of content.blocks){
  if(b.type==='heading'&&b.text==='Important notes from our nutritionist')page=1;
  if(b.type==='heading'&&b.text==='Budget Shopping Advice')page=2;
  let html='';
  if(b.type==='heading')html=`<h${b.level}>${esc(b.text)}</h${b.level}>`;
  if(b.type==='text')html='<p>'+esc(b.text).replaceAll('\n','<br>')+'</p>';
  if(b.type==='table')html=`<table class="custom-table"><caption class="report-table-title">${esc(b.title)}</caption><thead><tr>${b.headers.map(h=>`<th>${esc(h)}</th>`).join('')}</tr></thead><tbody>${b.rows.map(row=>`<tr>${row.map(v=>`<td>${esc(v)}</td>`).join('')}</tr>`).join('')}</tbody></table>`;
  groups[page].push(html);
 }
 const pages=groups.map(g=>g.join(''));
 const meals=content.blocks.find(b=>b.type==='table'&&b.title.includes('Daily meal schedule')).rows.filter(r=>r[0]).map(r=>({time:r[0],name:r[1],food:r[2],portion:r[3],rationale:r[4],calories:Number(r[5])}));
 return {...plan,name:'Maya Patel - Editable diet plan',status:'Draft',meals,calories:meals.reduce((s,m)=>s+m.calories,0),documentPages:pages,documentHtml:pages.join('<div class="document-page-break"><br></div>'),documentManualBreaks:[false,true,true],style:{...plan.style,font:'Lato',size:12,headingSize:24,lineHeight:1.35,paragraphGap:9,margin:14,logoHeight:0,hideLogo:true,freeLayout:true,templateId:'extracted-text-v1',footerText:'Fictional demonstration - text and tables only'}};
}
