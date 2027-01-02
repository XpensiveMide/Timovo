import { chromium, firefox, webkit } from 'playwright';

const engines={chromium,firefox,webkit};
const requestedBrowser=process.env.TIMOVO_BROWSER||'all';
const selectedEngines=requestedBrowser==='all'
  ? Object.entries(engines)
  : Object.entries(engines).filter(([name])=>name===requestedBrowser);
if(selectedEngines.length===0){
  throw new Error(`Unsupported TIMOVO_BROWSER value: ${requestedBrowser}`);
}
const viewports=[
  {name:'desktop',width:1440,height:900},
  {name:'laptop',width:1280,height:800},
  {name:'tablet',width:820,height:1180},
  {name:'iphone-sized',width:390,height:844},
  {name:'compact-android',width:360,height:800}
];
const failures=[];
for(const [engineName,engine] of selectedEngines){
  const browser=await engine.launch({headless:true});
  try{
    for(const viewport of viewports){
      const page=await browser.newPage({viewport:{width:viewport.width,height:viewport.height},deviceScaleFactor:1});
      const pageErrors=[];
      page.on('pageerror',error=>pageErrors.push(error.message));
      try{
        await page.goto('http://127.0.0.1:4173/',{waitUntil:'domcontentloaded',timeout:30000});
        await page.waitForTimeout(800);
        const result=await page.evaluate(()=>({
          viewportWidth:window.innerWidth,
          documentWidth:document.documentElement.scrollWidth,
          bodyWidth:document.body.scrollWidth,
          viewportMeta:document.querySelector('meta[name="viewport"]')?.content||'',
          mainVisible:!!document.querySelector('main'),
          title:document.title
        }));
        const problems=[];
        if(result.documentWidth>viewport.width+1)problems.push(`document horizontal overflow: ${result.documentWidth}px > ${viewport.width}px`);
        if(result.bodyWidth>viewport.width+1)problems.push(`body horizontal overflow: ${result.bodyWidth}px > ${viewport.width}px`);
        if(!/width=device-width/i.test(result.viewportMeta))problems.push('missing responsive viewport meta');
        if(!result.mainVisible)problems.push('main content landmark missing');
        if(pageErrors.length)problems.push('uncaught page errors: '+pageErrors.slice(0,3).join(' | '));
        if(problems.length)failures.push({browser:engineName,viewport:viewport.name,problems,result});
        else console.log(`PASS ${engineName} ${viewport.name} ${viewport.width}x${viewport.height}`);
      }finally{
        await page.close();
      }
    }
  }finally{
    await browser.close();
  }
}
if(failures.length){
  console.error(JSON.stringify(failures,null,2));
  process.exitCode=1;
}else{
  console.log(`TIMOVO responsive browser compatibility passed for ${requestedBrowser} across ${viewports.length} viewport sizes.`);
}
