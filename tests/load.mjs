import assert from 'node:assert/strict';
import {randomBytes} from 'node:crypto';
import {readFile, writeFile} from 'node:fs/promises';
import {setTimeout as sleep} from 'node:timers/promises';

const app = await readFile('app.js','utf8');
const [ , production, publishable ] = app.match(/const URL_BASE='([^']+)', KEY='([^']+)'/);
const url = process.env.TEST_URL || production;
const key = process.env.TEST_KEY || publishable;
const email = process.env.LOAD_EMAIL, password = process.env.LOAD_PASSWORD;
assert(email && password, 'Set the dedicated test host credentials.');
const size = 500, roundMs = 270000;
const bank = JSON.parse(await readFile('questions.json','utf8'));
assert.equal(bank.length,20);
async function post(path, body, token) {
  const headers = {apikey:key,'Content-Type':'application/json'};
  if (token) headers.Authorization='Bearer '+token;
  const res = await fetch(url+path,{method:'POST',headers,body:JSON.stringify(body),signal:AbortSignal.timeout(12000)});
  if (!res.ok) throw Error('HTTP '+res.status);
  return res.json();
}
const login=()=>post('/auth/v1/token?grant_type=password',{email,password});
let token=(await login()).access_token;
let code;
const rpc=(op,p={},host=false)=>post('/rest/v1/rpc/ai_live',{op,p:{code,...p}},host?token:undefined);
({code}=await rpc('create',{title:'驗收 '+new Date().toISOString(),bank},true));
const stat={joins:0,votes:0,expected:0,requestErrors:0,confirmed:0,durationSeconds:0};
const times=[],sync=[],projection=[],opened=new Map(),revealed=new Map();
let stop=false;
const until=t=>sleep(Math.max(0,t-Date.now()));
const actors=Array.from({length:size},(_,i)=>({i,voter:randomBytes(32).toString('hex')}));
async function student({i,voter}) {
  await sleep(Math.random()*18000);
  try {await rpc('join',{voter,nickname:'星星'+String(i).padStart(4,'0')});stat.joins++;}
  catch {stat.requestErrors++;return;}
  const seen=new Set();
  while(!stop) {
    let interval=5200;
    try {
      const s=await rpc('state',{voter});
      const id=s.index+'/'+s.phase;
      if(s.open&&!s.answered&&!seen.has(id)){
        interval=3600;
        const start=Date.now();
        if(opened.has(id))sync.push(start-opened.get(id));
        const q=s.question;
        const answer=['open','wordcloud'].includes(q.type)?'學習':q.type==='multiple'?[0,1]:[i%q.options.length];
        const receipt=await rpc('vote',{index:s.index,phase:s.phase,voter,answer});
        assert.equal(receipt.ok,true);
        seen.add(id);stat.votes++;times.push(Date.now()-start);
      }
    }catch {stat.requestErrors++;}
    await sleep(interval+Math.random()*1700);
  }
}
async function screen(){
  const seen=new Set();
  while(!stop){
    try {
      const s=await rpc('screen'),id=s.index+'/'+s.phase;
      if(s.reveal&&s.counts&&revealed.has(id)&&!seen.has(id)){
        projection.push(Date.now()-revealed.get(id));seen.add(id);
      }
    }catch {stat.requestErrors++;}
    await sleep(1050+Math.random()*250);
  }
}
const workers=actors.map(student);
workers.push(screen());
await sleep(24000);
const started=Date.now();
try {
  for (const [i,q] of bank.entries()) {
    if(i===10)token=(await login()).access_token;
    const phases=q.type==='double'?2:1;
    for(let phase=1;phase<=phases;phase++){
      const id=i+'/'+phase, deadline=started+(i+(phase/phases))*roundMs;
      opened.set(id,Date.now());
      await rpc('control',{action:phase===1?'open':'second',index:i},true);
      stat.expected+=size;
      await until(deadline-12000);
      if(['wordcloud','open'].includes(q.type)){
        const host=await rpc('host',{},true);
        if(host.pending.length)await rpc('moderate',{id:host.pending[0].id,approval:'approved'},true);
      }
      revealed.set(id,Date.now());
      await rpc('control',{action:'reveal'},true);
      await until(deadline);
      console.log('Completed question',i+1,'round',phase,'votes',stat.votes);
    }
  }
  stat.confirmed=(await rpc('export',{},true)).length;
} finally {
  stat.durationSeconds=(Date.now()-started)/1000;
  stop=true;
  await Promise.allSettled(workers);
  await rpc('control',{action:'end'},true);
}
const quantile=(values,p)=>values.length?values.sort((a,b)=>a-b)[Math.ceil(values.length*p)-1]:null;
const success=Math.min(stat.votes,stat.confirmed)/stat.expected;
const result={environment:process.env.TEST_URL?'isolated':'hosted',students:size,...stat,success,
 voteP95ms:quantile(times,.95),studentSyncMaxMs:quantile(sync,1),screenUpdateMaxMs:quantile(projection,1),
 syncSamples:sync.length,screenSamples:projection.length,expectedScreens:revealed.size};
console.log(JSON.stringify(result,null,2));
await writeFile('load-result.json',JSON.stringify(result,null,2));
assert(stat.durationSeconds>=5399 && stat.joins===size && success>=.99 && times.length && result.voteP95ms<=2000
 && sync.length===stat.expected && result.studentSyncMaxMs<=10000
 && projection.length===revealed.size && result.screenUpdateMaxMs<=2000,'Acceptance targets missed');
