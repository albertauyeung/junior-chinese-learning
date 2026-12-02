// 用法：npm run configure -- <GoogleService-Info.plist 嘅路徑>
// 由 Firebase 俾嘅 plist 讀出 iOS client ID，寫入 google-client.json 同 Xcode 嘅 Info.plist
// （Google 登入完要靠 REVERSED_CLIENT_ID 呢個 URL scheme 跳返入 app）。可以重複行。
import { readFileSync, writeFileSync } from 'node:fs';

const src = process.argv[2] || 'GoogleService-Info.plist';
let plist;
try { plist = readFileSync(src, 'utf8'); } catch (e) {
  console.error(`搵唔到 ${src}。喺 Firebase console 加一個 iOS app，下載 GoogleService-Info.plist，再行：\n  npm run configure -- /path/to/GoogleService-Info.plist`);
  process.exit(1);
}
const get = k => (plist.match(new RegExp(`<key>${k}</key>\\s*<string>([^<]+)</string>`)) || [])[1];
const clientId = get('CLIENT_ID'), reversed = get('REVERSED_CLIENT_ID'), bundleId = get('BUNDLE_ID');
if (!clientId || !reversed) {
  console.error('呢個 plist 入面冇 CLIENT_ID / REVERSED_CLIENT_ID。要先喺 Firebase console 開啟 Google 登入，再重新下載 GoogleService-Info.plist。');
  process.exit(1);
}
const { appId } = JSON.parse(readFileSync('capacitor.config.json', 'utf8'));
if (bundleId && bundleId !== appId) {
  console.error(`Bundle ID 唔夾：plist 係 ${bundleId}，capacitor.config.json 係 ${appId}。Firebase 嗰個 iOS app 要用 ${appId}（或者改 capacitor.config.json 同 Xcode 嘅 Bundle Identifier）。`);
  process.exit(1);
}

writeFileSync('google-client.json', JSON.stringify({ iosClientId: clientId }, null, 2) + '\n');

const infoPath = 'ios/App/App/Info.plist';
const START = '\t<!-- google-signin:start（由 configure.mjs 管理） -->\n', END = '\t<!-- google-signin:end -->\n';
let info = readFileSync(infoPath, 'utf8');
const i = info.indexOf(START), j = info.indexOf(END);
if (i >= 0 && j > i) info = info.slice(0, i) + info.slice(j + END.length);
const block = `${START}\t<key>GIDClientID</key>\n\t<string>${clientId}</string>\n\t<key>CFBundleURLTypes</key>\n\t<array>\n\t\t<dict>\n\t\t\t<key>CFBundleURLSchemes</key>\n\t\t\t<array>\n\t\t\t\t<string>${reversed}</string>\n\t\t\t</array>\n\t\t</dict>\n\t</array>\n${END}`;
const k = info.lastIndexOf('</dict>');
writeFileSync(infoPath, info.slice(0, k) + block + info.slice(k));
console.log(`✔ 寫好 google-client.json 同 ${infoPath}\n  iOS client ID: ${clientId}\n下一步：npm run build`);
