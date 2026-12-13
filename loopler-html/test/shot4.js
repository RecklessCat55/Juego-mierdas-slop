const path=require('path'); const {chromium}=require('/tmp/node_modules/playwright-core');
(async()=>{const b=await chromium.launch({args:['--no-sandbox']});
const p=await b.newPage({viewport:{width:1440,height:900}});
await p.goto('file://'+path.join(__dirname,'..','..','TheLoopler.html'));
await p.waitForTimeout(300);
await p.screenshot({path:'/home/user/loopler-html/test/shot-setup.png'});
await b.close();})();
