// 將上一層嘅 web app 抄入 www/，再打包 native.js。之後 `cap sync ios` 會抄入 Xcode project。
import { build } from 'esbuild';
import { cpSync, existsSync, mkdirSync, readFileSync, rmSync } from 'node:fs';

rmSync('www', { recursive: true, force: true });
mkdirSync('www');
for (const f of ['index.html', 'icon-180.png', 'icon-192.png', 'icon-512.png']) cpSync(`../${f}`, `www/${f}`);

let iosClientId = '';
if (existsSync('google-client.json')) iosClientId = JSON.parse(readFileSync('google-client.json', 'utf8')).iosClientId || '';
else console.warn('⚠️  未有 google-client.json：個 app 會顯示「未設定 Google 登入」。先行 npm run configure。');

await build({
  entryPoints: ['native-entry.js'],
  outfile: 'www/native.js',
  bundle: true,
  format: 'esm',
  target: 'safari16',
  minify: true,
  define: { __IOS_CLIENT_ID__: JSON.stringify(iosClientId) },
});
console.log('✔ www/ 整好');
