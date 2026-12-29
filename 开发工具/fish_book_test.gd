extends SceneTree
const Diary=preload("res://diary.gd")
const Book=preload("res://fish_book.gd")
var errors=[]
var checks=0
func check(ok,label):
 checks+=1
 if not ok:errors.append(label)
func _initialize():
 if not OS.get_cmdline_user_args().has("sandbox"):
  quit(2)
  return
 var folder="user://fish_ledger_%d/"%Time.get_ticks_usec()
 var diary=Diary.new()
 diary.start(false,folder)
 diary.bag={"fish_silver":11,"old_item":7}
 diary.chapter=1
 diary.place=1
 diary.tern=true
 diary.target=2
 diary.coffees=4
 check(diary.persist(),"seed")
 var path=folder+"voyage.json"
 var json=JSON.parse_string(FileAccess.get_file_as_string(path))
 json.erase("catches")
 var file=FileAccess.open(path,FileAccess.WRITE)
 file.store_string(JSON.stringify(json))
 file.close()
 check(diary.read(path) and diary.book.entries.is_empty(),"legacy counts are not measurements")
 var p=Vector2(12.4,-42.8)
 var book=diary.book
 var a=book.land(diary.bag,{"id":"fish_silver","mm":210,"grams":85},"近岸",p,false)
 check(not a.first and not a.length_record and not a.weight_record and diary.bag.fish_silver==12,"legacy species")
 var b=book.land(diary.bag,{"id":"fish_silver","mm":211,"grams":80},"近岸",p,true)
 var c=book.land(diary.bag,{"id":"fish_silver","mm":209,"grams":87},"近岸",p,false)
 check(b.length_record and not b.weight_record and c.weight_record and not c.length_record,"independent PBs")
 var tie=book.land(diary.bag,{"id":"fish_silver","mm":211,"grams":87},"近岸",p,false)
 check(not tie.length_record and not tie.weight_record,"ties keep first holder")
 var first=book.land(diary.bag,{"id":"fish_amber","mm":820,"grams":7210},"琥珀流",p,true)
 check(first.first and first.name=="金背鰤" and first.rarity=="稀有" and first.time.length()==19,"new encounter")
 check(diary.persist(),"save")
 var reloaded=Diary.new()
 reloaded.start(false,folder)
 var page=reloaded.book.page(0)
 check(reloaded.ok and reloaded.initialized and reloaded.book.entries==book.entries,"roundtrip")
 check(page.longest==b and page.heaviest==c and page.all.size()==4,"records rebuilt")
 check(reloaded.chapter==1 and reloaded.place==1 and reloaded.tern and reloaded.coffees==4 and reloaded.target==2 and reloaded.bag.old_item==7,"other fields")
 var bad=c.duplicate()
 bad.grams="invalid"
 reloaded.book.restore([null,[],{},{"id":"unknown"},bad,b],diary.bag)
 check(reloaded.book.entries.size()==1 and reloaded.book.page(0).longest.mm==211,"bad optional rows isolated")
 var rng=RandomNumberGenerator.new()
 rng.seed=121
 for i in Book.KEYS.size():
  var bounds=Book.SIZES[i]
  var giants=0
  var ok=true
  for j in 500:
   var row=Book.measure(i,rng)
   var k=100.*row.grams/pow(row.mm*.1,3.)
   if row.mm<bounds[0]*10 or row.mm>bounds[1]*10 or absf(k/bounds[2]-1.)>.16:ok=false
   if Book.trophy(row):giants+=1
  check(ok and giants>0 and giants<70,"size distribution "+Book.KEYS[i])
 print("FISH BOOK ",checks," checks, ",errors.size()," issues ",errors)
 quit(errors.size())
