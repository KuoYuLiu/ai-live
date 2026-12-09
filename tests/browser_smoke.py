from playwright.sync_api import sync_playwright
import json
bank=json.load(open('questions.json'))
s=dict(index=-1,phase=1,open=False,reveal=False,title='課堂演練',size=20,bank=bank,pending=[],player_count=1,submitted=0,players=['星星0001'],nickname='星星0001',answered=False,question=None)
def handle(route):
 req=route.request
 if req.method=='OPTIONS': route.fulfill(status=204,headers={'Access-Control-Allow-Origin':'*','Access-Control-Allow-Headers':'*'});return
 p=req.post_data_json
 if '/auth/' in req.url: data=dict(access_token='test',refresh_token='test')
 else:
  op=p['op'];arg=p['p'];data=s
  if op=='list':data=[dict(code='123456789A',title='課堂演練')]
  elif op=='control':
   if arg['action']=='open':s.update(index=arg['index'],question=bank[arg['index']],open=True,reveal=False,answered=False)
   elif arg['action']=='reveal':s.update(open=False,reveal=True,counts=[dict(label='每天',count=1)],total=1)
   data={'ok':True}
  elif op=='vote':s.update(answered=True,submitted=1);data={'ok':True}
 route.fulfill(json=data,headers={'Access-Control-Allow-Origin':'*'})
with sync_playwright() as pw:
 browser=pw.chromium.launch(executable_path=__import__('shutil').which('google-chrome'),args=['--no-sandbox'])
 ctx=browser.new_context(viewport={'width':1280,'height':720});ctx.route('https://*.supabase.co/**',handle)
 p=ctx.new_page();errs=[];p.on('pageerror',lambda e:errs.append(str(e)))
 p.goto('http://localhost:8765/?role=host');p.fill('#email','class@example.test');p.fill('#password','example');p.click('#login button');p.click('[data-code]')
 p.locator('.qrbox svg').wait_for(timeout=5000)
 assert p.locator('#pending').is_hidden()
 p.click('#start');p.locator('.option-grid').wait_for()
 st=ctx.new_page();st.set_viewport_size({'width':390,'height':844});st.goto('http://localhost:8765/?role=student&code=123456789A');st.locator('.choice').first.click();st.click('#vote button');st.get_by_text('已成功提交',exact=False).wait_for()
 p.click('#finish');p.locator('.barrow').wait_for();p.click('#next');p.get_by_role('heading',name=bank[1]['prompt']).wait_for()
 assert p.url.endswith('?role=host') and not errs,errs
 print('PASS Chromium 1280x720 host lobby, QR, start, results, next without navigation; 390x844 student vote. Mock HTTP transport.')
