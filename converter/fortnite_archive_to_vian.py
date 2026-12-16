"""Import the recovered GLB/OGG archive into the existing VI Emotes catalog.
Requires Python 3.11+, numpy==2.5.4 and ffmpeg on PATH. Run with --help.
Only playable animations with available audio are imported. Existing entries win.
"""
import argparse, hashlib, json, math, pathlib, re, struct, subprocess, unicodedata, wave, zipfile
import numpy as np
from rdr_to_vian import joaat
FPS=30; RATE=24000

def norm(s):
    return ''.join(c for c in unicodedata.normalize('NFKD',s).casefold() if c.isalnum() and not unicodedata.combining(c))

def source_aliases(meta):
    result=set()
    for section in meta.get('sections',[]):
        stem=section['Path'].split('.')[-1]
        stem=re.sub(r'^(?:Emote|Dance)_','',stem,flags=re.I)
        stem=re.sub(r'_(?:CMM|CWM|CFM|CWF|MM|FM)(?:_.*)?$','',stem,flags=re.I)
        stem=re.sub(r'_(?:Loop|Intro|Start|End|Idle|Static|Persistent)$','',stem,flags=re.I)
        if norm(stem):result.add(norm(stem))
    return result

def qm(a,b):
    av,bv=a[...,:3],b[...,:3];aw,bw=a[...,3:],b[...,3:]
    return np.concatenate((aw*bv+bw*av+np.cross(av,bv),aw*bw-np.sum(av*bv,axis=-1,keepdims=True)),axis=-1)

def qr(q,v):
    t=2*np.cross(q[...,:3],v);return v+q[...,3:]*t+np.cross(q[...,:3],t)

def unit(v):
    n=np.linalg.norm(v,axis=-1,keepdims=True)
    if np.any(n<1e-8):raise ValueError('Degenerate source bone/body frame')
    return v/n

class GLB:
    def __init__(self,b):
        magic,version,length=struct.unpack_from('<4sII',b)
        if magic!=b'glTF' or version!=2 or length!=len(b):raise ValueError('Invalid GLB')
        n=struct.unpack_from('<I',b,12)[0];self.d=json.loads(b[20:20+n]);self.bin=b[28+n:]
        self.nodes=self.d['nodes'];self.names={n.get('name',''):i for i,n in enumerate(self.nodes)}
        self.parents={child:i for i,n in enumerate(self.nodes)for child in n.get('children',[])}
    def acc(self,i):
        a=self.d['accessors'][i];v=self.d['bufferViews'][a['bufferView']]
        if a['componentType']!=5126 or v.get('byteStride'):raise ValueError('Only contiguous float32 archive accessors are supported')
        width={'SCALAR':1,'VEC3':3,'VEC4':4,'MAT4':16}[a['type']]
        return np.frombuffer(self.bin,dtype='<f4',count=a['count']*width,offset=v.get('byteOffset',0)+a.get('byteOffset',0)).reshape(-1,width).astype(np.float64)
    def fingerprint(self):
        h=hashlib.sha256()
        for c in sorted(self.d['animations'][0]['channels'],key=lambda c:(c['target']['node'],c['target']['path'])):
            s=self.d['animations'][0]['samplers'][c['sampler']]
            h.update(self.nodes[c['target']['node']].get('name','').encode());h.update(c['target']['path'].encode())
            h.update(self.acc(s['input']).tobytes());h.update(self.acc(s['output']).tobytes())
        return h.hexdigest()
    def world(self,times,animated=True):
        count=len(times);loc=[];rot=[];scale=[]
        for n in self.nodes:
            loc.append(np.tile(n.get('translation',[0,0,0]),(count,1)))
            rot.append(np.tile(n.get('rotation',[0,0,0,1]),(count,1)))
            scale.append(np.tile(n.get('scale',[1,1,1]),(count,1)))
        if animated:
            anim=self.d['animations'][0]
            for c in anim['channels']:
                s=anim['samplers'][c['sampler']];x=self.acc(s['input'])[:,0];v=self.acc(s['output'])
                if s.get('interpolation','LINEAR')!='LINEAR':raise ValueError('Unsupported interpolation')
                if np.any(np.diff(x)<=0):raise ValueError('Non-increasing animation time')
                j=np.clip(np.searchsorted(x,times,side='right')-1,0,len(x)-1);k=np.minimum(j+1,len(x)-1)
                a=v[j];b=v[k];u=np.clip((times-x[j])/np.maximum(x[k]-x[j],1e-12),0,1)[:,None]
                if c['target']['path']=='rotation':
                    b=np.where(np.sum(a*b,axis=1,keepdims=True)<0,-b,b);dot=np.clip(np.sum(a*b,axis=1,keepdims=True),-1,1)
                    theta=np.arccos(dot);den=np.maximum(np.sin(theta),1e-12)
                    value=unit(np.where(dot>.9995,a+(b-a)*u,(np.sin((1-u)*theta)*a+np.sin(u*theta)*b)/den))
                else:value=a+(b-a)*u
                target={'translation':loc,'rotation':rot,'scale':scale}[c['target']['path']];target[c['target']['node']]=value
        world={}
        def visit(i):
            if i in world:return world[i]
            if i in self.parents:
                p,q,s=visit(self.parents[i]);world[i]=(p+qr(q,loc[i]*s),unit(qm(q,rot[i])),s*scale[i])
            else:world[i]=(loc[i],unit(rot[i]),scale[i])
            return world[i]
        # glTF Y-up -> VI/RAGE Z-up, right-handed.
        axis=np.array([math.sqrt(.5),0,0,math.sqrt(.5)])
        for i in range(len(self.nodes)):
            p,q,s=visit(i);world[i]=(p,q,s)
        return {i:(qr(axis,p),unit(qm(axis,q)))for i,(p,q,s)in world.items()}

