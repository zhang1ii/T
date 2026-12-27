# Small set of Poly Haven CC0 assets selected for the playable wharf.
# Run with the project as the current directory. The game never accesses the network.
import requests, json, pathlib, concurrent.futures as cf, time, sys, os, hashlib
root=pathlib.Path('美术源文件/素材库')
meta=pathlib.Path('.godot/qa/ph')
meta.mkdir(exist_ok=True)
ua={'User-Agent':'DriftownMana/1.0 (desktop game environmental art source selection)'}
def fetch(k):
 path=meta/(k+'.json')
 if not path.exists():
  r=requests.get('https://api.polyhaven.com/files/'+k,headers=ua,timeout=22)
  r.raise_for_status()
  path.write_bytes(r.content)
 return json.loads(path.read_bytes())

import re
materials={
 'coast_sand_04':('strand','2k'),
 'damp_beach_sand':('tideline','2k'),
 'leafy_grass':('yard','2k'),
 'palm_tree_bark':('husk','2k'),
 'rock_face_04':('basalt','2k'),
 'aerial_grass_rock':('canopy','2k'),
 'distressed_painted_planks':('paint','2k'),
 'weathered_plank_siding':('shingles','2k'),
 'reed_roof_04':('reed','2k'),
 'rusty_corrugated_iron':('iron','2k'),
}
models={k:'1k' for k in ['anthurium_botany_01','fern_02','calathea_orbifolia_01','pachira_aquatica_01','shrub_02','periwinkle_plant','rock_moss_set_01','rock_07','rock_face_01','wooden_crate_01','plastic_crate_02','metal_toolbox','Barrel_02','lambis_shell','painted_wooden_chair_01','tool_cart','bananas']}
out=pathlib.Path('assets/island')
out.mkdir(parents=True,exist_ok=True)
root.mkdir(parents=True,exist_ok=True)
def matches(p,info):
 return p.is_file() and p.stat().st_size==info['size'] and hashlib.md5(p.read_bytes()).hexdigest()==info['md5']
def download(t):
 dest,info=t
 if matches(dest,info):return
 if not info['url'].startswith('https://dl.polyhaven.org/file/ph-assets/'):raise ValueError(info['url'])
 dest.parent.mkdir(parents=True,exist_ok=True)
 for trial in range(3):
  try:
   with requests.get(info['url'],headers=ua,timeout=(12,58)) as req:
    req.raise_for_status()
    data=req.content
   if len(data)!=info['size'] or hashlib.md5(data).hexdigest()!=info['md5']:raise ValueError('incomplete file '+str(len(data))+' bytes')
   dest.write_bytes(data)
   return
  except Exception as e:
   if trial==2:
    print('FAIL',str(dest),str(e),flush=True)
    return
   time.sleep(trial+1)
def manifest(k):
 try:
  d=fetch(k)
  tasks=[]
  if k in models:
   res=models[k]
   src=d['gltf'][res]['gltf']
   tasks.append((root/k/(k+'.gltf'),src))
   for subpath,info in src['include'].items():
    assert '..' not in subpath and not pathlib.Path(subpath).is_absolute()
    tasks.append((root/k/subpath,info))
   for name in d:
    if name.lower().endswith(('alpha','opacity')):
     info=d[name][res]['jpg']
     tasks.append((root/k/'textures'/(name.lower()+'.jpg'),info))
  else:
   alias,res=materials[k]
   for tag,slot in [('Diffuse','color'),('nor_gl','normal'),('arm','arm')]:
    ext='jpg' if 'jpg' in d[tag][res] else 'png'
    tasks.append((out/(alias+'_'+slot+'.'+ext),d[tag][res][ext]))
  return tasks
 except Exception as e:
  print('FAIL index',k,str(e),flush=True)
  return []
if __name__=='__main__':
 keys=sys.argv[1:] or list(materials)+list(models)
 with cf.ThreadPoolExecutor(5) as pool:
  collection=list(pool.map(manifest,keys))
  allfiles=sum(collection,[])
  print('FILES',len(allfiles),'MB',round(sum(t[1]['size'] for t in allfiles)/1e6,1),flush=True)
  list(pool.map(download,allfiles))
 for k,files in zip(keys,collection):
  print(k,len(files),round(sum(t[1]['size'] for t in files)/1e6,1),'MB', [str(t[0]) for t in files if not matches(*t)],flush=True)

