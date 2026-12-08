// Presentation contract: never change the underlying generated or clinical record.
export const contentText=value=>{
 if(value==null)return '';
 if(Array.isArray(value))return value.map(contentText).filter(Boolean).join('\n');
 if(typeof value==='object'&&(value.name||value.food))return [value.name||value.food,value.quantity||value.portion||value.serving,value.description].filter(Boolean).map(contentText).join(' · ');
 if(typeof value==='object')return Object.entries(value).filter(([,v])=>v!=null&&v!=='').map(([k,v])=>`${k.replace(/([a-z])([A-Z])/g,'$1 $2')}: ${contentText(v)}`).join('\n');
 return String(value);
};
export function planContent(plan={},client={}){
 const source=plan.generatedOutput||plan.output||plan;
 const sections={...(source.sections||{}),...(source.outputSections||{}),...(plan.outputSections||{})};
 const raw=Array.isArray(source.meals)?source.meals:Array.isArray(plan.meals)?plan.meals:[];
 const days=Array.isArray(source.days)?source.days:Array.isArray(source.mealPlan)?source.mealPlan:[];
 const flat=raw.length?raw:days.flatMap((d,i)=>(d.meals||[]).map(m=>({...m,day:m.day||d.day||d.name||`Day ${i+1}`})));
 const meals=flat.map((m,i)=>({day:contentText(m.day||m.date||''),time:contentText(m.time||''),name:contentText(m.name||m.meal||m.type||`Meal ${i+1}`),food:contentText(m.food||m.description||m.items||''),portion:contentText(m.portion||m.serving||''),notes:contentText(m.rationale||m.why||m.notes||''),rationale:contentText(m.rationale||m.why||m.notes||''),calories:contentText(m.calories??m.kcal??'—'),protein:contentText(m.protein??m.macros?.protein??'—'),carbs:contentText(m.carbs??m.macros?.carbs??'—'),fat:contentText(m.fat??m.macros?.fat??'—')}));
 const aliases={summary:['summary','nutritionistNotes'],shopping:['shopping','shoppingList'],preparation:['mealPreparation','preparation'],goals:['goals','personalisedNotes'],lifestyle:['lifestyle','habits'],progress:['progress','followUp'],training:['training','lifestyle'],recovery:['recovery','nutritionistNotes']};
 const text={};for(const [key,keys] of Object.entries(aliases))text[key]=contentText(keys.map(k=>sections[k]??source[k]).find(v=>v!=null)??(key==='summary'?plan.instructions:''));
 return {client:{...source.client,...client},meals,text,sections:Object.fromEntries(Object.entries(sections).map(([k,v])=>[k,contentText(v)])),calories:source.calories??plan.calories??'—',start:plan.start||source.startDate||plan.created||'—'};
}