MAP=[('SKEL_Pelvis','pelvis'),('SKEL_Spine0','spine_01'),('SKEL_Spine1','spine_02'),('SKEL_Spine2','spine_03'),('SKEL_Spine3','spine_04'),('SKEL_Neck0','neck_01'),('SKEL_Neck2','neck_02'),('SKEL_Head','head')]
for side in 'LR':
    suffix=side.lower()
    MAP += [(f'SKEL_{side}_{target}',f'{source}_{suffix}')for target,source in [('Clavicle','clavicle'),('UpperArm','upperarm'),('Forearm','lowerarm'),('Hand','hand'),('Thigh','thigh'),('Calf','calf'),('Foot','foot'),('Toe0','ball')]]
    MAP += [(f'SKEL_{side}_Finger{finger}{joint-1}',f'{name}_{joint:02d}_{suffix}')for finger,name in enumerate(('thumb','index','middle','ring','pinky'))for joint in range(1,4)]

def convert(glb,meta,path):
    end=max(max(s['Time']+s['Length']for s in meta['sections']),max(float(glb.acc(s['input'])[-1,0])for s in glb.d['animations'][0]['samplers']));frames=max(1,math.ceil(end*FPS-1e-5))
    times=np.arange(frames)/FPS;world=glb.world(times);bind=glb.world(np.array([0.]),False)
    for canonical,alternate in [('head','head_03'),('neck_01','head_01'),('neck_02','head_02')]:
        if canonical not in glb.names and alternate in glb.names:glb.names[canonical]=glb.names[alternate]
    mapped=[(tag,glb.names[source])for tag,source in MAP if source in glb.names]
    bytag=dict(mapped);required=['SKEL_Pelvis','SKEL_Head','SKEL_L_UpperArm','SKEL_R_UpperArm','SKEL_L_Foot','SKEL_R_Foot']
    if not all(n in bytag for n in required):raise ValueError('Required humanoid bones missing')
    indices={node:i for i,(_,node)in enumerate(mapped)}
    def parent(node):
        p=glb.parents.get(node)
        while p is not None and p not in indices:p=glb.parents.get(p)
        return indices.get(p,-1)
    parents=[parent(node)for _,node in mapped]
    children=[]
    for i,(tag,node)in enumerate(mapped):
        candidates=[j for j,p in enumerate(parents)if p==i]
        preferred=next((j for j in candidates if 'Spine' in mapped[j][0] or 'Finger2' in mapped[j][0]),None)
        children.append(preferred if preferred is not None else (candidates[0]if candidates else -1))
    pelvis=bytag['SKEL_Pelvis'];head=bytag['SKEL_Head'];left=bytag['SKEL_L_UpperArm'];right=bytag['SKEL_R_UpperArm']
    up=np.array([0.,0.,1.]);rv=bind[right][0][0]-bind[left][0][0];rv=unit(rv-up*np.dot(rv,up));forward=np.cross(up,rv)
    loop_sections=[s for s in meta['sections']if s.get('Loop')];loops=bool(loop_sections)
    loop_start=min(frames-1,max(0,round(min((s['Time']for s in loop_sections),default=0)*FPS)))
    entries=bytearray();corrections=[]
    for i,(tag,node)in enumerate(mapped):
        child=children[i];direction=np.array([0.,1.,0.])
        if child>=0:
            delta=bind[mapped[child][1]][0][0]-bind[node][0][0];q=bind[node][1][0].copy();q[:3]*=-1;direction=unit(qr(q,delta))
        correction=np.r_[np.cross([1.,0.,0.],direction),1.+direction[0]]
        correction=unit(correction)if np.linalg.norm(correction)>1e-7 else np.array([0.,0.,1.,0.])
        corrections.append(correction)
        alt='SKEL_Neck_1'if tag=='SKEL_Neck0'else 'SKEL_Neck_2'if tag=='SKEL_Neck2'else None
        entries.extend(struct.pack('<IIiiI3f',joaat(tag),joaat(alt)if alt else 0,parents[i],child,3|(4 if tag=='SKEL_Pelvis'else 0),1.,0.,0.))
    data=np.empty((frames,3+4*len(mapped)),dtype='<f4')
    # Pelvis displacement includes crouches/jumps; subtract the bind height and initial horizontal root displacement.
    offset=world[pelvis][0]-bind[pelvis][0][0];offset[:,:2]-=offset[0,:2];data[:,:3]=offset
    for i,(_,node)in enumerate(mapped):data[:,3+4*i:7+4*i]=unit(qm(world[node][1],corrections[i]))
    if not np.isfinite(data).all():raise ValueError('Non-finite output pose')
    path.parent.mkdir(parents=True,exist_ok=True)
    with path.open('wb')as f:
        f.write(b'VIAN'+struct.pack('<IfIIIII',3,FPS,frames,len(mapped),int(loops),loop_start,3));f.write(struct.pack('<9f',*rv,*forward,*up));f.write(entries);f.write(data.tobytes())
    return loop_start/FPS,frames/FPS-loop_start/FPS,loops,frames,len(mapped)

