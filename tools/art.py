import subprocess,sys
subprocess.run([sys.executable,'-m','pip','install','-q','playwright','Pillow'],check=True)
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

def obtain(i):
    path='art-cache/pack%d.zip'%i
    if zipfile.is_zipfile(path): return zipfile.ZipFile(path)
    return files(packs[i])
def doc(z,p):
    data=z.read(p)
    if data[:4]==b'glTF': data=data[20:20+struct.unpack_from('<I',data,12)[0]]
    return json.loads(data)
from pathlib import Path
import math, posixpath, hashlib, base64, urllib.parse
from PIL import Image
out=Path('_site/models')
out.mkdir(parents=True,exist_ok=True)
def save(file,content):
    (out/file).write_bytes(content)
def glb(d,b):
    js=json.dumps(d,separators=(',',':')).encode()
    js+=b' '*(-len(js)%4)
    b+=b'\0'*(-len(b)%4)
    return struct.pack('<4sIIII',b'glTF',2,28+len(js)+len(b),len(js),0x4e4f534a)+js+struct.pack('<II',len(b),0x004e4942)+b
def binary(z,p):
    r=z.read(p)
    off=28+struct.unpack_from('<I',r,12)[0]
    return r[off:]
def texture(z,p,name):
    if (out/name).exists():return
    img=Image.open(io.BytesIO(z.read(p)))
    img.thumbnail((512,512))
    img.save(out/name)
def kit():
    z=obtain(0)
    index={Path(p).stem:p for p in z.namelist() if p.endswith(('.glb','.png','.tres'))}
    used=set()
    def piece(key,alias):
        if alias in used:return
        used.add(alias)
        p=index[key]
        d=doc(z,p)
        for m in d.get('materials',[]):
            name=m['name']
            src=z.read(index[name]).decode() if name in index else ''
            col=re.search(r'base_color = Color\(([0-9., e+-]+)\)',src)
            pbr=m.setdefault('pbrMetallicRoughness',{})
            if col:pbr['baseColorFactor']=[min(1.0,float(x)) for x in col[1].split(',')]
            tex=re.search(r'/textures/(\w+_BCA?)\.png',src)
            if tex and tex[1] in index:
                fn=tex[1]+'.png'
                texture(z,index[tex[1]],fn)
                ii=d.setdefault('images',[])
                tt=d.setdefault('textures',[])
                pbr['baseColorTexture']={'index':len(tt)}
                tt.append({'source':len(ii)})
                ii.append({'uri':fn})
                if '_BCA.' in fn:
                    m.update(alphaMode='MASK',alphaCutoff=.45,doubleSided=True)
            shade=name.lower()
            if 'baseColorTexture' not in pbr:
                if any(k in shade for k in ['wood','board','crate','plank','timber','oak','barrel']): pbr['baseColorFactor']=[.30,.135,.055,1]
                elif any(k in shade for k in ['roof','tile','shingle']): pbr['baseColorFactor']=[.24,.055,.033,1]
                elif 'cloth' in shade or 'canvas' in shade or 'awning' in shade:
                    pbr['baseColorFactor']=[.40,.035,.016,1] if 'red' in shade or alias=='market' else [.36,.24,.14,1]
                elif min(pbr.get('baseColorFactor',[1,1,1])[:3])>.66: pbr['baseColorFactor']=[.28,.25,.23,1]
            if 'roof' in key.lower() or 'shingle' in shade or 'slate' in shade:
                pbr['baseColorFactor']=[.32,.08,.048,1] if 'slate' not in shade else [.07,.12,.19,1]
            if 'Window' in name: m['emissiveFactor']=[.33,.16,.03]
            if alias in ['market','crate','cart','apothecary'] or 'Roof' in key: print('FINISH',alias,name,'baseColorTexture' in pbr)
        save(alias+'.glb',glb(d,binary(z,p)))
    for alias,key in mapping.items():piece('SM_'+key,alias)
    for name in ['Inn','GuardTower','Chapel','MerchantHouse','CornerHouse','Storehouse']:
        src=z.read('MedievalVillageKit_Godot/kit/structures/'+name+'.tscn').decode()
        ids=dict((b,a) for a,b in re.findall(r'path="res://kit/models/[^"]*/(\w+)\.glb" id="(\w+)"',src))
        lines=['[gd_scene format=3]']
        for k,v in ids.items():
            piece(v,v)
            lines.append('[ext_resource type="PackedScene" path="res://models/'+v+'.glb" id="'+k+'"]')
        lines.append('[node name="'+name+'" type="Node3D"]')
        count=0
        for line in src.split('[node ')[1:]:
            a=re.search(r'instance=ExtResource\("(\w+)"\)',line)
            if not a or a[1] not in ids:continue
            tr=re.search(r'transform = Transform3D\(([0-9., e+-]+)\)',line)
            lines.append('[node name="Piece%d" parent="." instance=ExtResource("%s")]'%(count,a[1]))
            if tr:lines.append(tr[0])
            count+=1
        assert count>0,name
        save(name+'.tscn','\n'.join(lines).encode())
    for key in ['T_VK_Cobble','T_VK_Planks','T_VK_Grass','T_VK_Dirt','T_VKI_Flagstone','T_VKI_DungeonFlag','T_VK_Water']:
        texture(z,index[key+'_BC'],key+'_BC.png')

