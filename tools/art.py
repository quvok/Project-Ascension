import subprocess,sys
subprocess.run([sys.executable,'-m','pip','install','-q','playwright'],check=True)
import requests,zipfile,io,os,re
from bs4 import BeautifulSoup
packs=['algumacoisaqq.itch.io/medieval-village-dungeon-kit','quaternius.itch.io/stylized-nature-megakit','quaternius.itch.io/modular-character-outfits-fantasy','quaternius.itch.io/universal-base-characters','quaternius.itch.io/universal-animation-library']
def files(pack):
    site='https://'+pack
    session=requests.Session()
    def parse(r):
        r.raise_for_status()
        return BeautifulSoup(r.content,'html.parser')
    page=parse(session.get(site,timeout=25))
    token=page.select_one('meta[name=csrf_token]')['value']
    resp=session.post(site+'/download_url',data={'csrf_token':token},headers={'Referer':site},timeout=30)
    resp.raise_for_status()
    link=resp.json()['url']
    page=parse(session.get(link,timeout=25))
    for a in page.select('a.download_btn[data-upload_id]'):
        name=a.parent.get_text(' ',strip=True)
        if 'MedievalVillageKit_Godot_0.3.0' not in name and '[Standard]' not in name: continue
        from playwright.sync_api import sync_playwright
        with sync_playwright() as pw:
            browser=pw.chromium.launch(executable_path='/usr/bin/google-chrome')
            tab=browser.new_page(accept_downloads=True)
            tab.goto(link,wait_until='load')
            print("PROBE",pack,tab.title()[:50],tab.locator('a.download_btn').count())
            tab.wait_for_timeout(1200)
            with tab.expect_download(timeout=25000) as event:
                tab.locator('a.download_btn[data-upload_id="'+a['data-upload_id']+'"]').first.evaluate('a=>a.click()')
            path='pack'+str(packs.index(pack))+'.zip'
            event.value.save_as(path)
            browser.close()
            return zipfile.ZipFile(path)
def run(i):
    try:
        z=files(packs[i])
        paths=[p for p in z.namelist() if p.lower().endswith(('.glb','.gltf','.fbx','.png','.tscn','.res','.tres')) and not '__MACOSX' in p]
        print('PACK',i,len(paths),paths[:3])
        for path in paths: print('ENTRY'+str(i),path)
    except Exception as e: print('INFO',i,type(e).__name__,str(e).split(':')[0][:35],getattr(getattr(e,'response',None),'status_code',None),e.__traceback__.tb_next.tb_lineno if e.__traceback__.tb_next else e.__traceback__.tb_lineno)
from concurrent.futures import ThreadPoolExecutor
with ThreadPoolExecutor(3) as pool: list(pool.map(run,range(5)))
