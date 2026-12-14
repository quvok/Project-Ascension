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
        from urllib.parse import urlparse
        print("PROBE",pack,list(a.attrs.keys()),str(a["href"])[:10],urlparse(link).path.split('/')[1:2])
        r=session.post(link.split('?')[0]+'/file/'+a['data-upload_id'],headers={'Referer':link,'X-Requested-With':'XMLHttpRequest'},data={'csrf_token':page.select_one('meta[name=csrf_token]')['value']},timeout=40)
        r.raise_for_status()
        data=session.get(r.json()['url'],timeout=150)
        data.raise_for_status()
        return zipfile.ZipFile(io.BytesIO(data.content))
def run(i):
    try:
        z=files(packs[i])
        paths=[p for p in z.namelist() if p.lower().endswith(('.glb','.gltf','.fbx','.png','.tscn','.res','.tres')) and not '__MACOSX' in p]
        print('PACK',i,len(paths),paths[:3])
        for path in paths: print('ENTRY'+str(i),path)
    except Exception as e: print('INFO',i,type(e).__name__,getattr(getattr(e,'response',None),'status_code',None),e.__traceback__.tb_next.tb_lineno if e.__traceback__.tb_next else e.__traceback__.tb_lineno)
from concurrent.futures import ThreadPoolExecutor
with ThreadPoolExecutor(3) as pool: list(pool.map(run,range(5)))
