const path=require('path'); const {chromium}=require('/tmp/node_modules/playwright-core');
const out=(n)=>'/home/user/loopler-html/test/'+n;
(async()=>{
 const b=await chromium.launch({args:['--no-sandbox']});
 const p=await b.newPage({viewport:{width:1440,height:900}});
 const errs=[]; p.on('pageerror',e=>errs.push(e.message));
 await p.goto('file://'+path.join(__dirname,'..','..','TheLoopler.html'));
 await p.evaluate(()=>{localStorage.clear();localStorage.setItem('loopler_legacy','300');});
 await p.reload(); await p.waitForTimeout(400);
 await p.click('#ovSheet .btn.primary'); await p.waitForTimeout(500);
 await p.screenshot({path:out('v7-blind.png')});
 await p.click('#btnPlayBlind'); await p.click('#btnAuto'); await p.click('.speedbtns button[data-spd="4"]');
 // jugar el ante 1 completo
 for (let i=0;i<12;i++){
   await p.waitForFunction(()=>!document.getElementById('overlay').classList.contains('hidden'),null,{timeout:120000});
   await p.waitForTimeout(450);
   const txt = await p.evaluate(()=>document.querySelector('#ovSheet').textContent);
   if (/Jefe derrotado/.test(txt)) { await p.screenshot({path:out('v7-shop-boss.png')}); }
   if (/Fin de la run/.test(txt)) { break; }
   await p.evaluate(()=>{const d=document.querySelector('#ovSheet [data-card]:not(.dis)'); if(d) d.click();});
   await p.waitForTimeout(100);
   await p.evaluate(()=>{const r=document.querySelector('#ovSheet [data-br="charm"]'); if(r) r.click();});
   await p.waitForTimeout(100);
   await p.click('#btnGo'); await p.waitForTimeout(400);
   const boss = await p.evaluate(()=>!document.querySelector('#btnSkipBlind'));
   if (boss) { await p.screenshot({path:out('v7-blind-boss.png')}); }
   await p.click('#btnPlayBlind');
   await p.waitForTimeout(boss?2200:300);
   if (boss) await p.screenshot({path:out('v7-boss-run.png')});
 }
 console.log('errores:',errs.length?errs.slice(0,3):'ninguno');
 await b.close();
})();
