const path=require('path'); const {chromium}=require('/tmp/node_modules/playwright-core');
const out=(n)=>'/home/user/loopler-html/test/'+n;
(async()=>{
 const b=await chromium.launch({args:['--no-sandbox']});
 const p=await b.newPage({viewport:{width:1440,height:900}});
 const errs=[]; p.on('pageerror',e=>errs.push('pageerror: '+e.message));
 p.on('console',m=>{if(m.type()==='error')errs.push('console: '+m.text());});
 await p.goto('file://'+path.join(__dirname,'..','..','TheLoopler.html'));
 await p.evaluate(()=>{localStorage.clear();localStorage.setItem('loopler_legacy','300');});
 await p.reload(); await p.waitForTimeout(350);
 await p.click('#ovSheet .btn.primary');
 await p.waitForTimeout(300);
 await p.screenshot({path:out('v6-blind.png')});          // pantalla de ciega
 await p.click('#btnPlayBlind');
 await p.click('#btnAuto'); await p.click('.speedbtns button[data-spd="4"]');
 // avanzar hasta un jefe
 for (let i=0;i<40;i++){
   await p.waitForFunction(()=>!document.getElementById('overlay').classList.contains('hidden'),null,{timeout:120000});
   const isShop = await p.evaluate(()=>/superada|Jefe derrotado/.test(document.querySelector('#ovSheet').textContent));
   if (!isShop) break;
   const bossShop = await p.evaluate(()=>/Jefe derrotado/.test(document.querySelector('#ovSheet').textContent));
   if (bossShop) { await p.screenshot({path:out('v6-shop-boss.png')}); }
   await p.evaluate(()=>{const d=document.querySelector('#ovSheet [data-card]:not(.dis)'); if(d) d.click();});
   await p.waitForTimeout(120);
   await p.evaluate(()=>{const r=document.querySelector('#ovSheet [data-br="charm"]'); if(r) r.click();});
   await p.waitForTimeout(120);
   await p.click('#btnGo');
   await p.waitForTimeout(150);
   const nb = await p.evaluate(()=>({boss:!!document.querySelector('#btnSkipBlind'), name:(document.querySelector('#ovSheet h1')||{}).textContent, sub:document.querySelector('#ovSheet .nb-n')?document.querySelector('#ovSheet .nb-n').textContent:''}));
   if (!nb.boss) { await p.screenshot({path:out('v6-blind-boss.png')}); }
   await p.click('#btnPlayBlind');
   await p.waitForTimeout(200);
 }
 // capturar dentro de un jefe
 await p.waitForTimeout(2600);
 await p.screenshot({path:out('v6-boss-run.png')});
 const st = await p.evaluate(()=>({hud:[document.querySelector('#hStage').textContent,document.querySelector('#hBlind').textContent], boss: window.__L.S.run.boss?window.__L.S.run.boss.nombre:null, goal: window.__L.S.run.goal}));
 console.log(JSON.stringify(st));
 console.log('errores:',errs.length?errs.slice(0,3):'ninguno');
 await b.close();
})();
