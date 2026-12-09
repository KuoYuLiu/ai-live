# AI Live 智慧互動平台
AI 賦能，思考不能外包。繁體中文互動平台，採靜態網頁與 Supabase PostgreSQL，不需生成式 AI API。

## 初次部署
1. GitHub Settings → Pages → Deploy from a branch → main → /(root) → Save。
2. Supabase SQL Editor：全新資料庫依序執行 database/schema.sql、database/002_rpc_fix.sql。現有 ai-live 專案已執行，勿重複執行。
3. Supabase Authentication → Users → Add user，由管理員建立講者帳號，使用強密碼，勿將密碼或 secret/service_role key 提交到 GitHub。檢查 Authentication 的公開註冊設定，正式活動建議停用自行註冊。現行 RPC 允許非匿名的已登入帳號建立自己的活動。
4. 公開網址：https://kuoyuliu.github.io/ai-live/ （需完成 Pages 設定並確認部署）。

## 講者操作
開啟 ?role=host，登入，建立活動；預設載入 20 題，可編輯 JSON 或匯入自訂題庫。建立後取得 10 碼活動代碼及學生、投影連結。
選取題目，按開放選定題目；停止答題後按公布結果。雙重投票可使用第二輪投票。文字雲與開放問答均須審核，請先檢查個資與不適當內容，再按通過。
題庫在開始前可修改；有答題紀錄後鎖定。成果 CSV 可供試算表分析，請限制存取與保留期限，避免不必要的資料散布。

## 學生與投影
學生開啟 ?role=student，輸入活動代碼，不需姓名或學號；保留同一瀏覽器直到活動結束。匿名憑證僅防止同一瀏覽器憑證重複投票，不能防止更換裝置或重置憑證。
投影開啟 ?role=screen&code=活動代碼，按全螢幕。公開畫面僅於講者公布後顯示統計；文字須先通過審核。

## 驗收
SQL 回歸測試：tests/regression.sql（模擬 claims，交易回滾；不是真實登入或 HTTP 測試）。
完整瀏覽器測試、正式站 HTTP、500 人 90 分鐘壓測均尚未驗收。正式 400 人活動前須先完成。
學生輪詢 5.5–8 秒加網路時間；投影輪詢 1.4–1.65 秒加網路時間。免費方案容量與效能不可僅由輪詢設定推定。
