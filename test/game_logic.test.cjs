const {test}=require('node:test');
const assert=require('node:assert/strict');
const {dayKey,challenge,reward,encounter}=require('../functions/game');
test('UTC date rolls over independently of local timezone',()=>{
 assert.equal(dayKey(new Date('2026-12-11T23:59:59Z')),'2026-12-11');
 assert.equal(dayKey(new Date('2026-12-12T00:00:00Z')),'2026-12-12');
});
test('Missing activity uses backup while measured zero allows rest',()=>{
 assert.equal(challenge([null,null,null],1,[],3000).goal,1000);
 assert.equal(challenge([0,0,0],1,[],3000).goal,0);
});
test('Challenge limits and anomaly guard prevent sudden increases',()=>{
 assert.equal(challenge([1000,1000,1000,40000],2,[true,true],3000).goal,1000);
 assert.equal(challenge([1000,1000,1000],2,[true,true],1050).goal,1050);
 assert.equal(challenge([],1,[],200,false).goal,200);
 assert.throws(()=>challenge([],1,[],0));
});
test('Encounter uses stored strength and a 500 step boundary',()=>{
 const c={strength:1};
 assert.throws(()=>encounter(c,499,0));
 assert.equal(encounter(c,500,0).won,true);
 assert.equal(encounter(c,1000,500).won,false);
 assert.throws(()=>encounter(c,1000,1000));
});
test('Progression crosses 100 XP and inventory does not duplicate badges',()=>{
 assert.deepEqual(reward({experience:80,inventory:['Quest badge']},50,'Quest badge'),{experience:130,level:2,strength:2,inventory:['Quest badge']});
});
