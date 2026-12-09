begin;
do $test$
declare
  bank jsonb := $bank$[{"group":"AI 使用者大調查","type":"single","prompt":"你使用生成式 AI 的頻率是？","options":["每天","每週數次","偶爾","尚未使用"],"explanation":""},{"group":"AI 使用者大調查","type":"multiple","prompt":"你曾使用 AI 做哪些事？","options":["學習","寫作","程式","圖片","生活查詢","娛樂"],"explanation":""},{"group":"AI 使用者大調查","type":"single","prompt":"你最常在哪裡使用 AI？","options":["學校","家中","工作","其他"],"explanation":""},{"group":"AI 使用者大調查","type":"wordcloud","prompt":"用一個詞形容你眼中的 AI","options":[],"explanation":""},{"group":"AI 使用習慣檢視","type":"likert","prompt":"我會確認 AI 提供的資訊是否可靠","options":["非常不同意","不同意","普通","同意","非常同意"],"explanation":""},{"group":"AI 使用習慣檢視","type":"likert","prompt":"我能說明自己使用 AI 完成的內容","options":["非常不同意","不同意","普通","同意","非常同意"],"explanation":""},{"group":"AI 使用習慣檢視","type":"truefalse","prompt":"AI 回答很有自信，就代表一定正確。","options":["是","否"],"explanation":"錯誤。表達流暢不代表資訊可靠。"},{"group":"AI 賦能 PK 賽","type":"single","prompt":"面對陌生問題，你會先怎麼做？","options":["自己整理問題","直接請 AI 作答","找可信資料","與同學討論"],"explanation":""},{"group":"AI 賦能 PK 賽","type":"double","prompt":"使用 AI 時，哪種能力最重要？討論前後各投一次。","options":["提問","查證","創意","獨立判斷"],"explanation":""},{"group":"AI 賦能 PK 賽","type":"single","prompt":"哪種做法更能幫助學習？","options":["直接複製答案","先思考再請 AI 提供回饋","只看摘要"],"explanation":"先思考、再回饋，有助於保留主動學習。"},{"group":"AI 真假資訊偵探","type":"truefalse","prompt":"AI 產生的參考文獻可能不存在。","options":["是","否"],"explanation":"正確。應查詢原始來源。"},{"group":"AI 真假資訊偵探","type":"single","prompt":"收到 AI 提供的統計數據，第一步應該做什麼？","options":["直接轉傳","查找原始來源","看文字是否通順"],"explanation":"查找原始來源及發布日期。"},{"group":"AI 真假資訊偵探","type":"truefalse","prompt":"一張逼真的圖片一定是實際拍攝的。","options":["是","否"],"explanation":"錯誤。影像也可能經過生成或修改。"},{"group":"AI 真假資訊偵探","type":"single","prompt":"兩個來源說法不同，你應該怎麼辦？","options":["選自己喜歡的","比較證據與來源","交給 AI 決定"],"explanation":"比較證據、來源及研究方法。"},{"group":"AI 倫理紅綠燈","type":"traffic","prompt":"使用 AI 提供文章架構，再自行撰寫與查證。","options":["綠燈・可接受","黃燈・需要評估","紅燈・不適當"],"explanation":""},{"group":"AI 倫理紅綠燈","type":"traffic","prompt":"未經同意把同學的個人資料輸入 AI。","options":["綠燈・可接受","黃燈・需要評估","紅燈・不適當"],"explanation":""},{"group":"AI 倫理紅綠燈","type":"traffic","prompt":"使用 AI 協助作業，並依課程規範揭露使用方式。","options":["綠燈・可接受","黃燈・需要評估","紅燈・不適當"],"explanation":""},{"group":"AI 倫理紅綠燈","type":"traffic","prompt":"直接提交 AI 生成內容，卻聲稱完全是自己完成。","options":["綠燈・可接受","黃燈・需要評估","紅燈・不適當"],"explanation":""},{"group":"AI 使用宣言","type":"wordcloud","prompt":"未來使用 AI，我最想保留的能力是？","options":[],"explanation":""},{"group":"AI 使用宣言","type":"open","prompt":"寫下一句你自己的 AI 使用宣言。","options":[],"explanation":""}]$bank$::jsonb;
  activity jsonb;
  question jsonb;
  answer jsonb;
  result jsonb;
  idx integer := 0;
  voter text := repeat('b',64);
begin
  perform set_config('request.jwt.claims','{"sub":"11111111-1111-4111-8111-111111111111","role":"authenticated"}',true);
  activity := public.ai_live('create',jsonb_build_object('title','預載題庫回歸測試','bank',bank));
  perform public.ai_live('join',activity||jsonb_build_object('nickname','海豚0001','voter',voter));
  for question in select value from jsonb_array_elements(bank) loop
    perform public.ai_live('control',activity||jsonb_build_object('action','open','index',idx));
    answer := case when question->>'type' in ('wordcloud','open') then '"先查原始來源"'::jsonb
                   when question->>'type'='multiple' then '[0,1]'::jsonb else '[0]'::jsonb end;
    result := public.ai_live('vote',activity||jsonb_build_object('index',idx,'phase',1,'voter',voter,'answer',answer));
    if result->>'duplicate' is distinct from 'false' then raise exception 'Vote failed at %',idx; end if;
    perform public.ai_live('control',activity||'{"action":"reveal"}');
    result := public.ai_live('screen',activity);
    if (result->>'submitted')::int is distinct from 1 then raise exception 'Turnout error at %',idx; end if;
    if (result->>'total')::int is distinct from (case when question->>'type' in ('wordcloud','open') then 0 else 1 end) then raise exception 'Approval error at %',idx; end if;
    idx := idx + 1;
  end loop;
  if jsonb_array_length(public.ai_live('export',activity)) <> jsonb_array_length(bank) then raise exception 'Incomplete export'; end if;
end $test$;
select 'PASS: preset bank, 20 questions, eight types, turnout, approval and export' as result;
rollback;
