import {extractPdfContent,renderEditablePdf} from '../core/pdf-content.js';
// Export structured text and AcroForm fields, not screenshots of pages.
export async function createPlanPdf(root=document){
 const blocks=extractPdfContent(root);if(!blocks.length)throw Error('Open a plan with text or tables before preparing its PDF.');
 const {jsPDF,AcroFormTextField}=await import('jspdf');
 const pdf=new jsPDF({unit:'mm',format:'a4',orientation:'portrait'});
 renderEditablePdf(pdf,blocks,{TextField:AcroFormTextField,title:root.querySelector('.sheet-body h1')?.textContent||'Dietograms plan'});
 return pdf.output('blob');
}
export async function downloadPlanPdf(name){const blob=await createPlanPdf();const url=URL.createObjectURL(blob);const a=document.createElement('a');a.href=url;a.download=String(name||'Dietograms plan').replace(/[\/:*?"<>|]/g,'-')+'.pdf';a.click();setTimeout(()=>URL.revokeObjectURL(url),30000);return blob;}
