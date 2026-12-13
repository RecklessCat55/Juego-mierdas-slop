const path=require('path'); const {chromium}=require('/tmp/node_modules/playwright-core');
const out=(n)=>'/home/user/loopler-html/test/'+n;
(async()=>{
 const b=await chromium.launch({args:['--no-sandbox']});
 const p=await b.newPage({viewport:{width:1440,height:900}});
 const errs=[]; p.on('pageerror',e=>errs.push('pageerror: '+e.message));
 p.on('console',m=>{if(m.type()==='error')errs.push('console: '+m.text());});
 await p.goto('file://'+path.join(__dirname,'..','..','TheLoopler.html'));
 await p.evaluate(()=>{localStorage.clear(); localStorage.setItem('loopler_legacy','400');});
 await p.reload(); await p.waitForTimeout(400);
 await p.click('#ovSheet .btn.primary');
 await p.click('#btnAuto');
 await p.click('.speedbtns button[data-spd="4"]');
 const log=[];
 for (let stage=1; stage<=6; stage++){
   await p.waitForFunction(()=>!document.getElementById('overlay').classList.contains('hidden'),null,{timeout:90000});
   const info = await p.evaluate(()=>({etapa:document.querySelector('#hStage').textContent, oro:document.querySelector('#hGold').textContent,
     mod:(document.getElementById('modChip').classList.contains('hidden')?'-':document.getElementById('modChip').textContent),
     charm: !!document.querySelector('#ovSheet [data-charm]')}));
   log.push(info);
   // comprar reliquia si se puede y elegir carta
   await p.evaluate(()=>{
     const c=document.querySelector('#ovSheet [data-charm]'); if(c) c.click();
   });
   await p.waitForTimeout(120);
   await p.evaluate(()=>{const d=document.querySelector('#ovSheet [data-card]:not(.dis)'); if(d) d.click();});
   await p.waitForTimeout(120);
   if (stage===4) { await p.screenshot({path:out('v4-shop-reliquia.png')}); }
   await p.click('#btnGo');
   if (stage===4) { await p.waitForTimeout(2500); await p.screenshot({path:out('v4-modchip.png')}); }
   await p.waitForTimeout(200);
 }
 const st=await p.evaluate(()=>({charms:document.querySelector('#charmCount').textContent, cards:document.querySelector('#cardCount').textContent}));
 console.log(JSON.stringify(log.map(l=>l.etapa+':'+l.mod+(l.charm?' [reliquia]':''))));
 console.log('estado final:',JSON.stringify(st));
 console.log('errores:',errs.length?errs.slice(0,3):'ninguno');
 await b.close();
})();
