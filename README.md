# AI Live 智慧互動平台
[講者控制台](https://kuoyuliu.github.io/ai-live/?role=host) · [學生加入](https://kuoyuliu.github.io/ai-live/?role=student) · [獨立投影](https://kuoyuliu.github.io/ai-live/?role=screen)

## 一堂課的操作流程
1. 講者以 Supabase Authentication 已確認的電子郵件與密碼登入，選擇已有活動，或用預載 20 題建立新活動。
2. 將講者分頁投影，按「全螢幕」。學生以手機掃 QR Code，選擇暱稱前綴及四位數字。等待區會更新暱稱與總人數。QR Code 在網頁內產生。可點「背景音效」開啟或關閉。
3. 按「開始第一題」。投影顯示題目、選項及已答人數，學生用自己的裝置送出答案。有學生遲到時，可展開「顯示加入資訊與玩家名單」供其掃碼，當題繼續接受作答。請保留同一瀏覽器，網路異常時可重試。同一匿名憑證每題每輪只計一次，換裝置或清除儲存空間會取得新憑證。
4. 按「結束作答並公布結果」，系統關閉該輪並顯示統計。按「下一題」直接開放下一題。雙重投票題在第一輪公布後可按「開始第二輪」，再公布時可比較兩輪票數。最後一題會提示「已到最後一題」。
5. 「講者管理」可展開選題、暫停、返回等待區、文字審核、題庫及成果。單螢幕投影時，檢閱未審文字前先使用投影設備的遮蔽功能。雙螢幕教室也可選用獨立投影端，只顯示公開資料。
6. 文字雲與開放問答先進待審清單，按「通過」後才會計入公開圖表。每批最多顯示 100 筆待審，處理後會載入下一批。
7. 展開「題庫與活動成果」，檢視每題、每輪及已核可答案分布，或下載含題號、輪次、答案、審核狀態及時間的 UTF-8 CSV。選項索引自 0 起，可搭配匯出的題庫 JSON 對照。

## 題庫
建立活動時可新增、排序、刪除、編輯題目與選項，或匯入、匯出 JSON。每個活動有自己的題庫副本。預載題庫在 [questions.json](questions.json)，涵蓋六個演講單元與八種題型。每份題庫 1–100 題，選擇類題目 2–10 個選項。請於作答前完成調整。

## 安裝及維護
GitHub Pages 發布 main 分支根目錄。靜態前端使用 HTML、CSS、JavaScript。Supabase 使用 PostgreSQL、RPC、RLS 與講者電子郵件登入。網頁僅配置 publishable key。管理用金鑰與講者密碼應保存於受控環境。
全新 Supabase 專案依序執行 [schema.sql](database/schema.sql)、[002_rpc_fix.sql](database/002_rpc_fix.sql)、[003_classroom.sql](database/003_classroom.sql)。已有正式資料的專案依 migration 紀錄套用增量。將 app.js 的 URL_BASE、KEY 設為自己的專案網址與公開金鑰。由管理員建立並確認講者帳號，限制公開註冊。每位講者只能管理自己的活動。
學生使用動態輪詢與隨機錯峰，投影端獨立輪詢。學生活動暱稱、匿名識別摘要、回答及作答時間用於活動管理，請提醒學生勿填入姓名與學號。課堂音效在本機瀏覽器合成，無生成式 AI API。

## 驗收與重跑
見 [驗收報告](tests/REPORT.md)。[SQL 回歸測試](tests/regression.sql) 使用暫時活動並回滾。
GitHub Actions 的 Classroom load acceptance 執行 500 名學生、20 題、90 分鐘壓測。兩個 Actions secrets AILIVE_TEST_EMAIL 與 AILIVE_TEST_PASSWORD 均已配置時，測試會以專用講者在正式 Supabase 新建活動。兩者均空白則啟動隔離 Supabase。請查看結果 JSON 的 environment 以辨識測試環境。工作流另含模擬 HTTP 的 Chromium 介面測試。
