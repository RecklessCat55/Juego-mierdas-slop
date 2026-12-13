const path=require('path'); const {chromium}=require('/tmp/node_modules/playwright-core');
(async()=>{
 const b=await chromium.launch({args:['--no-sandbox']});
 const p=await b.newPage({viewport:{width:1440,height:900}});
 const errs=[]; p.on('pageerror',e=>errs.push('pageerror: '+e.message));
 p.on('console',m=>{if(m.type()==='error')errs.push('console: '+m.text());});
 await p.goto('file://'+path.join(__dirname,'..','..','TheLoopler.html'));
 await p.evaluate(()=>localStorage.clear());
 await p.reload(); await p.waitForTimeout(300);
 // empezar run limpia
 await p.click('#ovSheet .btn.primary');
 await p.waitForTimeout(2600);
 await p.screenshot({path:'/home/user/loopler-html/test/final-fresh.png'});
 const st = await p.evaluate(()=>({etapa:document.querySelector('#hStage').textContent, score:document.querySelector('#hScore').textContent, mano:document.querySelector('#handMini').textContent}));
 console.log(JSON.stringify(st));
 console.log('errores:',errs.length?errs:'ninguno');
 await b.close();
})();
