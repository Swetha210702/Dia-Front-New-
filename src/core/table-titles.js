// Migrate editable drafts without discarding, replacing or re-parsing their data cells.
export function addTableTitles(plan){
 let changed=false,number=0;
 const update=source=>{
  const doc=new DOMParser().parseFromString(source||'','text/html');
  for(const table of doc.querySelectorAll('table')){
   number++;
   const rows=[...table.rows];if(!rows.length)continue;
   const first=[...rows[0].cells],labels=first.map(c=>c.textContent.trim());
   let heading='';for(let previous=table.previousElementSibling;previous;previous=previous.previousElementSibling){if(/^H[1-6]$/.test(previous.tagName)){heading=previous.textContent.trim();break;}}
   heading ||= table.closest('[data-template-section],.library-page')?.querySelector('h1,h2')?.textContent.trim()||'';
   const combined=labels.join(' ').toLowerCase();
   const inferred=/duration.*energy|prepared on/.test(combined)?'Plan overview':/shopping group/.test(combined)?'Shopping list':/^focus\b/.test(combined)?'Practical meal notes':/\btime\b.*\bmeal/.test(combined)?'Daily meal schedule':/^client name|^client\b/.test(combined)?'Client details':heading||'Plan details';
   if(!table.caption){const caption=doc.createElement('caption');caption.className='report-table-title';caption.textContent=`Table ${number}: ${inferred}`;table.prepend(caption);changed=true;}
   if(!table.tHead){
    const head=doc.createElement('thead'),row=doc.createElement('tr');
    if(first.every(c=>c.tagName==='TH')){head.append(rows[0]);}
    else{for(let i=0;i<first.length;i++){const th=doc.createElement('th');th.textContent=first.length===2&&first[0].tagName==='TH'?['Field','Value'][i]:`Column ${i+1}`;row.append(th);}head.append(row);}
    table.insertBefore(head,table.tBodies[0]||null);changed=true;
   }
  }
  return doc.body.innerHTML;
 };
 if(Array.isArray(plan.documentPages)&&plan.documentPages.length){const pages=plan.documentPages.map(update);if(changed){plan.documentPages=pages;plan.documentHtml=pages.join('<div class="document-page-break"><br></div>');}}
 else if(plan.documentHtml){const html=update(plan.documentHtml);if(changed)plan.documentHtml=html;}
 return changed;
}
