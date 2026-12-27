import fs from 'node:fs';

const gradlePath = 'android/app/build.gradle';
if (!fs.existsSync(gradlePath)) throw new Error('Generated Android app/build.gradle was not found.');

const env = {
  TIMOVO_STORE_FILE: process.env.TIMOVO_STORE_FILE,
  TIMOVO_STORE_PASSWORD: process.env.TIMOVO_STORE_PASSWORD,
  TIMOVO_KEY_ALIAS: process.env.TIMOVO_KEY_ALIAS,
  TIMOVO_KEY_PASSWORD: process.env.TIMOVO_KEY_PASSWORD
};
if (Object.values(env).some((value) => !value)) {
  throw new Error('Android signing environment is incomplete.');
}

let gradle = fs.readFileSync(gradlePath, 'utf8');
if (!gradle.includes('signingConfigs {')) {
  const signing = `
    signingConfigs {
        release {
            storeFile file(System.getenv("TIMOVO_STORE_FILE"))
            storePassword System.getenv("TIMOVO_STORE_PASSWORD")
            keyAlias System.getenv("TIMOVO_KEY_ALIAS")
            keyPassword System.getenv("TIMOVO_KEY_PASSWORD")
        }
    }
`;
  const marker = /\n\s*buildTypes\s*\{/;
  if (!marker.test(gradle)) throw new Error('Could not locate Android buildTypes block safely.');
  gradle = gradle.replace(marker, '\n' + signing + '\n    buildTypes {');
}

const buildTypesIndex = gradle.indexOf('buildTypes {');
if (buildTypesIndex < 0) throw new Error('Could not locate Android buildTypes block.');
const before = gradle.slice(0, buildTypesIndex);
const after = gradle.slice(buildTypesIndex);
const releaseBlock = /(release\s*\{)([\s\S]*?)(\n\s*\})/m;
if (!releaseBlock.test(after)) throw new Error('Could not locate release build type inside buildTypes.');
const configured = after.replace(releaseBlock, (match, open, body, close) => {
  if (body.includes('signingConfig')) return match;
  return open + body + '\n            signingConfig signingConfigs.release' + close;
});
gradle = before + configured;

fs.writeFileSync(gradlePath, gradle);
console.log('Android release signing configured using ephemeral environment variables.');
