import { readFileSync } from 'node:fs';
import { before, after, beforeEach, test } from 'node:test';
import { initializeTestEnvironment, assertSucceeds, assertFails } from '@firebase/rules-unit-testing';
import { doc, setDoc, getDoc, updateDoc, deleteDoc, serverTimestamp } from 'firebase/firestore';

let env;
before(async () => {
  env = await initializeTestEnvironment({projectId: 'demo-stepquest', firestore: {rules: readFileSync('firestore.rules', 'utf8')}});
});
beforeEach(async () => env.clearFirestore());
after(async () => env.cleanup());
const character = (ownerId = 'player1') => ({ownerId, name: 'Walker', avatar: 'Walker', level: 1, experience: 0, strength: 1, inventory: [], createdAt: serverTimestamp(), updatedAt: serverTimestamp()});
const dbFor = (id) => env.authenticatedContext(id).firestore();

test('Owner creates, reads and edits a character', async () => {
  const ref = doc(dbFor('player1'), 'characters/player1');
  await assertSucceeds(setDoc(ref, character()));
  await assertSucceeds(getDoc(ref));
  await assertSucceeds(updateDoc(ref, {name: 'New name', avatar: 'Runner', updatedAt: serverTimestamp()}));
});

test('Other accounts cannot read or edit a character', async () => {
  await setDoc(doc(dbFor('player1'), 'characters/player1'), character());
  const ref = doc(dbFor('player2'), 'characters/player1');
  await assertFails(getDoc(ref));
  await assertFails(updateDoc(ref, {name: 'Stolen', updatedAt: serverTimestamp()}));
  await assertFails(setDoc(doc(dbFor('player2'), 'characters/player2'), character()));
});

test('Signed-out clients cannot read or write', async () => {
  const ref = doc(env.unauthenticatedContext().firestore(), 'characters/player1');
  await assertFails(getDoc(ref));
  await assertFails(setDoc(ref, character()));
});

test('Players cannot create stronger characters or change saved rewards', async () => {
  const ref = doc(dbFor('player1'), 'characters/player1');
  for (const changes of [{level: 2}, {experience: 100}, {strength: 8}, {inventory: ['sword']}]) {
    await assertFails(setDoc(ref, {...character(), ...changes}));
  }
  await setDoc(ref, character());
  for (const changes of [{level: 2}, {experience: 100}, {strength: 8}, {inventory: ['sword']}, {ownerId: 'player2'}, {extra: true}]) {
    await assertFails(updateDoc(ref, {...changes, updatedAt: serverTimestamp()}));
  }
  await assertFails(deleteDoc(ref));
});

test('Rules reject invalid names and avatars even without the form', async () => {
  const ref = doc(dbFor('player1'), 'characters/player1');
  for (const name of ['', '   ', '\t', 'one\ntwo', 'one\ttwo', 'a'.repeat(21)]) {
    await assertFails(setDoc(ref, {...character(), name}));
  }
  await assertFails(setDoc(ref, {...character(), avatar: 'Unknown'}));
  await assertSucceeds(setDoc(ref, {...character(), name: 'a'.repeat(20)}));
});

test('Player role is private and cannot be upgraded by the app', async () => {
  const ref = doc(dbFor('player1'), 'users/player1');
  await assertFails(setDoc(ref, {role: 'admin', createdAt: serverTimestamp()}));
  await assertSucceeds(setDoc(ref, {role: 'player', createdAt: serverTimestamp()}));
  await assertSucceeds(getDoc(ref));
  await assertFails(updateDoc(ref, {role: 'guild-owner'}));
  await assertFails(getDoc(doc(dbFor('player2'), 'users/player1')));
});

test('Unknown collections stay closed', async () => {
  await assertFails(setDoc(doc(dbFor('player1'), 'rewards/anything'), {experience: 999}));
});

test('Requests are owner-only, pending, and immutable',async()=>{
 const a=doc(dbFor('player1'),'users/player1/actions/check');
 await assertSucceeds(setDoc(a,{type:'battle',payload:{},status:'pending',createdAt:serverTimestamp()}));
 await assertFails(updateDoc(a,{status:'done',result:'Won'}));
 await assertFails(getDoc(doc(dbFor('player2'),'users/player1/actions/check')));
 await assertFails(setDoc(doc(dbFor('player1'),'users/player1/actions/fake'),{type:'battle',payload:{},status:'done',createdAt:serverTimestamp()}));
});
test('Daily totals and guild contributions cannot be written by clients',async()=>{
 await assertFails(setDoc(doc(dbFor('player1'),'users/player1/days/2026-12-11'),{steps:50000}));
 await assertFails(setDoc(doc(dbFor('player1'),'guilds/any/members/player1'),{contribution:50000}));
});
test('A server-added guild does not block normal profile edits',async()=>{
 await env.withSecurityRulesDisabled(async context=>setDoc(doc(context.firestore(),'characters/player1'),{...character(),guildId:'sample'}));
 const ref=doc(dbFor('player1'),'characters/player1');
 await assertSucceeds(updateDoc(ref,{name:'New name',updatedAt:serverTimestamp()}));
 await assertFails(updateDoc(ref,{guildId:'other',updatedAt:serverTimestamp()}));
 await assertFails(updateDoc(ref,{photoPath:'avatars/player2/profile.jpg',updatedAt:serverTimestamp()}));
});
