import { readFile, writeFile } from "node:fs/promises";

const scheme = "com.timovo.app";
const androidPath = "android/app/src/main/AndroidManifest.xml";
const iosPath = "ios/App/App/Info.plist";

let manifest = await readFile(androidPath, "utf8");
if (!manifest.includes('android:scheme="' + scheme + '"')) {
  const activityEnd = manifest.indexOf("</activity>");
  if (activityEnd < 0) throw new Error("MainActivity declaration was not found in AndroidManifest.xml");
  const intentFilter = `
            <intent-filter>
                <action android:name="android.intent.action.VIEW" />
                <category android:name="android.intent.category.DEFAULT" />
                <category android:name="android.intent.category.BROWSABLE" />
                <data android:scheme="${scheme}" android:host="auth" android:path="/callback" />
            </intent-filter>
`;
  manifest = manifest.slice(0, activityEnd) + intentFilter + manifest.slice(activityEnd);
  await writeFile(androidPath, manifest);
}

let plist = await readFile(iosPath, "utf8");
if (!plist.includes("<string>" + scheme + "</string>")) {
  const dictEnd = plist.lastIndexOf("</dict>");
  if (dictEnd < 0) throw new Error("Info.plist root dictionary was not found");
  const urlTypes = `
    <key>CFBundleURLTypes</key>
    <array>
        <dict>
            <key>CFBundleURLName</key>
            <string>com.timovo.app.auth</string>
            <key>CFBundleURLSchemes</key>
            <array>
                <string>${scheme}</string>
            </array>
        </dict>
    </array>
`;
  plist = plist.slice(0, dictEnd) + urlTypes + plist.slice(dictEnd);
  await writeFile(iosPath, plist);
}
console.log("Configured the TIMOVO authentication callback scheme for iOS and Android.");
