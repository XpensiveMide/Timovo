import fs from 'node:fs';
import path from 'node:path';

const root=process.cwd();
const androidRoot=path.join(root,'android');
const manifestPath=path.join(androidRoot,'app/src/main/AndroidManifest.xml');
const javaRoot=path.join(androidRoot,'app/src/main/java/com/timovo/app');
const sourceRoot=path.join(root,'native/android/com/timovo/app');
if(!fs.existsSync(manifestPath)) throw new Error('Generated Capacitor Android manifest was not found.');
fs.mkdirSync(javaRoot,{recursive:true});
for(const file of ['TimovoDriverLocationPlugin.java','TimovoDriverLocationService.java']){
  fs.copyFileSync(path.join(sourceRoot,file),path.join(javaRoot,file));
}
let manifest=fs.readFileSync(manifestPath,'utf8');
const permissions=[
 '<uses-permission android:name="android.permission.ACCESS_COARSE_LOCATION" />',
 '<uses-permission android:name="android.permission.ACCESS_FINE_LOCATION" />',
 '<uses-permission android:name="android.permission.FOREGROUND_SERVICE" />',
 '<uses-permission android:name="android.permission.FOREGROUND_SERVICE_LOCATION" />',
 '<uses-permission android:name="android.permission.POST_NOTIFICATIONS" />'
];
const missingPermissions=permissions.filter(permission=>{
 const name=permission.match(/android:name="([^"]+)"/)[1];
 return !manifest.includes('android:name="'+name+'"');
});
if(missingPermissions.length){
 const applicationTag=manifest.indexOf('<application');
 if(applicationTag<0) throw new Error('Android application manifest element was not found.');
 manifest=manifest.slice(0,applicationTag)+missingPermissions.join('\n    ')+'\n    '+manifest.slice(applicationTag);
}
const service='<service android:name=".TimovoDriverLocationService" android:exported="false" android:foregroundServiceType="location" />';
if(!manifest.includes('TimovoDriverLocationService')) manifest=manifest.replace('</application>','        '+service+'\n    </application>');
fs.writeFileSync(manifestPath,manifest);
const activityPath=path.join(javaRoot,'MainActivity.java');
if(!fs.existsSync(activityPath)) throw new Error('Generated Capacitor MainActivity.java was not found.');
let activity=fs.readFileSync(activityPath,'utf8');
if(!activity.includes('TimovoDriverLocationPlugin.class')){
 activity=activity.replace('import com.getcapacitor.BridgeActivity;','import com.getcapacitor.BridgeActivity;\nimport android.os.Bundle;\nimport com.timovo.app.TimovoDriverLocationPlugin;');
 activity=activity.replace('public class MainActivity extends BridgeActivity {','public class MainActivity extends BridgeActivity {\n    @Override\n    public void onCreate(Bundle savedInstanceState) {\n        registerPlugin(TimovoDriverLocationPlugin.class);\n        super.onCreate(savedInstanceState);\n    }');
}
fs.writeFileSync(activityPath,activity);
console.log('TIMOVO native Android location service and permissions prepared.');
