const path=require('path'); const {chromium}=require('/tmp/node_modules/playwright-core');
(async()=>{
 const b=await chromium.launch({args:['--no-sandbox']});
 const p=await b.newPage({viewport:{width:1440,height:900}});
 const errs=[]; p.on('pageerror',e=>errs.push('pageerror: '+e.message));
 p.on('console',m=>{if(m.type()==='error')errs.push('console: '+m.text());});
 await p.goto('file://'+path.join(__dirname,'..','..','TheLoopler.html'));
 await p.waitForTimeout(300);
 // legado simulado para ver desbloqueos
 await p.evaluate(()=>{ localStorage.setItem('loopler_legacy','40'); localStorage.setItem('loopler_combos', JSON.stringify({doblete:1,trio:1,sandwich:1})); });
 await p.reload(); await p.waitForTimeout(400);
 await p.screenshot({path:'/home/user/loopler-html/test/v2-setup.png'});
 // jugar
 await p.evaluate(()=>{const L=window.__L,C=window.CORE;L.S.setup.trackId='ocho';L.S.setup.carId='rayo';L.startRun();
   const r=L.S.run;['motor','chispa','mult_puerta','amplificador','frenesi'].forEach(id=>C.addCard(r,id));
   ['mult','puntos','mult','mult','puntos','oro','oro','turbo'].forEach(id=>C.addGate(r,id,2));
   C.autoPlace(r); r.stage=6; r.goal=C.goalFor(6); r.gold=640; r.scoreStage=4200; r.score=880000; r.fuel=61; r.wear=33; r.stageMult=4.2;
   L.renderGates();L.renderCards();L.renderSlotsInfo();});
 await p.evaluate(()=>document.querySelector('.speedbtns button[data-spd="1"]').click());
 await p.waitForTimeout(1400);
 await p.screenshot({path:'/home/user/loopler-html/test/v2-game.png'});
 // pestaña combos
 await p.evaluate(()=>document.querySelector('.tabs button[data-tab="combos"]').click());
 await p.waitForTimeout(400);
 await p.screenshot({path:'/home/user/loopler-html/test/v2-combos.png'});
 // tienda
 await p.evaluate(()=>{const r=window.__L.S.run; r.scoreStage=r.goal;});
 await p.waitForTimeout(6500);
 await p.screenshot({path:'/home/user/loopler-html/test/v2-shop.png'});
 // fin de run
 await p.evaluate(()=>{const r=window.__L.S.run; r.deficit=1240; r.legacyEarned=9; r.phase='dead'; r.deadReason='El desgaste ha destrozado el coche.';});
 await p.waitForTimeout(1200);
 await p.screenshot({path:'/home/user/loopler-html/test/v2-gameover.png'});
 console.log('errores:',errs.length?errs.slice(0,6):'ninguno');
 await b.close();
})();
