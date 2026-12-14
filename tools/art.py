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
for i in [3,2,4,0]:
    z=obtain(i)
    for p in z.namelist():
        if p.endswith(('Superhero_Male_FullBody.gltf','Male_Ranger.gltf','Male_Peasant.gltf','UAL1_Standard.glb','Hair_Buzzed.gltf','Tree_Oak_A.glb')) and '/Legacy/' not in p:
            d=doc(z,p)
            print("ITEM",p,[n.get('name') for n in d.get('meshes',[])],[(a['name'],a.get('translation'),a.get('scale')) for a in d['nodes'] if 'mesh' in a or a.get('name') in ['Head','pelvis','root']][:6], [a.get('uri','') for a in d.get('images',[])][:5])
            print('ITEM',[(a.get('min'),a.get('max')) for a in d['accessors'] if a['type']=='VEC3' and 'min' in a][:3],list(d['meshes'][0]['primitives'][0]['attributes']))
