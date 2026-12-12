const dayKey = (date = new Date()) => date.toISOString().slice(0, 10);
function whole(value, low, high) {
  if (!Number.isInteger(value) || value < low || value > high) throw Error('Invalid number.');
  return value;
}
function challenge(days, level, recentWins, maximum, adaptive = true) {
  whole(maximum, 1, 50000);
  if (!adaptive) return {goal: Math.min(3000, maximum), reason: 'Fixed difficulty', backup: false};
  let valid = days.slice(-7).filter(n => Number.isInteger(n) && n >= 0 && n <= 50000);
  let ignored = days.slice(-7).length - valid.length;
  if (valid.length >= 3) {
    const sorted = [...valid].sort((a,b) => a-b);
    const m = Math.floor(sorted.length/2);
    const median = sorted.length%2 ? sorted[m] : (sorted[m-1]+sorted[m])/2;
    const clean = valid.filter(n => n <= Math.max(1000, median*3));
    ignored += valid.length-clean.length;
    valid = clean;
  }
  if (valid.length < 3) return {goal: Math.min(1000,maximum),reason:'Not enough history. Backup goal.',backup:true};
  const increase = level >= 2 && recentWins.slice(-2).length === 2 && recentWins.slice(-2).every(Boolean) && ignored === 0;
  const goal = Math.min(maximum,Math.floor(valid.reduce((a,b)=>a+b,0)/valid.length*(increase?1.1:1)));
  return {goal,reason:goal===0?'Rest day. Skip if needed.':increase?'Recent average plus 10%, limited to your maximum.':'Recent average, limited to your maximum.',backup:false};
}
function reward(character, xp, item) {
  const experience = character.experience + xp;
  const level = 1 + Math.floor(experience/100);
  const inventory = [...character.inventory];
  if (item && !inventory.includes(item)) inventory.push(item);
  return {experience,level,strength:level,inventory};
}
function encounter(character, steps, used) {
  const cost = 500;
  if (steps-used < cost) throw Error('Walk 500 more steps for this encounter.');
  const enemy = 1 + (Math.floor(used/cost)%3);
  const won = character.strength >= enemy;
  return {cost,enemy,won,xp:won?30:10,item:won?'Trail badge':null};
}
module.exports = {dayKey,whole,challenge,reward,encounter};
