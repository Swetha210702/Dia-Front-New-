// Trusted generation worker only. Never expose this as a client-writable balance API.
const safeId=v=>typeof v==='string'&&/^[A-Za-z0-9_-]{1,128}$/.test(v);
export async function settleOutputCredit(db,{workspaceId,planId,status},timestamp){
 if(!safeId(workspaceId)||!safeId(planId)||!['Completed','Failed','Cancelled'].includes(status))throw Error('Invalid output settlement.');
 if(status!=='Completed')return {charged:0};
 const base=`workspaces/${workspaceId}`,ledger=db.doc(`${base}/creditLedger/output_${planId}`),balance=db.doc(`${base}/entitlements/current`),plan=db.doc(`${base}/plans/${planId}`);
 return db.runTransaction(async tx=>{
  const [settled,entitlement,output]=await Promise.all([tx.get(ledger),tx.get(balance),tx.get(plan)]);
  if(settled.exists)return {charged:0};
  if(!output.exists)throw Error('Persist the generated output before settlement.');
  const credits=entitlement.data()?.credits;
  if(!Number.isSafeInteger(credits)||credits<1)throw Error('Insufficient output credits.');
  tx.update(balance,{credits:credits-1,updatedAt:timestamp()});
  tx.create(ledger,{id:`output_${planId}`,workspaceId,schemaVersion:1,createdBy:'generation-service',createdAt:timestamp(),updatedAt:timestamp(),revision:1,active:true,payload:{id:`output_${planId}`,planId,amount:-1,delta:-1,description:'Completed diet plan output',date:new Date().toISOString().slice(0,10),policy:'one-credit-per-completed-output-v1'}});
  return {charged:1};
 });
}
