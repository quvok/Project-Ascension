"""Download pinned CC0 models for the static Pages build. No third-party code is run."""
import json, hashlib, concurrent.futures, pathlib, urllib.request, urllib.parse, time, base64, posixpath, struct

packs = ["https://raw.githubusercontent.com/KayKit-Game-Assets/KayKit-Character-Pack-Adventures-1.0/672074b73ba276876a19e8816ecdc5241817ab47/","https://raw.githubusercontent.com/KayKit-Game-Assets/KayKit-Dungeon-Remastered-1.0/b0ca9bd96a8072ab36a3a5464f00ed1e06a16d07/","https://raw.githubusercontent.com/KayKit-Game-Assets/KayKit-Medieval-Hexagon-Pack-1.0/84fa4e91af6a88989be7c99e0891cede11f2ca38/"]
out = pathlib.Path('_site/models')
out.mkdir(parents=True,exist_ok=True)
def get(i,path):
    url=packs[i]+urllib.parse.quote(path)
    for count in range(4):
        try:
            with urllib.request.urlopen(url,timeout=45) as f:
                return f.read()
        except Exception:
            if count==3: raise
            time.sleep(2**count)

models={
  "Barbarian": [
    0,
    "addons/kaykit_character_pack_adventures/Characters/gltf/Barbarian.glb"
  ],
  "Knight": [
    0,
    "addons/kaykit_character_pack_adventures/Characters/gltf/Knight.glb"
  ],
  "Mage": [
    0,
    "addons/kaykit_character_pack_adventures/Characters/gltf/Mage.glb"
  ],
  "Rogue": [
    0,
    "addons/kaykit_character_pack_adventures/Characters/gltf/Rogue.glb"
  ],
  "Rogue_Hooded": [
    0,
    "addons/kaykit_character_pack_adventures/Characters/gltf/Rogue_Hooded.glb"
  ],
  "pillar_decorated": [
    1,
    "addons/kaykit_dungeon_remastered/Assets/gltf/pillar_decorated.gltf.glb"
  ],
  "wall_arched": [
    1,
    "addons/kaykit_dungeon_remastered/Assets/gltf/wall_arched.gltf.glb"
  ],
  "torch_lit": [
    1,
    "addons/kaykit_dungeon_remastered/Assets/gltf/torch_lit.gltf.glb"
  ],
  "chest_gold": [
    1,
    "addons/kaykit_dungeon_remastered/Assets/gltf/chest_gold.glb"
  ],
  "barrel_small_stack": [
    1,
    "addons/kaykit_dungeon_remastered/Assets/gltf/barrel_small_stack.gltf.glb"
  ],
  "floor_tile_large": [
    1,
    "addons/kaykit_dungeon_remastered/Assets/gltf/floor_tile_large.gltf.glb"
  ],
  "wall": [
    1,
    "addons/kaykit_dungeon_remastered/Assets/gltf/wall.gltf.glb"
  ],
  "banner_blue": [
    1,
    "addons/kaykit_dungeon_remastered/Assets/gltf/banner_blue.gltf.glb"
  ],
  "table_long_decorated_A": [
    1,
    "addons/kaykit_dungeon_remastered/Assets/gltf/table_long_decorated_A.gltf.glb"
  ],
  "building_blacksmith_red": [
    2,
    "addons/kaykit_medieval_hexagon_pack/Assets/gltf/buildings/red/building_blacksmith_red.gltf"
  ],
  "building_home_A_red": [
    2,
    "addons/kaykit_medieval_hexagon_pack/Assets/gltf/buildings/red/building_home_A_red.gltf"
  ],
  "building_home_B_blue": [
    2,
    "addons/kaykit_medieval_hexagon_pack/Assets/gltf/buildings/blue/building_home_B_blue.gltf"
  ],
  "building_tavern_red": [
    2,
    "addons/kaykit_medieval_hexagon_pack/Assets/gltf/buildings/red/building_tavern_red.gltf"
  ],
  "building_church_blue": [
    2,
    "addons/kaykit_medieval_hexagon_pack/Assets/gltf/buildings/blue/building_church_blue.gltf"
  ],
  "building_market_green": [
    2,
    "addons/kaykit_medieval_hexagon_pack/Assets/gltf/buildings/green/building_market_green.gltf"
  ],
  "building_well_blue": [
    2,
    "addons/kaykit_medieval_hexagon_pack/Assets/gltf/buildings/blue/building_well_blue.gltf"
  ],
  "tree_single_A": [
    2,
    "addons/kaykit_medieval_hexagon_pack/Assets/gltf/decoration/nature/tree_single_A.gltf"
  ],
  "tree_single_B": [
    2,
    "addons/kaykit_medieval_hexagon_pack/Assets/gltf/decoration/nature/tree_single_B.gltf"
  ],
  "rock_single_A": [
    2,
    "addons/kaykit_medieval_hexagon_pack/Assets/gltf/decoration/nature/rock_single_A.gltf"
  ],
  "tent": [
    2,
    "addons/kaykit_medieval_hexagon_pack/Assets/gltf/decoration/props/tent.gltf"
  ]
}
def build(item):
    key,(i,path)=item
    blob=get(i,path)
    if blob[:4]==b'glTF':
        length=struct.unpack_from('<I',blob,12)[0]
        doc=json.loads(blob[20:20+length])
        assert all(not a.get('uri') or a['uri'].startswith('data:') for a in doc.get('images',[])+doc.get('buffers',[]))
    else:
        doc=json.loads(blob)
        for obj in doc.get('images',[])+doc.get('buffers',[]):
            uri=obj.get('uri')
            if not uri or uri.startswith('data:'):continue
            dep=posixpath.normpath(posixpath.join(posixpath.dirname(path),urllib.parse.unquote(uri)))
            assert not dep.startswith('..')
            data=get(i,dep)
            mime='image/png' if dep.lower().endswith('.png') else 'application/octet-stream'
            obj['uri']='data:'+mime+';base64,'+base64.b64encode(data).decode()
        blob=json.dumps(doc,separators=(',',':')).encode()
    (out/(key+'.glb')).write_bytes(blob)
    print(key,len(blob),[a.get('name') for a in doc.get('animations',[])][:80])
    return key,dict(url=packs[i]+urllib.parse.quote(path),sha256=hashlib.sha256(blob).hexdigest())
with concurrent.futures.ThreadPoolExecutor(5) as pool:
    manifest=dict(pool.map(build,models.items()))
(out/'credits.json').write_text(json.dumps({'artist':'Kay Lousberg / KayKit','license':'CC0 1.0','models':manifest},indent=2))
