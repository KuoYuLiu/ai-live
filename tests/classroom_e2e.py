"""Exercise the real UI with an isolated Supabase Auth, REST, and PostgreSQL."""
import csv
import io
import json
import os
import shutil
from pathlib import Path
from urllib.parse import urlsplit

from playwright.sync_api import sync_playwright, expect

base = 'http://127.0.0.1:8765/'
bank = json.loads(Path('questions.json').read_text())
with sync_playwright() as pw:
    browser = pw.chromium.launch(executable_path=shutil.which('google-chrome'), args=['--no-sandbox'])
    host_context = browser.new_context(viewport={'width': 1280, 'height': 720})
    student_context = browser.new_context(viewport={'width': 390, 'height': 844})

    def isolated_rpc(route):
        original = urlsplit(route.request.url)
        destination = os.environ['TEST_URL'] + original.path
        if original.query:
            destination += '?' + original.query
        headers = dict(route.request.headers, apikey=os.environ['TEST_KEY'])
        reply = route.fetch(url=destination, headers=headers)
        route.fulfill(response=reply)

    for context in (host_context, student_context):
        context.route('https://*.supabase.co/**', isolated_rpc)
    host = host_context.new_page()
    host.goto(base+'?role=host')
    host.locator('#email').fill(os.environ['LOAD_EMAIL'])
    host.locator('#password').fill(os.environ['LOAD_PASSWORD'])
    host.locator('#login button').click()
    host.locator('#create').wait_for()
    host.locator('#file').set_input_files('questions.json')
    expect(host.locator('#visualbank details')).to_have_count(20)
    with host.expect_download() as download:
        host.locator('#savebank').click()
    assert json.loads(Path(download.value.path()).read_text()) == bank
    host.locator('#create').click()
    join = host.get_by_role('link', name='學生加入連結').get_attribute('href')
    student = student_context.new_page()
    student.goto(join)
    student.locator('#digits').fill('1256')
    student.locator('#nickform button').click()
    expect(host.locator('.playerlist')).to_contain_text('星星1256', timeout=12000)
    host.locator('#start').click()
    expect(student.locator('#vote')).to_be_visible(timeout=12000)
    student.locator('.choice').first.click()
    student.locator('#vote button').click()
    expect(student.get_by_text('✓ 已成功提交')).to_be_visible()
    host.locator('#finish').click()
    expect(host.locator('.barrow').first).to_contain_text('1 · 100%')
    host.locator('#next').click()
    expect(host.locator('#current h2')).to_have_text(bank[1]['prompt'])
    expect(student.locator('#vote')).to_be_visible(timeout=12000)
    student.locator('.choice').nth(0).click()
    student.locator('.choice').nth(1).click()
    student.locator('#vote button').click()
    expect(student.get_by_text('✓ 已成功提交')).to_be_visible()
    host.locator('#finish').click()
    expect(host.locator('.barrow').nth(1)).to_contain_text('1 · 100%')
    host.get_by_text('講者管理 · 題庫、審核與成果', exact=True).click()
    host.get_by_text('題庫與活動成果', exact=True).click()
    host.locator('#report').click()
    expect(host.locator('#reportarea')).to_contain_text('2 / 20')
    with host.expect_download() as download:
        host.locator('#export').click()
    rows = list(csv.reader(io.StringIO(Path(download.value.path()).read_text(encoding='utf-8-sig'))))
    assert len(rows) == 3 and rows[1][0:2] == ['1', '1'] and json.loads(rows[2][2]) == [0, 1]
    host.get_by_text('選題與進階控制', exact=True).click()

    def open_question(kind):
        index = next(i for i, item in enumerate(bank) if item['type'] == kind)
        host.locator('#questions button').nth(index).click()
        host.locator('#open').click()
        expect(host.locator('#current h2')).to_have_text(bank[index]['prompt'])
        expect(student.locator('#vote')).to_be_visible(timeout=12000)

    open_question('open')
    host.locator('#latejoin summary').click()
    expect(host.locator('#joininfo svg')).to_be_visible()
    expect(host.locator('#joininfo')).to_contain_text('星星1256')
    host.locator('#latejoin summary').click()
    student.locator('#answer').fill('先比對資料來源')
    student.locator('#vote button').click()
    expect(student.get_by_text('✓ 已成功提交')).to_be_visible()
    host.locator('#finish').click()
    expect(host.locator('#current')).to_contain_text('本輪有效回答 0 份')
    host.get_by_text('審核文字回答（投影前請先遮蔽畫面）', exact=True).click()
    host.locator('#pending').get_by_role('button', name='通過').click()
    expect(host.locator('#current')).to_contain_text('先比對資料來源')
    open_question('double')
    for round_index in (0, 1):
        if round_index:
            host.locator('#second').click()
            expect(student.locator('#vote')).to_be_visible(timeout=12000)
        student.locator('.choice').nth(round_index).click()
        student.locator('#vote button').click()
        expect(student.get_by_text('✓ 已成功提交')).to_be_visible()
        host.locator('#finish').click()
        expect(host.locator('.barrow').nth(round_index)).to_contain_text('1 · 100%')
    expect(host.locator('.barrow').first).to_contain_text('第一輪 1 票')
    host.locator('#sound').click()
    expect(host.locator('#sound')).to_contain_text('開')
    host.locator('#sound').click()
    expect(host.locator('#sound')).to_contain_text('關')
    assert host.url == base+'?role=host'
    browser.close()
    print('PASS real isolated host login, preset import/export, event creation, student join, single and multiple votes, reveal, next, report, CSV.')