mapping={"boat":"VK_Prop_Rowboat","fish":"VK_Boat_Fishing","crane":"VK_Harbour_Crane","winch":"VK_Harbour_Capstan","crate":"VK_Cargo_Crates","market":"VK_MarketStall_Fishmonger","stall":"VK_MarketStall_Scribe","tent":"VK_Tent_A","banner_blue":"VK_Banner_Pole","torch_lit":"VKI_Prop_Brazier","barrel_small_stack":"VK_Prop_BarrelStack","pillar_decorated":"VKI_Prop_Column_Ancient","dwarf":"VKI_Prop_Pillar_Dwarf_Full","statue":"VKI_Prop_Statue_Guardian","king":"VKI_Prop_Statue_DwarfKing","wall":"VKI_Wall_Ashlar_Plain_300_Full","arcade":"VKI_Wall_Ashlar_Arcade_300_Full","wall_arched":"VKI_Wall_Ashlar_Arch_300_Full","tree_single_A":"VK_Tree_Oak_A","tree_single_B":"VK_Tree_Oak_Autumn","pine":"VK_Tree_Pine_A","birch":"VK_Tree_Birch","rock_single_A":"VK_Rock_Cluster","fern":"VK_Plant_Fern","bush":"VK_Bush_Berry","grass":"VK_Plant_TallGrass","herb":"VK_Plant_GoblinHerb","grave":"VK_Grave_Cross","camp":"VK_Prop_Campfire","bones":"VKI_Prop_Skeleton_Fallen","coffin":"VKI_Prop_Sarcophagus","chest_gold":"VKI_Prop_Chest_Treasure","candles":"VKI_Prop_Candles_Floor","table_long_decorated_A":"VKI_Prop_Table_Trestle_150","cart":"VK_Prop_Wagon_Covered","spires":"VKI_Prop_Stalagmites","lamp":"VK_Prop_LampPost","apothecary":"VK_MarketStall_Apothecary","rope":"VK_Harbour_RopeCoils","cargo":"VK_Cargo_Bales","anchor":"VK_Harbour_Anchor","shrine":"VKI_Prop_Altar_Idol"}

