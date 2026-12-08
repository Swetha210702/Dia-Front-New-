// Owner-approved monthly prices (INR) and included output credits.
export const subscriptionPlans={Standard:{price:10000,credits:100},Plus:{price:20000,credits:400},Pro:{price:30000,credits:1000}};
export const creditPacks={10:{credits:10,price:499},50:{credits:50,price:5999}};
export const outputCreditCost=1;
export function creditPack(value){const p=creditPacks[String(value)];if(!p)throw Error('Choose the 10-credit or 50-credit pack.');return p;}
