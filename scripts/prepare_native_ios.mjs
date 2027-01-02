import fs from 'node:fs';

const projectPath='ios/App/App.xcodeproj/project.pbxproj';
if(!fs.existsSync(projectPath)) throw new Error('Generated TIMOVO iOS Xcode project was not found.');
let project=fs.readFileSync(projectPath,'utf8');
const key='INFOPLIST_KEY_NSLocationWhenInUseUsageDescription = "TIMOVO uses your location to show your driver position to nearby passengers while you are online.";';
if(!project.includes('INFOPLIST_KEY_NSLocationWhenInUseUsageDescription')){
  const marker='GENERATE_INFOPLIST_FILE = YES;';
  if(!project.includes(marker)) throw new Error('Xcode generated Info.plist build setting was not found; location permission purpose cannot be configured safely.');
  project=project.replaceAll(marker,marker+'\n\t\t\t\t'+key);
}
fs.writeFileSync(projectPath,project);
console.log('TIMOVO iOS foreground location permission purpose configured.');
