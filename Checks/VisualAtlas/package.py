"""Package technique-practice frames from `atlas works.json output full`. Run at project root."""
from pathlib import Path
import json,sys,shutil
from PIL import Image
from heart_outline import check_heart_outline
src=Path(sys.argv[1]);root=Path('Phone/Assets.xcassets');spec=json.loads(Path('Checks/VisualAtlas/works.json').read_text());review={}
def asset(name,ext):
 dest=root/(name+('.imageset' if ext in ['png','jpg'] else '.dataset'));dest.mkdir(exist_ok=True);f='cup.'+ext;key='images' if ext in ['png','jpg'] else 'data';(dest/'Contents.json').write_text(json.dumps({key:[{'filename':f,'idiom':'universal'}],'info':{'author':'xcode','version':1}},indent=2)+'\n');return dest/f
for work in spec:
 id=work['id'];s=src/id;proof=json.loads((s/'verification.json').read_text());assert proof['pixelIdenticalReplay'] and 89.99 <= proof['milkML'] <= 90;review[id]=proof
 if id in ('heart','twinheart'):check_heart_outline(s/'final.png', pair=id=='twinheart')
 dense=json.loads((s/'coach.json').read_text());assert dense['fps']==60 and dense['count']==len(dense['samples']);shutil.copyfile(s/'coach.json',asset('Coach_'+id,'json'))
 film=json.loads((s/'motion.json').read_text());n=film['count'];c=film['columns'];r=film['rows'];assert n==len(film['samples']);board=Image.new('RGB',(320*c,320*r));
 for i,v in enumerate(film['samples']):
  im=Image.open(s/f'F{i:03d}.png').convert('RGB');assert im.size==(320,320) and all(0<=v[k]<=1 for k in ('h','q','x','y','inputQ'));board.paste(im,(i%c*320,i//c*320))
 board.save(asset('Film_'+id,'jpg'),quality=94,subsampling=0);film['sourcePhaseStarts']=work['starts'];asset('Motion_'+id,'json').write_text(json.dumps(film,separators=(',',':')))
Path('Checks/VisualAtlas/render-check.json').write_text(json.dumps(review,indent=2)+'\n')
print('Verified synchronized motion atlases')
