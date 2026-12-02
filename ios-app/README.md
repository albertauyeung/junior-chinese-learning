# 學字樂園 iOS app

用 [Capacitor](https://capacitorjs.com/) 將上一層嘅 web app（`../index.html`）包成 iOS app。同網頁版唔同嘅地方：

- **要登入先用得**：一開 app 會見到登入畫面，用 Google 帳戶登入咗先入到。登入一次之後會記住，之後冇網都開到。
- **原生 Google 登入**：Google 唔俾喺 app 內嵌網頁度登入，所以用原生登入，再交俾 Firebase。
- 進度同網頁版共用同一個 Firebase，同一個帳戶喺 app 同網頁之間會同步。
- 冇「更新 app」掣：內容跟 app 打包，改咗 `index.html` 要重新 build。

> ⚠️ 呢個 project 係喺冇 Xcode 嘅環境整嘅：網頁嗰邊嘅登入流程用模擬測試過，但 **Xcode build 同真機上面嘅 Google 登入未試過**。第一次 build 如果有錯，將錯誤訊息貼返出嚟。

## 你需要
- Mac + 最新版 Xcode（app 最低支援 iOS 16）
- Node.js 24 或以上
- Apple ID。免費帳戶裝落自己部 iPad 嘅 app 7 日就過期，要重新裝；付費嘅 Apple Developer Program 先可以用 TestFlight 或者上架。

## 第一次設定
1. **Firebase console** → Project settings → Your apps → **Add app → iOS**，Bundle ID 填 `dev.ayeung.juniorchinese`，之後下載 `GoogleService-Info.plist`。
   （Authentication 入面要已經開啟咗 Google 登入，網頁版嗰陣做過就得。）
2. 喺呢個資料夾：
   ```bash
   npm install
   ```
   ```bash
   npm run configure -- ~/Downloads/GoogleService-Info.plist
   ```
   ```bash
   npm run build
   ```
   ```bash
   npm run open
   ```
   `configure` 會由 plist 讀出 iOS client ID，寫入 `google-client.json` 同 Xcode 嘅 `Info.plist`（登入完跳返入 app 用嘅 URL scheme）。呢兩個檔可以 commit，唔係密碼。
3. **Xcode**：揀 App target → Signing & Capabilities → 揀你個 Team。插住部 iPad，揀佢做目標，撳 ▶︎。

## 之後改咗 web app
```bash
npm run build
```
再喺 Xcode 撳 ▶︎。

## 檔案
- `capacitor.config.json`：app 名、Bundle ID、用邊啲登入 provider。
- `native-entry.js` → `www/native.js`：Firebase SDK 同登入 plugin 打包埋一齊（`build.mjs` 做）。
- `configure.mjs`：讀 `GoogleService-Info.plist`。
- `ios/`：Xcode project（Capacitor 生成，plugin 用 Swift Package Manager，唔使 CocoaPods）。
- `www/`：build 出嚟嘅，唔入 git。

## 如果想上 App Store
而家咁樣適合自己屋企用。上架仲要處理：
- Apple 規定用第三方登入（Google）嘅 app 要同時提供「Sign in with Apple」呢類選擇。
- 兒童類別 app 對登入同收集資料有額外要求，要有私隱政策。
- 學字用嘅字體（Iansui）而家係上網攞嘅，冇網嗰陣會用系統字體；上架前最好打包埋。
