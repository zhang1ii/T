extends RefCounted
# Small local journal, with a rotating previous generation. Album images are
# saved separately. The photograph selected for the cafe always stays pinned.
const LIMIT=24
const BASE="user://white_sail/"
var base=BASE
var ok=true
var read_only=false
var recovered=false
var chapter=0
var farewell=0
var visited=0
var bag={}
var book=preload("res://fish_book.gd").new()
var meals=0
var coffees=0
var first_day=true
var place=-1
var tern=false
var target=0
var sunset=false
var film=[]
var gift=""
var choice=0
var visits=0
var species=false
var prop=false
var stub=false
var cache={}
var initialized=false
var serial=0
var actor_notes=0
var family=""
func start(dry=false,folder=BASE):
 base=folder
 read_only=dry
 if dry:return
 ok=DirAccess.make_dir_recursive_absolute(base)==OK
 if not ok:return
 var path=base+"voyage.json"
 if read(path):return
 if read(path+".next") or read(path+".prev"):
  recovered=true
  return
 for f in [path,path+".prev",path+".next"]:
  if FileAccess.file_exists(f):
   ok=false
   break
func valid_number(n,a,b):
 return (n is float or n is int) and n==floor(n) and n>=a and n<=b

func read(path)->bool:
 if not FileAccess.file_exists(path):return false
 var json=JSON.new()
 if json.parse(FileAccess.get_file_as_string(path))!=OK:return false
 var d=json.data
 if not d is Dictionary or d.get("v")!=1:return false
 for e in [["chapter",0,4],["place",-1,2],["visited",0,7],["target",0,2],["visits",0,10000000],["meal",0,10000000],["coffee",0,10000000],["choice",0,2],["serial",0,100000000]]:
  if not valid_number(d.get(e[0]),e[1],e[2]):return false
 if not d.get("film") is Array or d.film.size()>LIMIT or not d.get("gift") is String or not d.get("sunset") is bool:return false
 var photos=[]
 for row in d.film:
  if not row is Dictionary or not row.get("file") is String or not row.get("text") is String:return false
  if row.file!=row.file.get_file() or not row.file.begins_with("bay_") or not row.file.ends_with(".jpg") or not row.file.is_valid_filename():return false
  if not row.get("tower") is bool or not row.get("gold") is bool:return false
  if FileAccess.file_exists(base+row.file):photos.append(row)
 bag.clear()
 var stored=d.get("bag",{})
 if stored is Dictionary:
  for key in stored:
   if valid_number(stored[key],1,100000000):bag[key]=int(stored[key])
 book.restore(d.get("catches",[]),bag)
 film=photos
 chapter=int(d.chapter)
 place=int(d.place)
 tern=place>0 and d.get("tern",false)==true
 visited=int(d.visited)
 target=int(d.target)
 visits=int(d.visits)
 meals=int(d.meal)
 coffees=int(d.coffee)
 choice=int(d.choice)
 serial=int(d.serial)
 actor_notes=int(d.get("notes",0)) if valid_number(d.get("notes"),0,255) else 0
 sunset=d.sunset
 species=d.get("species",false)==true
 var memory=d.get("family","")
 if memory is String and film.any(func(r):return r.file==memory):family=memory
 gift=d.gift if film.any(func(r):return r.file==d.gift and r.tower) else ""
 if chapter==2 and qualifying()==-1:chapter=1
 initialized=true
 return true
func persist():
 if read_only:return true
 if not ok:return false
 var path=base+"voyage.json"
 var out={"tern":tern,"bag":bag,"catches":book.entries,"v":1,"chapter":chapter,"place":place,"visited":visited,"target":target,"visits":visits,"meal":meals,"coffee":coffees,"film":film,"gift":gift,"choice":choice,"sunset":sunset,"species":species,"serial":serial,"notes":actor_notes,"family":family}
 var fh=FileAccess.open(path+".next",FileAccess.WRITE)
 if fh==null:
  ok=false
  return false
 fh.store_string(JSON.stringify(out))
 fh.flush()
 ok=fh.get_error()==OK
 fh.close()
 if not ok:return false
 if FileAccess.file_exists(path):
  var bak=path+".broken" if recovered else path+".prev"
  ok=DirAccess.rename_absolute(path,bak)==OK
  if not ok:return false
 ok=DirAccess.rename_absolute(path+".next",path)==OK
 if ok:recovered=false
 return ok
func journal(nav,evening):
 sunset=evening
 if nav.target<3:target=nav.target
 # At sea the last safe berth remains the return point.
 if nav.moored>=0:
  place=nav.moored
  tern=nav.tern
 return persist()
func land(n):
 place=n
 visited|=1<<n
 visits+=1
func qualifying():
 for i in film.size():
  if film[i].tower:return i
 return -1
func photo(file):
 if file=="":return null
 if cache.has(file):return cache[file]
 if read_only or not FileAccess.file_exists(base+file):return null
 var image=Image.load_from_file(base+file)
 if image==null or image.is_empty():return null
 image.generate_mipmaps()
 var texture=ImageTexture.create_from_image(image)
 if cache.size()>5:cache.clear()
 cache[file]=texture
 return texture
func take(image,title,golden,is_tower,pod,portrait=false):
 if not ok and not read_only:return false
 if image==null or image.is_empty():return false
 var key=""
 while true:
  serial+=1
  key="bay_%07d.jpg"%serial
  if read_only or not FileAccess.file_exists(base+key):break
 var w=image.get_width()
 var h=image.get_height()
 var framesize=Vector2i(mini(w,roundi(h*16./9.)),mini(h,roundi(w*9./16.)))
 var img=image.get_region(Rect2i((Vector2i(w,h)-framesize)/2,framesize))
 if img.get_width()>1920:img.resize(1920,1080,Image.INTERPOLATE_LANCZOS)
 if not read_only and img.save_jpg(base+key,.949)!=OK:return false
 img.generate_mipmaps()
 if cache.size()>5 and not read_only:cache.clear()
 cache[key]=ImageTexture.create_from_image(img)
 var shot={"file":key,"gold":golden,"text":title,"tower":is_tower,"pod":pod,"portrait":portrait}
 film.push_front(shot)
 if pod:species=true
 if portrait:
  family=key
  actor_notes=3
 if is_tower and chapter==1:chapter=2
 if film.size()>LIMIT:
  # Roll the displayed pages. Old user photos remain in the local album folder.
  var keep=qualifying()
  for j in range(film.size()-1,-1,-1):
   if film[j].file!=gift and film[j].file!=family and j!=keep:
    cache.erase(film[j].file)
    film.remove_at(j)
    break
 return true
func choose(k):
 if k<0 or k>=film.size() or not film[k].tower:return false
 gift=film[k].file
 return true

