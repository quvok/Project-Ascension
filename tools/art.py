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
    page=parse(session.get(link,timeout=25)) if False else None
    if link:
        from playwright.sync_api import sync_playwright
        with sync_playwright() as pw:
            browser=pw.chromium.launch(executable_path='/usr/bin/google-chrome')
            tab=browser.new_page(accept_downloads=True)
            page=parse(session.get(link,timeout=25))
            for ck in session.cookies:
                tab.context.add_cookies([dict(name=ck.name,value=ck.value,domain=ck.domain,path=ck.path)])
            tab.route(link,lambda route:route.fulfill(status=200,content_type='text/html',body=str(page)))
            tab.goto(link,wait_until='load')
            a=next(x for x in page.select('a.download_btn[data-upload_id]') if 'MedievalVillageKit_Godot_0.3.0' in x.parent.get_text() or '[Standard]' in x.parent.get_text())
            tab.wait_for_timeout(1200)
            with tab.expect_download(timeout=25000) as event:
                tab.locator('a.download_btn[data-upload_id="'+a['data-upload_id']+'"]').first.evaluate('a=>a.click()')
            path='art-cache/pack'+str(packs.index(pack))+'.zip'
            event.value.save_as(path)
            browser.close()
            return zipfile.ZipFile(path)
import time, pathlib, json, struct
from concurrent.futures import ThreadPoolExecutor
def obtain(i):
    path='art-cache/pack%d.zip'%i
    if zipfile.is_zipfile(path): return zipfile.ZipFile(path)
    return files(packs[i])
def doc(z,p):
    data=z.read(p)
    if data[:4]==b'glTF': data=data[20:20+struct.unpack_from('<I',data,12)[0]]
    return json.loads(data)
def scan(i):
    try:
        z=obtain(i)
        print('PACK',i,len(z.namelist()))
        if i==0:
            t=z.read('MedievalVillageKit_Godot/kit/structures/Inn.tscn').decode()
            print('ITEM',t[t.index('[node'):t.index('[node')+850].replace('\n',' '))
            print('ITEM',z.read('MedievalVillageKit_Godot/kit/materials/M_VK_Leaves.tres')[:650].decode().replace('\n',' '))
            print('ITEM',z.read('MedievalVillageKit_Godot/kit/structures/Inn.tscn')[:600].decode().replace('\n',' '))
            print('ITEM',str(doc(z,next(n for n in z.namelist() if n.endswith('Tree_Oak_A.glb')))['materials'])[:550])
        for p in z.namelist():
            if '__MACOSX' in p: continue
            if i in (2,3,4) and (p.endswith(('Tree_Oak_A.glb','Boat_Fishing.glb','Male_Ranger.gltf','UAL1_Standard.glb','Male_Regular.gltf','Male_Regular.glb','MarketStall.glb'))):
                d=doc(z,p)
                print('DATA',i,p,[m.get('name') for m in d.get('meshes',[])][:16], [m.get('name') for m in d.get('materials',[])][:8],[m.get('uri','')[:50] for m in d.get('images',[])][:6], [m.get('name') for m in d.get('nodes',[])][:10],[m.get('name') for m in d.get('animations',[])][:60])
            if i==3 and p.endswith(('.gltf','.glb')): print("FILE",p)
    except Exception as e: print('INFO',i,type(e).__name__)
if __name__=='__main__':
    os.makedirs('art-cache',exist_ok=True)
    with ThreadPoolExecutor(2) as pool: list(pool.map(scan,[0,4,2,3]))
