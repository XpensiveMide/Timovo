import fs from 'node:fs';
import assert from 'node:assert/strict';
const pkg=JSON.parse(fs.readFileSync('package.json','utf8'));
const config=JSON.parse(fs.readFileSync('capacitor.config.json','utf8'));
const workflow=fs.readFileSync('.github/workflows/native-app-build.yml','utf8');
assert.equal(config.appId,'com.timovo.app');
assert.equal(config.appName,'TIMOVO');
assert.equal(config.server.url,'https://timovo.pages.dev');
assert.equal(config.server.cleartext,false);
assert.ok(pkg.dependencies['@capacitor/android']);
assert.ok(workflow.includes('assembleDebug'));
assert.ok(workflow.includes('TIMOVO-Android-debug'));
assert.ok(workflow.includes('npx cap sync android'));
assert.ok(!/^  ios:/m.test(workflow),'iOS builds must remain paused until explicitly resumed');
assert.ok(!workflow.includes('iphonesimulator'));
assert.ok(!workflow.includes('xcodebuild'));
assert.ok(workflow.includes('upload-artifact@v4'));

const webApp=fs.readFileSync('index.html','utf8');
assert.ok(webApp.includes('async function timovoCheckCurrentSession()'),'Android remote web runtime must include active-session validation');
assert.ok(webApp.includes('db.rpc("timovo_validate_active_session")'),'Android remote web runtime must validate the server-side session');
assert.ok(webApp.includes('setInterval(()=>{\n if(document.visibilityState==="visible")void timovoCheckCurrentSession();\n},60000);'),'Android foreground session revalidation must remain enabled');
assert.ok(webApp.includes('navigator.geolocation.watchPosition(onPosition,onError,options)'),'Android WebView driver presence must use the shared GPS watcher');
assert.ok(webApp.includes('position.timestamp')&&webApp.includes('position.coords.accuracy'),'Android GPS writes must retain fix-age and accuracy validation');
assert.ok(webApp.includes('newLogin&&role==="driver"'),'Android driver login must apply the same new-device offline reset');
assert.ok(config.server.url==='https://timovo.pages.dev','Android shell currently loads the production web app; branch web changes require an approved web deployment');

console.log('TIMOVO Android build and shared web-security contract checks passed.');
