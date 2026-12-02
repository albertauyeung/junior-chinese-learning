// iOS app 專用：將 Firebase SDK 同原生登入 plugin 打包埋一個檔（www/native.js），冇網都開到。
// index.html 喺 app 入面會 import 呢個檔，網頁版唔會用到。
export * as app from 'firebase/app';
export * as auth from 'firebase/auth';
export * as fs from 'firebase/firestore/lite';
export { SocialLogin } from '@capgo/capacitor-social-login';
// 由 npm run configure 寫入 google-client.json，build 嗰陣填入嚟
export const IOS_CLIENT_ID = __IOS_CLIENT_ID__;
