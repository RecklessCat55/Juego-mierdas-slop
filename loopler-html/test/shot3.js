const path=require('path'); const {chromium}=require('/tmp/node_modules/playwright-core');
(async()=>{
 const b=await chromium.launch({args:['--no-sandbox']});
 for (const vp of [{width:1100,height:720,name:'small'},{width:1600,height:950,name:'big'}]) {
   const p=await b.newPage({viewport:{width:vp.width,height:vp.height}});
   const errs=[]; p.on('pageerror',e=>errs.push(e.message));
   await p.goto('file://'+path.join(__dirname,'..','..','TheLoopler.html'));
   await p.waitForTimeout(250);
   await p.evaluate(()=>{const L=window.__L,C=window.CORE;L.S.setup.trackId='gema';L.S.setup.carId='espectro';L.startRun();
     const r=L.S.run;['motor','chispa','fantasmal'].forEach(id=>C.addCard(r,id));
     ['mult','puntos','cadena','turbo','puntos','fantasma'].forEach(id=>C.addGate(r,id,2));C.autoPlace(r);
     r.gold=520;r.score=42310;r.scoreStage=1800;r.stage=4;r.goal=C.goalFor(4);r.ghosts=5;r.fuel=72;r.wear=28;r.stageMult=3.1;
     L.renderGates();L.renderCards();L.renderSlotsInfo();});
   await p.evaluate(()=>document.querySelector('.speedbtns button[data-spd="1"]').click());
   await p.waitForTimeout(1800);
   await p.screenshot({path:`/home/user/loopler-html/test/shot-${vp.name}.png`});
   console.log(vp.name,'errores:',errs.length?errs:'ninguno');
   await p.close();
 }
 await b.close();
})();