def audio(archive,folder,meta,dest,intro_s,duration,ffmpeg):
    if (dest/'loop.wav').exists():
        with wave.open(str(dest/'loop.wav'),'rb')as w:
            if w.getnchannels()==1 and w.getsampwidth()==2 and w.getframerate()==RATE:return (dest/'intro.wav').exists(),True
    cache={};events=[];end=duration
    for s in meta['audio']:
        name=s['file']
        if name not in cache:
            p=subprocess.run([ffmpeg,'-v','error','-i','pipe:0','-f','f32le','-ac','1','-ar',str(RATE),'pipe:1'],input=archive.read(folder+'/'+name),capture_output=True,check=True)
            cache[name]=np.frombuffer(p.stdout,dtype='<f4')
        samples=cache[name];start=round(float(s['time_seconds'])*RATE);end=max(end,(start+len(samples))/RATE);events.append((s,samples,start))
    mixed=np.zeros(max(1,math.ceil(end*RATE)),dtype=np.float32)
    for s,samples,start in events:
        if len(samples)==0:continue
        stop=len(mixed)if s.get('loop')else min(len(mixed),start+len(samples))
        indices=np.arange(max(0,start),max(0,stop));mixed[indices]+=samples[(indices-start)%len(samples)]
    mixed/=max(1,float(np.max(np.abs(mixed))));pcm=(np.clip(mixed,-1,1)*32767).astype('<i2')
    split=round(intro_s*RATE);dest.mkdir(parents=True,exist_ok=True)
    for name,part in [('intro.wav',pcm[:split]),('loop.wav',pcm[split:])]:
        if len(part)==0:continue
        with wave.open(str(dest/name),'wb')as w:w.setnchannels(1);w.setsampwidth(2);w.setframerate(RATE);w.writeframes(part.tobytes())
    return split>0,len(pcm)>split

