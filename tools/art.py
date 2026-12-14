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
        print('AVAILABLE',a.parent.get_text(' ',strip=True)[:110],a.parent.parent.get_text(' ',strip=True)[:100])
for pack in packs:
    try: files(pack)
    except Exception as e: print('INFO',pack,type(e).__name__,getattr(getattr(e,'response',None),'status_code',None))
