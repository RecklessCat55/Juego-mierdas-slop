const path=require('path'); const {chromium}=require('/tmp/node_modules/playwright-core');
const out=(n)=>'/home/user/loopler-html/test/'+n;
(async()=>{
 const b=await chromium.launch({args:['--no-sandbox']});
 const errs=[];
 // ---------- escritorio ----------
 const p=await b.newPage({viewport:{width:1440,height:900}});
 p.on('pageerror',e=>errs.push('pageerror: '+e.message));
 p.on('console',m=>{if(m.type()==='error')errs.push('console: '+m.text());});
 await p.goto('file://'+path.join(__dirname,'..','..','TheLoopler.html'));
 await p.evaluate(()=>localStorage.clear()); await p.reload(); await p.waitForTimeout(350);
 await p.screenshot({path:out('v3-setup.png')});
 await p.click('#ovSheet .btn.primary');
 // jugar con auto-place y velocidad x4 hasta la tienda
 await p.click('#btnAuto');
 await p.click('.speedbtns button[data-spd="4"]');
 await p.waitForFunction(()=>!document.getElementById('overlay').classList.contains('hidden'),null,{timeout:60000});
 await p.waitForTimeout(500);
 await p.screenshot({path:out('v3-shop.png')});
 const shopTxt=await p.evaluate(()=>document.querySelector('#ovSheet').textContent.slice(0,120));
 // comprar charm si hay y continuar
 await p.evaluate(()=>{const c=document.querySelector('#ovSheet [data-charm]'); if(c) c.click();});
 await p.waitForTimeout(200);
 await p.evaluate(()=>{const d=document.querySelector('#ovSheet [data-card]'); if(d) d.click();});
 await p.waitForTimeout(200);
 await p.screenshot({path:out('v3-shop2.png')});
 await p.click('#btnGo');
 await p.click('.speedbtns button[data-spd="2"]');
 await p.waitForTimeout(4000);
 await p.screenshot({path:out('v3-run.png')});
 const st=await p.evaluate(()=>window.__L.hud());
 // pestañas
 for (const t of ['ranuras','cartas','reliquias','combos']) {
   await p.click('.tabs button[data-tab="'+t+'"]');
   await p.waitForTimeout(120);
   await p.screenshot({path:out('v3-tab-'+t+'.png'),clip:{x:1124,y:90,width:316,height:500}});
 }
 const fps=await p.evaluate(()=>new Promise(r=>{let n=0;const t0=performance.now();function f(){n++;if(performance.now()-t0<1500)requestAnimationFrame(f);else r(Math.round(n/((performance.now()-t0)/1000)));}requestAnimationFrame(f);}));
 console.log('FPS ~',fps,'| hud',JSON.stringify(st));
 console.log('shop:',shopTxt.replace(/\s+/g,' ').slice(0,90));
 // ---------- móvil ----------
 const m=await b.newPage({viewport:{width:390,height:844},isMobile:true,hasTouch:true,deviceScaleFactor:2});
 m.on('pageerror',e=>errs.push('mob pageerror: '+e.message));
 await m.goto('file://'+path.join(__dirname,'..','..','TheLoopler.html'));
 await m.waitForTimeout(400);
 await m.screenshot({path:out('v3-mobile-setup.png')});
 await m.click('#ovSheet .btn.primary');
 await m.waitForTimeout(1500);
 await m.screenshot({path:out('v3-mobile-run.png')});
 await m.click('#btnPanel');
 await m.waitForTimeout(400);
 await m.screenshot({path:out('v3-mobile-panel.png')});
 console.log('errores:',errs.length?errs.slice(0,5):'ninguno');
 await b.close();
})();
