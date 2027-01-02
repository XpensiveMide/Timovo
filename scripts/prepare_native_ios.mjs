import fs from 'node:fs';

const projectPath='ios/App/App.xcodeproj/project.pbxproj';
if(!fs.existsSync(projectPath)) throw new Error('Generated TIMOVO iOS Xcode project was not found.');
let project=fs.readFileSync(projectPath,'utf8');
const purpose='TIMOVO uses your location to show your driver position to nearby passengers while you are online.';
const setting='INFOPLIST_KEY_NSLocationWhenInUseUsageDescription = "'+purpose+'";';

// Capacitor's generated Xcode project can vary between Xcode/Capacitor versions.
// Apply the generated Info.plist settings to every build configuration instead
// of depending on one exact template marker. This is idempotent.
const blocks=(project.match(/buildSettings = \{/g)||[]).length;
if(blocks===0) throw new Error('No Xcode build settings blocks were found; cannot configure iOS location permission safely.');
project=project.replace(/buildSettings = \{/g,match=>{
  return match+'\n\t\t\t\tGENERATE_INFOPLIST_FILE = YES;\n\t\t\t\t'+setting;
});
if(!project.includes('INFOPLIST_KEY_NSLocationWhenInUseUsageDescription = "'+purpose+'";')) {
  throw new Error('The iOS foreground location permission purpose was not written.');
}
fs.writeFileSync(projectPath,project);
console.log('TIMOVO iOS foreground location permission purpose configured across Xcode build configurations.');
