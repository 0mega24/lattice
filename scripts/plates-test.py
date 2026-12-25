"""plates.py PICTURE...: the picture as four plates in depth (near, middle, far, ground), each filled in behind what stands before it, and the
smooth depth inside each. HASH.p0..p3.png, HASH.d0.png (rgb: near, middle, far), HASH.d1.png."""
import sys,os,glob,hashlib,cv2,numpy as np
S='/tmp/claude-1000/s/329164319182/scratchpad/wl/'; C=S+'cache/wallmap/3/'; A=os.path.expanduser('~/.config/assets/')
def fill(v,ok):
    """Push and pull: what is not ok gets the smooth mean of what is ok around it."""
    ok=ok.astype(np.float32); lv=[(v*ok[...,None],ok)]
    while min(lv[-1][1].shape)>2:
        a,w=lv[-1]; lv.append((cv2.pyrDown(a).reshape(*[(n+1)//2 for n in w.shape],-1),cv2.pyrDown(w)))
    out=lv[-1][0]/np.maximum(lv[-1][1],1e-6)[...,None]
    for a,w in lv[-2::-1]:
        up=cv2.pyrUp(out,dstsize=w.shape[::-1]).reshape(*w.shape,-1); c=np.clip(w*4,0,1)[...,None]
        out=c*a/np.maximum(w,1e-6)[...,None]+(1-c)*up
    return out
for n in sys.argv[1:]:
    p=A+n; h=hashlib.md5(p.encode()).hexdigest()
    im=cv2.imread(p)[...,:3].astype(np.float32); H,W=im.shape[:2]; k=min(1,1920/W); im=cv2.resize(im,(round(W*k),round(H*k)),interpolation=cv2.INTER_AREA) if k<1 else im; H,W=im.shape[:2]
    d=np.load(S+f'd-{n}.npy'); d=cv2.resize(np.clip(d/np.percentile(d,99.5),0,1),(W,H),interpolation=cv2.INTER_CUBIC).clip(0,1)
    M=[]
    for l in ('near','middle','far'):
        f=C+f'{h}.{l}.cut.png'; m=cv2.resize(cv2.imread(f)[...,2],(W,H),interpolation=cv2.INTER_AREA)/255. if os.path.exists(f) else None; M.append(m)
    before=np.zeros((H,W),np.float32); D=[]; k5=np.ones((5,5),np.uint8)
    for i,m in enumerate(M+[np.ones((H,W),np.float32)]):
        if m is None: a=np.zeros((H,W),np.float32); col=im; dd=np.zeros((H,W),np.float32)
        else:
            a=np.maximum(m,before).astype(np.float32); free=cv2.dilate(before,k5)<.04
            ok=free&(a>.6); col=fill(im,ok); dok=(cv2.dilate(before,np.ones((9,9)))<.04)&(cv2.erode(a,k5)>.8); dok=dok if dok.sum()>500 else ok
            dd=fill(d[...,None],dok)[...,0]; dd=cv2.GaussianBlur(dd,(0,0),2); before=a
        D.append(dd); cv2.imwrite(f'{C}{h}.p{i}.png',np.dstack([col.clip(0,255),a*255]).round().astype('uint8'),[cv2.IMWRITE_PNG_COMPRESSION,3])
        if m is not None: print(n,i,'share %.2f depth %.2f..%.2f'%(a.mean(),dd.min(),dd.max()))
    cv2.imwrite(f'{C}{h}.d0.png',np.dstack([D[2],D[1],D[0]]).__mul__(255).clip(0,255).round().astype('uint8')); cv2.imwrite(f'{C}{h}.d1.png',np.dstack([D[3]]*3).__mul__(255).clip(0,255).round().astype('uint8'))