def actors():
    cloth,base,anim=[obtain(i) for i in [2,3,4]]
    ap=next(p for p in anim.namelist() if p.endswith('/UAL1_Standard.glb'))
    clips=doc(anim,ap)
    adata=binary(anim,ap)
    for alias,z,filename in [
        ('man',base,'Superhero_Male_FullBody'),('woman',base,'Superhero_Female_FullBody'),
        ('hair',base,'Hair_Buzzed'),('locks',base,'Hair_Long'),
        ('ranger',cloth,'Male_Ranger'),('huntress',cloth,'Female_Ranger'),
        ('villager',cloth,'Male_Peasant'),('weaver',cloth,'Female_Peasant')]:
        path=next(p for p in z.namelist() if p.endswith('/'+filename+'.gltf') and '/Legacy/' not in p and '/Unity/' not in p and '/Origin at 0/' not in p and 'Godot' in p)
        d=doc(z,path)
        def local(uri):
            return posixpath.normpath(posixpath.join(posixpath.dirname(path),urllib.parse.unquote(uri)))
        buf=bytearray(z.read(local(d['buffers'][0]['uri'])))
        for img in d['images']:
            if 'uri' not in img:continue
            pp=local(img['uri'])
            if pp not in z.namelist():
                clean=lambda n:Path(n).stem.lower().replace('_png','').replace('superhero','regular')
                matches=[n for n in z.namelist() if clean(n)==clean(pp) and n.lower().endswith(('.png','.jpg'))]
                if not matches:
                    print('MISSING',pp,[Path(n).name for n in z.namelist() if n.lower().endswith('.png')][:32])
                    raise ValueError('texture name')
                pp=matches[0]
            name=Path(pp).stem+'.png'
            texture(z,pp,name)
            img['uri']=name
        def append(b):
            buf.extend(bytes(-len(buf)%4))
            v=len(d['bufferViews'])
            d['bufferViews'].append(dict(buffer=0,byteOffset=len(buf),byteLength=len(b)))
            buf.extend(b)
            return v
        def offset(acc):
            return d['bufferViews'][acc['bufferView']].get('byteOffset',0)+acc.get('byteOffset',0)
        if z==base and alias in ('man','woman'):
            # Retain head, neck and hands only. All displayed torsos are clothed.
            for mesh in d['meshes']:
                for prim in mesh['primitives']:
                    a=d['accessors'][prim['attributes']['POSITION']]
                    if a['min'][1]>1.45:continue
                    idx=d['accessors'][prim['indices']]
                    fmt={5123:'H',5125:'I'}[idx['componentType']]
                    source=struct.unpack_from('<%d%s'%(idx['count'],fmt),buf,offset(idx))
                    coords=list(struct.iter_unpack('<fff',buf[offset(a):offset(a)+a['count']*12]))
                    keep=[]
                    for i in range(0,len(source),3):
                        tri=source[i:i+3]
                        if all(coords[j][1]>1.49 or abs(coords[j][0])>.74 for j in tri):keep.extend(tri)
                    if not keep:continue
                    idx.update(count=len(keep),min=[min(keep)],max=[max(keep)],byteOffset=0,bufferView=append(struct.pack('<%d%s'%(len(keep),fmt),*keep)))
        names={n.get('name'):i for i,n in enumerate(d['nodes'])}
        d['animations']=[]
        copied={}
        def sample(i):
            if i not in copied:
                a=clips['accessors'][i].copy()
                v=clips['bufferViews'][a['bufferView']]
                start=v.get('byteOffset',0)
                a['bufferView']=append(adata[start:start+v['byteLength']])
                copied[i]=len(d['accessors'])
                d['accessors'].append(a)
            return copied[i]
        for c in clips['animations']:
            if c['name'] not in ['Walk_Loop','Idle_Loop','Hit_Chest','Spell_Simple_Shoot','Punch_Jab']: continue
            channels,samplers=[],[]
            for ch in c['channels']:
                t=ch['target']
                bone=clips['nodes'][t['node']].get('name')
                if bone not in names or t['path']=='scale':continue
                sampler=c['samplers'][ch['sampler']]
                channels.append(dict(sampler=len(samplers),target=dict(node=names[bone],path=t['path'])))
                samplers.append(dict(input=sample(sampler['input']),output=sample(sampler['output']),interpolation=sampler.get('interpolation','LINEAR')))
            assert channels
            d['animations'].append(dict(name=c['name'].replace('Walk_Loop','Walking'),channels=channels,samplers=samplers))
        d['buffers']=[dict(byteLength=len(buf))]
        save(alias+'.glb',glb(d,buf))
        if alias in ('ranger','huntress'):
            from copy import deepcopy
            variant=deepcopy(d)
            for m in variant['materials']:
                m['pbrMetallicRoughness']['baseColorFactor']=[1,.25,.16,1] if alias=='ranger' else [.4,.38,1,1]
                m['emissiveFactor']=[.09,.012,.006] if alias=='ranger' else [.03,.015,.12]
            save(('warden' if alias=='ranger' else 'mystic')+'.glb',glb(variant,buf))
        print('MODEL',alias,len(buf))
if __name__=='__main__':
    os.makedirs('art-cache',exist_ok=True)
    kit()
    actors()
    save('credits.json',json.dumps({'license':'CC0 1.0','artists':['algumacoisaqq','Quaternius'],'sources':['https://'+packs[i] for i in (0,2,3,4)],'files':{p.name:hashlib.sha256(p.read_bytes()).hexdigest() for p in out.glob('*') if p.is_file()}},indent=2).encode())
