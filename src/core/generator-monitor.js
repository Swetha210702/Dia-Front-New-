import {consumption} from './business.js';
export const generatorRoles=new Set(['dietPlanGenerator','salesAssociate']);
export function eligibleGenerators(s){return (s.teamMembers||[]).filter(m=>m.active&&(m.role==='owner'||generatorRoles.has(m.role)));}
export function clientProgress(s,clientId){
 const rows=(s.progress||[]).filter(p=>p.clientId===clientId).sort((a,b)=>String(a.date).localeCompare(String(b.date))||String(a.id).localeCompare(String(b.id)));
 const first=rows[0],last=rows.at(-1);
 return {last,checkins:rows.length,change:rows.length>1?Number(last.weight)-Number(first.weight):null};
}
export function generatorSummary(s,{actorId='',month=''}={}){
 const clients=(s.clients||[]).filter(c=>!actorId||c.assignedGeneratorId===actorId);
 const ids=new Set(clients.map(c=>c.id));
 const usage=consumption(s.usageEvents,{actorId,month});
 const generated=new Set(usage.records.filter(e=>e.status==='Completed'&&e.planId).map(e=>e.planId));
 const checkins=(s.progress||[]).filter(p=>ids.has(p.clientId)&&(!month||p.date.startsWith(month)));
 const latest=clients.map(c=>clientProgress(s,c.id).last).filter(Boolean);
 return {clients,active:clients.filter(c=>c.status==='Active').length,generated:generated.size,requests:usage.totals.requests,tokens:usage.totals.total,credits:usage.totals.credits,checkins:checkins.length,withProgress:latest.length,adherence:latest.length?Math.round(latest.reduce((sum,p)=>sum+Number(p.adherence),0)/latest.length):null};
}
export function assignGenerator(s,clientId,generatorId){
 if(s.role!=='owner')throw Error('Only the owner can assign clients.');
 const c=s.clients.find(c=>c.id===clientId);if(!c)throw Error('Client not found.');
 if(generatorId&&!eligibleGenerators(s).some(g=>g.id===generatorId))throw Error('Choose an active diet plan generator.');
 c.assignedGeneratorId=generatorId;
 return c;
}
