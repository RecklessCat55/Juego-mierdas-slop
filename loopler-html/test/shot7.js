const path=require('path'); const {chromium}=require('/tmp/node_modules/playwright-core');
(async()=>{
 const b=await chromium.launch({args:['--no-sandbox']});
 const p=await b.newPage({viewport:{width:1440,height:900}});
 const errs=[]; p.on('pageerror',e=>errs.push('pageerror: '+e.message));
 await p.goto('file://'+path.join(__dirname,'..','..','TheLoopler.html'));
 await p.waitForTimeout(300);
 await p.evaluate(()=>{localStorage.setItem('loopler_legacy','40');localStorage.setItem('loopler_combos',JSON.stringify({doblete:1,trio:1,sandwich:1,escalera:1,doblefilo:1,cosecha:1}));});
 await p.reload(); await p.waitForTimeout(300);
 await p.evaluate(()=>{const L=window.__L,C=window.CORE;L.S.setup.trackId='ocho';L.S.setup.carId='rayo';L.startRun();
   const r=L.S.run;['motor','chispa','mult_puerta','amplificador','frenesi'].forEach(id=>C.addCard(r,id));
   ['mult','puntos','mult','cadena','puntos','oro','oro','suerte'].forEach(id=>C.addGate(r,id,2));
   C.autoPlace(r); r.stage=5; r.goal=9e9; r.scoreStage=300; r.score=120000; r.gold=520; r.stageMult=3.4;
   L.renderGates();L.renderCards();L.renderSlotsInfo();});
 await p.evaluate(()=>document.querySelector('.speedbtns button[data-spd="1"]').click());
 // esperar a que aparezca un banner
 let ok=false;
 for(let i=0;i<120;i++){
   await p.waitForTimeout(120);
   const n = await p.evaluate(()=>document.querySelectorAll('#banners .banner').length);
   if(n>0){ ok=true; break; }
 }
 await p.screenshot({path:'/home/user/loopler-html/test/v3-banner.png'});
 console.log('banner capturado:',ok,'| errores:',errs.length?errs:'ninguno');
 await b.close();
})();
