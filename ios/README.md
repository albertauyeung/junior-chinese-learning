# 學字樂園 iOS app（原生 SwiftUI）

原生 iOS／iPadOS app，方塊世界風格。要用 Google 帳戶登入先用得，進度儲喺 Firebase，同一個帳戶喺幾部機之間同步。
進度格式同網頁版一樣，所以網頁版學落嘅進度，登入同一個帳戶就會出現。

## 你需要
- Mac + Xcode 26 或以上（app 最低支援 iOS 17）
- Apple ID。免費帳戶裝落自己部 iPad 嘅 app 7 日就過期，要重新裝；付費嘅 Apple Developer Program 先可以用 TestFlight 或者上架。

唔使裝其他工具：Firebase 同 Google 登入係 Xcode 自己用 Swift Package Manager 下載嘅（第一次開 project 要等幾分鐘）。

## 第一次設定
1. **Firebase console** → Project settings → Your apps → **Add app → iOS**，Bundle ID 填 `dev.ayeung.juniorchinese`，下載 `GoogleService-Info.plist`。
   （Authentication 入面要已經開啟咗 Google 登入；Firestore 同規則同網頁版共用，唔使再設定。）
2. 喺呢個資料夾行：
   ```bash
   ./setup.sh ~/Downloads/GoogleService-Info.plist
   ```
   佢會將個 plist 放入 project，同埋寫好 Google 登入完跳返入 app 要用嘅 URL scheme（`Config/Google.xcconfig`）。
3. 開 project：
   ```bash
   open LearnHanzi.xcodeproj
   ```
4. Xcode：揀 LearnHanzi target → Signing & Capabilities → 揀你個 Team。插住部 iPad，揀佢做目標，撳 ▶︎。

未行 `setup.sh` 都 build 到，但 app 會停喺「未設定 Google 登入」。

## 廣東話把聲
用系統嘅廣東話聲。想自然啲：iPad 設定 → 輔助使用 → 朗讀內容 → 聲音 → 中文（香港），下載「增強版」或者「高級版」，app 會自動用最好嗰把。

## 結構
```
LearnHanzi/
  LearnHanziApp.swift     app 入口
  Core/
    Curriculum.swift      字庫（讀 Resources/curriculum.json）
    Progress.swift        進度資料、兩部機進度點夾埋
    Engine.swift          間隔重溫、砌一堂、貼紙、跳關
    Store.swift           成個 app 嘅狀態、部機儲存、同步
    Cloud.swift           Google 登入 + Firestore
    Sound.swift           讀音、音效、震動
  UI/
    Theme.swift           方塊世界嘅顏色同元件（方塊掣、介面板、背景、特效）
    RootView.swift        登入閘同畫面切換
    GateView / HomeView / LessonView / CollectionViews / ParentView
  Resources/
    curriculum.json       11 關嘅字、詞語、句子、貼紙頁
    Iansui-Regular.ttf    學字用嘅字體（芫荽，SIL Open Font License）
LearnHanziTests/          學習邏輯嘅單元測試
project.yml               XcodeGen 設定（LearnHanzi.xcodeproj 由佢生成）
```

## 改字庫
改 `LearnHanzi/Resources/curriculum.json`：`levels[].chars` 加字、`levels[].words` 加詞語、`sentences` 加句子。
詞語同句子入面每個字都要喺之前出現過（單元測試會檢查）。新增嘅最好加喺後面，已經學緊嘅進度先唔會亂。

注意：**唔好喺已經有人學緊嘅關加新字／詞語**。「而家第幾關」係睇第一個未學嘅字喺邊關，
喺舊關加字會令學到後面嘅小朋友跌返去嗰關（故事書都會鎖返）。改例詞（`say`）同圖（`e`）就冇問題；新字加喺最後或者開新一關。

## 改故事書同插畫

故事書嘅句子、每頁嘅場景同所有像素圖都喺 `tools/make_art.py`。改完行：

```bash
python3 ios/tools/make_art.py --preview /tmp/art
```

會寫出 `LearnHanzi/Resources/art.json` 同 `stories.json`，並喺 `/tmp/art` 畫 PNG 出嚟睇（要 Pillow）。
每本書只可以用解鎖嗰關之前學過嘅字，用錯會即刻報錯。


## 加減 Swift 檔之後
`LearnHanzi.xcodeproj` 係由 `project.yml` 生成嘅。淨係改檔案內容唔使理；加咗或者刪咗檔案，可以喺 Xcode 度直接加，或者：
```bash
brew install xcodegen
```
```bash
xcodegen generate
```

## 自動 build
`.github/workflows/ios.yml`：每次 push 改到 `ios/`，GitHub 會喺 macOS 機度 build、行測試，再喺 iPad 模擬器試開一次 app 睇有冇 crash（build log 喺 Actions 嗰次 run 下載 `ios-build`）。
開 app 加參數 `-demo home`（或者 `quiz`、`words`…）會唔使登入、用示範進度，方便喺模擬器直接睇某個畫面。

## 自動上 TestFlight
`.github/workflows/testflight.yml`：`main` 每次有 `ios/` 嘅改動，GitHub 會 build 一個 release 版，簽名之後上載去 TestFlight（都可以喺 Actions 度手動撳 Run workflow）。
build 號自動用 UTC 時間（例如 `202612061053`）；版本號（`MARKETING_VERSION`）要改就改 `project.yml` 同 project。

只需要設定一次：
1. [App Store Connect](https://appstoreconnect.apple.com/access/integrations/api) → Users and Access → Integrations → App Store Connect API → Team Keys → 新增一條 key，Access 揀 **Admin**（要呢個權限先用到 Apple 雲端管理嘅發佈證書）。下載 `AuthKey_XXXXXXXXXX.p8`（只可以下載一次），記低 Key ID 同頁頂嘅 Issuer ID。
2. 將佢哋放入 GitHub secrets（喺 repo 資料夾行；或者去 repo → Settings → Secrets and variables → Actions 手動加）：
   ```bash
   gh secret set ASC_KEY_ID
   ```
   ```bash
   gh secret set ASC_ISSUER_ID
   ```
   ```bash
   gh secret set ASC_KEY_P8 < ~/Downloads/AuthKey_XXXXXXXXXX.p8
   ```

個 `.p8` 檔唔好放入 repo。
