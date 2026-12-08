// Canonical text/table extraction; never rasterize document data for editable exports.
export function extractPdfContent(root){
 const blocks=[];let heading='Diet plan',tableNumber=0;
 const text=node=>(node.textContent||'').replace(/\u00a0/g,' ').replace(/[ \t]+/g,' ').trim();
 function walk(node){
  if(node.nodeType===3){const value=text(node);if(value)blocks.push({type:'text',text:value});return;}
  if(node.nodeType!==1)return;
  if(node.matches('[data-image-slot],[data-template-controls],img,svg,script,style,.sheet-header,.sheet-footer,.sheet-page-label,.report-logo,.report-footer'))return;
  if(/^H[1-6]$/.test(node.tagName)){heading=text(node);if(heading)blocks.push({type:'heading',text:heading,level:Number(node.tagName[1])});return;}
  if(node.tagName==='TABLE'){
   const rows=[...node.rows].map(row=>[...row.cells].map(cell=>text(cell)));
   if(!rows.length)return;const first=node.rows[0],header=!!node.tHead||[...first.cells].every(c=>c.tagName==='TH');
   const headers=header?rows.shift():rows[0].map((_,i)=>rows[0].length===2?['Field','Value'][i]:'Column '+(i+1));
   const title=node.querySelector('caption')?.textContent?.trim()||node.getAttribute('aria-label')||`${heading} - Table ${++tableNumber}`;
   blocks.push({type:'table',title,headers,rows});return;
  }
  if(['P','BLOCKQUOTE','LI'].includes(node.tagName)){
   const copy=node.cloneNode(true);copy.querySelectorAll('[data-template-controls],img,svg').forEach(n=>n.remove());
   copy.querySelectorAll('br').forEach(n=>n.replaceWith('\n'));const value=text(copy);if(value)blocks.push({type:'text',text:value});return;
  }
  if(node.tagName==='HR'){blocks.push({type:'rule'});return;}
  for(const child of node.childNodes)walk(child);
 }
 const bodies=[...root.querySelectorAll('.sheet-body')];for(const body of bodies.length?bodies:[root])for(const node of body.childNodes)walk(node);
 return blocks;
}
export const pdfText=value=>String(value??'').replace(/[\u2018\u2019]/g,"'").replace(/[\u201c\u201d]/g,'"').replace(/[\u2010-\u2015]/g,'-').replace(/\u2022/g,'-').replace(/\u2610/g,'[ ]');
export function renderEditablePdf(pdf,blocks,{title='Diet plan',TextField}={}){
 const margin=15,pageWidth=pdf.internal.pageSize.getWidth(),pageHeight=pdf.internal.pageSize.getHeight(),width=pageWidth-2*margin,bottom=pageHeight-18;
 let y=margin,fieldNumber=0;
 const next=()=>{pdf.addPage();y=margin;};
 const ensure=h=>{if(y+h>bottom)next();};
 pdf.setFont('helvetica');pdf.setFontSize(10);
 const lines=(v,w)=>pdf.splitTextToSize(pdfText(v),Math.max(8,w));
 function field(value,x,top,w,h,label){
  const string=pdfText(value);pdf.setTextColor(35,45,40);pdf.setFont('helvetica','normal');pdf.setFontSize(9);
  // Visible document text remains available to ordinary PDF text parsers.
  pdf.text(lines(string,w-4),x+2,top+4.5,{renderingMode:'invisible'});
  if(TextField){const f=new TextField();f.fieldName=`field_${++fieldNumber}_${label.replace(/[^a-z0-9]+/gi,'_').slice(0,45)}`;f.Rect=[x,top,w,h];f.value=string;f.defaultValue=string;f.multiline=true;f.readOnly=false;f.fontName='Helvetica';f.fontSize=9;f.maxFontSize=9;f.color='#232d28';f.backgroundColor='#ffffff';f.borderColor='#d1d9d3';f.showWhenPrinted=true;pdf.addField(f);}
 }
 for(const block of blocks){
  if(block.type==='heading'){pdf.setFontSize(block.level===1?18:13);const rows=lines(block.text,width);ensure(rows.length*6+26);pdf.setTextColor(25,78,57);pdf.text(rows,margin,y+6);y+=rows.length*6+9;pdf.setFontSize(9);continue;}
  if(block.type==='rule'){ensure(6);pdf.setDrawColor(210,220,214);pdf.line(margin,y,margin+width,y);y+=6;continue;}
  if(block.type==='text'){
   pdf.setFontSize(9);const wrapped=lines(block.text,width-4);for(let start=0;start<wrapped.length;){ensure(16);const count=Math.max(1,Math.min(wrapped.length-start,Math.floor((bottom-y-5)/4.4)));const part=wrapped.slice(start,start+count),h=Math.max(12,part.length*4.4+5);field(start===0&&count===wrapped.length?block.text:part.join('\n'),margin,y,width,h,'paragraph');y+=h+5;start+=count;}continue;
  }
  if(block.type==='table'){
   pdf.setFontSize(12);ensure(26);pdf.setTextColor(25,78,57);pdf.text(pdfText(block.title),margin,y+5);y+=10;
   const n=Math.max(1,block.headers.length),weights=block.headers.map(h=>/^(food|food.*portion|meal.*portion)$/i.test(h)?3:/why|notes|portion/i.test(h)?1.6:/cal|kcal/i.test(h)?.75:1.2),total=weights.reduce((a,b)=>a+b,0),cols=weights.map(w=>width*w/total),xs=cols.map((_,i)=>margin+cols.slice(0,i).reduce((a,b)=>a+b,0));
   const header=()=>{pdf.setFont('helvetica','bold');pdf.setFontSize(9);const h=Math.max(12,...block.headers.map((v,i)=>lines(v,cols[i]-4).length*4.4+5));ensure(h+12);pdf.setFillColor(237,243,239);pdf.rect(margin,y,width,h,'F');pdf.setTextColor(0,0,0);block.headers.forEach((v,i)=>pdf.text(lines(v,cols[i]-4),xs[i]+2,y+4.5));y+=h;};header();
   for(const row of block.rows){
    const wrapped=Array.from({length:n},(_,i)=>lines(row[i]??'',cols[i]-4));const length=Math.max(1,...wrapped.map(v=>v.length));let offset=0;
    while(offset<length){if(y+13>bottom){next();pdf.setFontSize(10);pdf.text(pdfText(block.title)+' (continued)',margin,y+5);y+=10;header();}
     const count=Math.max(1,Math.min(length-offset,Math.floor((bottom-y-5)/4.4))),h=Math.max(12,count*4.4+5);
     for(let i=0;i<n;i++){pdf.setDrawColor(210,220,214);pdf.rect(xs[i],y,cols[i],h);field(offset===0&&count===length?(row[i]??''):wrapped[i].slice(offset,offset+count).join('\n'),xs[i],y,cols[i],h,block.title+'_'+block.headers[i]);}
     y+=h;offset+=count;
    }
   }y+=9;
  }
 }
 const pages=pdf.getNumberOfPages();for(let i=1;i<=pages;i++){pdf.setPage(i);pdf.setTextColor(100,110,104);pdf.setFontSize(8);pdf.text('Text and tables - editable fields | '+i+' / '+pages,margin,pageHeight-8);}
 pdf.setProperties({title:pdfText(title),subject:'Editable text and tables; fields are also available through the PDF AcroForm.'});return pdf;
}