def run(args):
    repo=pathlib.Path(args.repo);catalog=repo/'scripts/lib/vi_emotes_rdr.luau';original=catalog.read_text(encoding='utf-8')
    existing=re.findall(r'\bid\s*=\s*"([^"]+)"\s*,\s*label\s*=\s*"((?:\\.|[^"\\])*)"',original)
    names={norm(label)for _,label in existing};ids={norm(i)for i,_ in existing};fingerprints=set(re.findall(r'\bsource_hash\s*=\s*"([0-9a-f]{64})"',original));rows=[];report={'existing':len(existing),'added':[],'skipped':[],'failed':[]}
    for group in re.findall(r'\bsource_ids\s*=\s*\{([^}]*)\}',original):
        ids.update(re.findall(r'"([^"]+)"',group))
    output=pathlib.Path(args.output);scripts=output/'scripts'
    with zipfile.ZipFile(args.archive)as z:
        files=set(z.namelist());folders=sorted(n.rsplit('/',1)[0]for n in files if n.endswith('/emote.glb'))
        for folder in folders:
            meta_path=folder+'/timing.json'
            if meta_path not in files:report['failed'].append({'folder':folder,'error':'Missing timing metadata'});continue
            meta=json.loads(z.read(meta_path));label=meta['name'];key=norm(label)
            if not meta.get('audio'):report['skipped'].append({'name':label,'source':folder,'reason':'no recovered audio'});continue
            if key in names or key in ids or source_aliases(meta)&ids:report['skipped'].append({'name':label,'source':folder,'reason':'existing name/id'});continue
            try:
                pose=None
                glb=GLB(z.read(folder+'/emote.glb'));fp=glb.fingerprint()
                if fp in fingerprints:report['skipped'].append({'name':label,'source':folder,'reason':'identical animation'});continue
                eid='fn_'+re.sub('[^a-z0-9]+','_',unicodedata.normalize('NFKD',label).encode('ascii','ignore').decode().lower()).strip('_')[:55]+'_'+fp[:8]
                pose=scripts/'vi_emotes/poses'/f'{eid}.vian';intro,loop,loops,frames,bones=convert(glb,meta,pose)
                intro_wav,loop_wav=audio(z,folder,meta,scripts/'vi_emotes/rdr'/eid,intro,intro+loop,args.ffmpeg)
                row=f'    {{ id = {json.dumps(eid)}, label = {json.dumps(label,ensure_ascii=False)}, intro_s = {intro:.6f}, loop_s = {loop:.6f}, loops = {str(loops).lower()}, move = false, move_speed = 0.000, forward_only = true, intro_wav = {str(intro_wav).lower()}, loop_wav = {str(loop_wav).lower()}, is_new = true }},'
                row=row.replace('is_new = true','is_new = true, source_hash = '+json.dumps(fp)+', source_ids = {'+', '.join(json.dumps(x)for x in sorted(source_aliases(meta)))+'}')
                rows.append(row);names.add(key);ids.add(norm(eid));ids.update(source_aliases(meta));fingerprints.add(fp)
                report['added'].append({'id':eid,'label':label,'source':folder,'fingerprint':fp,'frames':frames,'bones':bones,'partial_source_audio':bool(meta.get('warnings'))})
                print('ADDED',len(rows),eid,flush=True)
            except Exception as exc:
                report['failed'].append({'name':label,'source':folder,'error':str(exc)})
                if pose is not None and pose.exists():pose.unlink()
    new=original.rstrip();assert new.endswith('}');new=new[:-1]+'\n    -- Imported Fortnite 44.00 animations with recovered audio.\n'+'\n'.join(rows)+'\n}\n'
    if not rows:new=original
    catalog.write_text(new,encoding='utf-8');target=scripts/'lib/vi_emotes_rdr.luau';target.parent.mkdir(parents=True,exist_ok=True);target.write_text(new,encoding='utf-8')
    output.mkdir(parents=True,exist_ok=True);(output/'import-report.json').write_text(json.dumps(report,ensure_ascii=False,indent=2),encoding='utf-8')
    print('COMPLETE',len(rows),'added',len(report['skipped']),'skipped',len(report['failed']),'failed',flush=True)

if __name__=='__main__':
    p=argparse.ArgumentParser(description=__doc__);p.add_argument('archive');p.add_argument('--repo',required=True);p.add_argument('--output',required=True);p.add_argument('--ffmpeg',default='ffmpeg');run(p.parse_args())
