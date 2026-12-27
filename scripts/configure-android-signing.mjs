import fs from 'node:fs';

const gradlePath = 'android/app/build.gradle';
if (!fs.existsSync(gradlePath)) throw new Error('Generated Android app/build.gradle was not found.');

let gradle = fs.readFileSync(gradlePath, 'utf8');
const required = [
  'TIMOVO_STORE_FILE',
  'TIMOVO_STORE_PASSWORD',
  'TIMOVO_KEY_ALIAS',
  'TIMOVO_KEY_PASSWORD'
];
if (required.some((key) => !gradle.includes(key))) {
  const props = fs.readFileSync('android/gradle.properties', 'utf8');
  if (required.some((key) => !props.includes(key + '='))) {
    throw new Error('Android signing properties are incomplete.');
  }
}

if (!gradle.includes('signingConfigs {')) {
  const signing = `
    signingConfigs {
        release {
            storeFile file(project.findProperty("TIMOVO_STORE_FILE"))
            storePassword project.findProperty("TIMOVO_STORE_PASSWORD")
            keyAlias project.findProperty("TIMOVO_KEY_ALIAS")
            keyPassword project.findProperty("TIMOVO_KEY_PASSWORD")
        }
    }
`;
  const marker = /\n\s*buildTypes\s*\{/;
  if (!marker.test(gradle)) throw new Error('Could not locate Android buildTypes block safely.');
  gradle = gradle.replace(marker, '\n' + signing + '\n    buildTypes {');
}

const releaseBlock = /(release\s*\{)([\s\S]*?)(\n\s*\})/m;
if (!releaseBlock.test(gradle)) throw new Error('Could not locate Android release build type.');
gradle = gradle.replace(releaseBlock, (match, open, body, close) => {
  if (body.includes('signingConfig')) return match;
  return open + body + '\n            signingConfig signingConfigs.release' + close;
});

fs.writeFileSync(gradlePath, gradle);
console.log('Android release signing configured from temporary CI properties.');
