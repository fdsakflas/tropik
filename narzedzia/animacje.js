const {chromium}=require('playwright');const fs=require('fs');(async()=>{const b=await chromium.launch({executablePath:'/usr/bin/google-chrome',args:['--use-gl=angle','--use-angle=swiftshader','--enable-unsafe-swiftshader']});const p=await b.newPage({viewport:{width:1200,height:760}});p.on('pageerror',e=>console.log('ERR',e.message));
await p.route('**/x.html',r=>r.fulfill({contentType:'text/html',body:`<body style="margin:0"><script type="importmap">{"imports":{"three":"./vendor/three.module.min.js","three/addons/":"./vendor/addons/"}}</script>`}));
await p.goto('http://127.0.0.1:8124/x.html');
const out=await p.evaluate(async()=>{const T=await import('three');const {GLTFLoader}=await import('three/addons/loaders/GLTFLoader.js');const as=await(await fetch('assets-base.json')).json();const g=await new Promise((a,b)=>new GLTFLoader().parse(Uint8Array.from(atob(as.glb),x=>x.charCodeAt(0)).buffer,'',a,b));
const V=(x,y,z)=>new T.Vector3(x,y,z),Q=()=>new T.Quaternion();const B={};let mesh;g.scene.traverse(o=>{if(o.isBone)B[o.name]=o;if(o.isSkinnedMesh)mesh=o});mesh.frustumCulled=false;
const scene=new T.Scene();scene.add(g.scene);const rest={},rp={};for(const k in B){rest[k]=B[k].quaternion.clone();rp[k]=B[k].position.clone()}
const mx=new T.AnimationMixer(g.scene);
const grab=(c,t)=>{mx.stopAllAction();const a=mx.clipAction(g.animations.find(x=>x.name===c));a.play();a.paused=true;a.time=t*a.getClip().duration;mx.update(0);scene.updateMatrixWorld(true);const o={};for(const k in B)o[k]={q:B[k].quaternion.clone(),w:B[k].getWorldQuaternion(Q()),p:B[k].getWorldPosition(V())};mx.stopAllAction();return o};
const PU=grab('pompki',0),SQ=grab('przysiad',.999),ML=grab('mlotkowe',0);
const up=()=>scene.updateMatrixWorld(true),wp=k=>B[k].getWorldPosition(V()),wq=k=>B[k].getWorldQuaternion(Q());
const setW=(k,q)=>{B[k].quaternion.copy(B[k].parent.getWorldQuaternion(Q()).invert().multiply(q));B[k].updateMatrixWorld(true)};
const basis=(y,z)=>{y=y.clone().normalize();z=z.clone().addScaledVector(y,-z.dot(y)).normalize();const x=V().crossVectors(y,z);return Q().setFromRotationMatrix(new T.Matrix4().makeBasis(x,y,z))};
const fingers=(src)=>{for(const k in B)if(/^(index|middle|ring|pinky|thumb)/.test(k))B[k].quaternion.copy(src[k].q)};
function limb(a,b1,end,half1,half2,target,pole){ // zgina kończynę tak, by koniec trafił w target; pole: kierunek, w który idzie staw (łokieć lub kolano)
  const s=wp(a),l1=wp(b1).distanceTo(s),l2=wp(end).distanceTo(wp(b1));const d=target.clone().sub(s);let L=d.length();const over=L-(l1+l2);L=Math.min(L,(l1+l2)*.9995);d.normalize();
  const ca=(l1*l1+L*L-l2*l2)/(2*l1*L),sa=Math.sqrt(1-ca*ca);const pp=pole.clone().addScaledVector(d,-pole.dot(d)).normalize();
  const dir=d.clone().multiplyScalar(ca).addScaledVector(pp,sa);setW(a,basis(dir,pp.clone().negate()));
  const cb=(l1*l1+l2*l2-L*L)/(2*l1*l2),ang=Math.PI-Math.acos(Math.max(-1,Math.min(1,cb)));B[b1].quaternion.setFromAxisAngle(V(1,0,0),ang);
  B[half1].quaternion.copy(rest[half1]).slerp(B[a].quaternion,.5);B[half2].quaternion.setFromAxisAngle(V(1,0,0),ang/2);up();return over}
function hand(s,w){B['lowertwist_'+s].quaternion.identity();up();setW('hand_'+s,w);const q=B['hand_'+s].quaternion,t=new T.Quaternion(0,q.y,0,q.w).normalize();B['lowertwist_'+s].quaternion.identity().slerp(t,.5);up();setW('hand_'+s,w)}
const log=[];
const bl=(clip,p)=>grab(clip,Math.min(.9999,Math.max(0,p)));
const useBody=(src,ang,pivot)=>{ // tułów, głowa i nogi z klipu, całość obrócona o ang wokół palców stóp
  for(const k in B)if(!/^(upperarm|uppertwist|lowerarm|lowertwist|hand|elhalf|shhalf|index|middle|ring|pinky|thumb)/.test(k))B[k].quaternion.copy(src[k].q);
  const R=Q().setFromAxisAngle(V(1,0,0),-ang);B.pelvis.position.copy(src.pelvis.p).sub(pivot).applyQuaternion(R).add(pivot);up();setW('pelvis',R.multiply(src.pelvis.w));
  for(const s of['l','r']){const f=src['foot_'+s];limb('thigh_'+s,'calf_'+s,'foot_'+s,'hiphalf_'+s,'knhalf_'+s,f.p.clone(),V(0,-1,.1));setW('foot_'+s,f.w);setW('ball_'+s,src['ball_'+s].w)}up()};
const arms=(hx,hy,hz,pole,q)=>{let o=[];for(const s of['l','r']){const m=s==='l'?1:-1;const h=V(m*hx,hy,hz);o.push(limb('upperarm_'+s,'lowerarm_'+s,'hand_'+s,'shhalf_'+s,'elhalf_'+s,h,V(m*pole[0],pole[1],pole[2])));hand(s,q?q(s):PU['hand_'+s].w)}return o};
const an=(a,b,c)=>{const u=wp(a).sub(wp(b)),v=wp(c).sub(wp(b));return Math.round(u.angleTo(v)*57.3)};
const rep=(n,p,o)=>{const e=wp('lowerarm_l'),h=wp('hand_l'),f=e.clone().sub(h).normalize(),t=wp('pelvis').sub(wp('neck_01')).normalize(),ar=e.clone().sub(wp('upperarm_l')).normalize();log.push(`${n} ${p.toFixed(2)} łokieć ${an('upperarm_l','lowerarm_l','hand_l')} przedramię od pionu bok ${Math.round(Math.atan2(f.z,f.y)*57.3)} przód ${Math.round(Math.atan2(f.x,f.y)*57.3)} ramię-tułów ${Math.round(ar.angleTo(t)*57.3)} biodro ${an('neck_01','thigh_l','calf_l')} kolano ${an('thigh_l','calf_l','foot_l')} bark ${wp('upperarm_l').toArray().map(v=>v.toFixed(2))} głowa ${wp('Head').toArray().map(v=>v.toFixed(2))} poza zasięgiem ${o.map(v=>v.toFixed(3))}`)};
const lin=(a,b,p)=>a+(b-a)*p;
const PB=PU.ball_l.p.clone().setX(0);const WB=grab('pompki_wyzej',0).ball_l.p.clone().setX(0);
const full=(clip,p)=>{const src=bl(clip,p);for(const k in B)B[k].quaternion.copy(src[k].q);B.pelvis.position.copy(src.pelvis.p);up();return src};
const reArm=(src,s,h)=>{const m=wp('upperarm_'+s).add(wp('hand_'+s)).multiplyScalar(.5),pole=wp('lowerarm_'+s).sub(m);const w=src['hand_'+s].w;B['uppertwist_'+s].quaternion.identity();up();const o=limb('upperarm_'+s,'lowerarm_'+s,'hand_'+s,'shhalf_'+s,'elhalf_'+s,h,pole);hand(s,w);return o};
const reLeg=(src,s,h,w,pole)=>{const o=limb('thigh_'+s,'calf_'+s,'foot_'+s,'hiphalf_'+s,'knhalf_'+s,h,pole);setW('foot_'+s,w);setW('ball_'+s,w.clone().multiply(src['foot_'+s].w.clone().invert()).multiply(src['ball_'+s].w));return o};
const knee=(p,n)=>{const k=wp('calf_'+n),f=wp('foot_'+n),b=wp('ball_'+n),t=wp('thigh_'+n);return ` kolano-stopa ${Math.round((Math.atan2(k.x-f.x,k.z-f.z)-Math.atan2(b.x-f.x,b.z-f.z))*57.3)}° udo ${Math.round(Math.asin((t.y-k.y)/t.distanceTo(k))*57.3)}° kolano z ${k.z.toFixed(2)} y ${k.y.toFixed(2)} palce ${b.z.toFixed(2)}`};
const POSES={
 przysiad(p){const src=full('przysiad',p);B.pelvis.position.y-=.03*(1-p);up();let o=[];for(const s of['l','r']){const m=s==='l'?1:-1;const f=src['foot_'+s].p.clone();f.x=m*.165;o.push(reLeg(src,s,f,Q().setFromAxisAngle(V(0,1,0),m*.16).multiply(src['foot_'+s].w),V(m*.5,0,1)))}rep('przysiad',p,o);log.push(log.pop()+knee(p,'l'))},
 bulgarski(p){const src=full('bulgarski',p);B.pelvis.position.y-=.115*(1-p);B.pelvis.position.z+=.03;up();const f=src.foot_l.p.clone();f.z+=.10;const o=[reLeg(src,'l',f,src.foot_l.w,V(.05,0,1)),reLeg(src,'r',src.foot_r.p.clone(),src.foot_r.w,V(0,-1,.3))];rep('bulgarski',p,o);log.push(log.pop()+knee(p,'l')+' tylne kolano y '+wp('calf_r').y.toFixed(2))},
 rdl(p){const src=full('rdl',p);const e=1-p;const h=wp('thigh_l').add(wp('thigh_r')).multiplyScalar(.5),R=Q().setFromAxisAngle(V(1,0,0),.30*e);const pp=B.pelvis.position.clone().sub(h).applyQuaternion(R).add(h);pp.z-=.02*e;const w=R.clone().multiply(src.pelvis.w);B.pelvis.position.copy(pp);up();setW('pelvis',w);up();const o=[];
  for(const s of['l','r']){o.push(reLeg(src,s,src['foot_'+s].p.clone(),src['foot_'+s].w,V(0,0,1)));B['uppertwist_'+s].quaternion.identity();up();const S=wp('upperarm_'+s),H=src['hand_'+s].p.clone();H.y=Math.min(H.y,S.y-.478);H.z=lin(H.z,.07,e);const pole=V(0,0,-1);o.push(limb('upperarm_'+s,'lowerarm_'+s,'hand_'+s,'shhalf_'+s,'elhalf_'+s,H,pole));hand(s,src['hand_'+s].w)}
  rep('rdl',p,o);log.push(log.pop()+' dłoń '+wp('hand_l').toArray().map(v=>v.toFixed(2))+knee(p,'l'))},
 podchwyt(p){const src=full('podchwyt',p);B.pelvis.position.y-=.014*(1-p)**3;up();rep('podchwyt',p,['l','r'].map(s=>reArm(src,s,src['hand_'+s].p.clone())))},
 nachwyt(p){const src=full('nachwyt',p);B.pelvis.position.y-=.013*(1-p)**3;up();rep('nachwyt',p,['l','r'].map(s=>reArm(src,s,src['hand_'+s].p.clone())))},
 triceps(p){const src=full('triceps',p);rep('triceps',p,['l','r'].map(s=>{const h=src['hand_'+s].p.clone();h.y+=.014*p*p;return reArm(src,s,h)}))},
 uginanie(p){const src=full('uginanie',p),E=bl('uginanie',.9999);for(const s of['l','r'])for(const k of['lowertwist_','hand_'])B[k+s].quaternion.copy(E[k+s].q);up();rep('uginanie',p,[0])},
 pompki(p){const src=bl('pompki',.1+.9*p);useBody(src,.009*p,PB);fingers(PU);up();rep('pompki',p,arms(.275,.05,1.195,[.75,.5*(1-p)+.05,-.8]))},
 pompki_wyzej(p){const src=bl('pompki_wyzej',.12+.88*p);useBody(src,.008*p,WB);fingers(PU);up();rep('wyzej',p,arms(.275,.05,1.24,[.75,.4*(1-p)+.05,-.8]))},
 plank(p){const src=bl('pompki',.36+.012*p);useBody(src,0,PB);fingers(PU);up();const S=wp('upperarm_l');let o=[];
  for(const s of['l','r']){const m=s==='l'?1:-1;const S=wp('upperarm_'+s);const el=V(S.x,.05,S.z);o.push(limb('upperarm_'+s,'lowerarm_'+s,'hand_'+s,'shhalf_'+s,'elhalf_'+s,V(m*.17,.045,S.z+Math.sqrt(Math.max(0,.239*.239-.0004))),V(0,-1,-.6)));hand(s,PU['hand_'+s].w)}rep('plank',p,o)},
 pike(p){const HZ=1.30,AZ=HZ-.735,e=p;const c=lin(.685,.305,e),sn=Math.sqrt(1-c*c),L=.785;const hip=V(0,.15+L*sn,AZ+L*c);const th=lin(54.5,61,e)*Math.PI/180;
  const u=V(0,-Math.sin(th),Math.cos(th)),f=V(0,-Math.cos(th),-Math.sin(th));B.pelvis.position.copy(hip).addScaledVector(u,.035);up();setW('pelvis',basis(u,f));
  B.neck_01.quaternion.copy(rest.neck_01).multiply(Q().setFromAxisAngle(V(1,0,0),lin(-.42,-.05,e)));fingers(PU);up();let o=[];
  for(const s of['l','r']){const dz=AZ-.0;const ba=PU['ball_'+s].p.clone();ba.z+=dz;const rot=Q().setFromAxisAngle(V(1,0,0),-.30);const a=PU['foot_'+s].p.clone();a.z+=dz;a.sub(ba).applyQuaternion(rot).add(ba);
   o.push(limb('thigh_'+s,'calf_'+s,'foot_'+s,'hiphalf_'+s,'knhalf_'+s,a,V(0,.2,1)));setW('foot_'+s,rot.clone().multiply(PU['foot_'+s].w));setW('ball_'+s,PU['ball_'+s].w);
   const m=s==='l'?1:-1;B['clavicle_'+s].quaternion.copy(rest['clavicle_'+s]).multiply(Q().setFromAxisAngle(V(0,0,1),m*lin(.08,.2,e)));}up();
  o=o.concat(arms(.25,.05,HZ,[.45,.1,-1]));rep('pike',p,o)},
 wioslo2(p){const th=68*Math.PI/180;const u=V(0,Math.cos(th),Math.sin(th)),f=V(0,-Math.sin(th),Math.cos(th));const hip=V(0,.765,-.31);B.pelvis.position.copy(hip).addScaledVector(u,.035);up();setW('pelvis',basis(u,f));
  B.neck_01.quaternion.copy(rest.neck_01).multiply(Q().setFromAxisAngle(V(1,0,0),-.1));fingers(ML);up();let o=[];
  for(const s of['l','r']){const m=s==='l'?1:-1;o.push(limb('thigh_'+s,'calf_'+s,'foot_'+s,'hiphalf_'+s,'knhalf_'+s,SQ['foot_'+s].p,V(m*.12,.1,1)));setW('foot_'+s,SQ['foot_'+s].w);setW('ball_'+s,SQ['ball_'+s].w);
   B['clavicle_'+s].quaternion.copy(rest['clavicle_'+s]).multiply(Q().setFromAxisAngle(V(1,0,0),(.16-.34*p)));up();
   const S=wp('upperarm_'+s),a=V(m*.15,S.y-.485,S.z+.02),z=V(m*.16,.775,.06);const t=a.lerp(z,p);
   o.push(limb('upperarm_'+s,'lowerarm_'+s,'hand_'+s,'shhalf_'+s,'elhalf_'+s,t,V(m*.22,.35,-1)));B['lowertwist_'+s].quaternion.copy(ML['lowertwist_'+s].q);B['hand_'+s].quaternion.copy(ML['hand_'+s].q);up()}
  rep('wioslo2',p,o)}};
/* ---------- korekta skóry: delta mush, zapisana jako przesunięcia w pozycji spoczynkowej ---------- */
const P0=mesh.geometry.attributes.position.array.slice(),N0=mesh.geometry.attributes.normal.array.slice(),IX=mesh.geometry.index.array,NV=P0.length/3;
const key={},id=new Int32Array(NV);let nw=0;for(let i=0;i<NV;i++){const k=[0,1,2].map(e=>Math.round(P0[i*3+e]*2e4)).join();id[i]=key[k]??(key[k]=nw++)}
const nb=Array.from({length:nw},()=>new Set());for(let i=0;i<IX.length;i+=3)for(let e=0;e<3;e++){const a=id[IX[i+e]],b=id[IX[i+(e+1)%3]];if(a!==b){nb[a].add(b);nb[b].add(a)}}
const NB=nb.map(s=>[...s]);const weld=A=>{const o=new Float32Array(nw*3);for(let i=0;i<NV;i++)for(let e=0;e<3;e++)o[id[i]*3+e]=A[i*3+e];return o};
const smooth=(A,k)=>{let a=A;for(let q=0;q<k;q++){const b=new Float32Array(a.length);for(let i=0;i<nw;i++){const n=NB[i];for(let e=0;e<3;e++){let s=0;for(const j of n)s+=a[j*3+e];b[i*3+e]=n.length?a[i*3+e]*.5+.5*s/n.length:a[i*3+e]}}a=b}return a};
const normals=A=>{const n=new Float32Array(nw*3);for(let i=0;i<IX.length;i+=3){const a=id[IX[i]]*3,b=id[IX[i+1]]*3,c=id[IX[i+2]]*3;const ux=A[b]-A[a],uy=A[b+1]-A[a+1],uz=A[b+2]-A[a+2],vx=A[c]-A[a],vy=A[c+1]-A[a+1],vz=A[c+2]-A[a+2];const x=uy*vz-uz*vy,y=uz*vx-ux*vz,z=ux*vy-uy*vx;for(const q of[a,b,c]){n[q]+=x;n[q+1]+=y;n[q+2]+=z}}for(let i=0;i<nw;i++){const l=Math.hypot(n[i*3],n[i*3+1],n[i*3+2])||1;for(let e=0;e<3;e++)n[i*3+e]/=l}return n};
const frames=(S,N)=>{const F=new Float32Array(nw*9);for(let i=0;i<nw;i++){const n=V(N[i*3],N[i*3+1],N[i*3+2]);const t=V();for(const j of NB[i].slice(0,1))t.set(S[j*3]-S[i*3],S[j*3+1]-S[i*3+1],S[j*3+2]-S[i*3+2]);t.addScaledVector(n,-t.dot(n)).normalize();const b=V().crossVectors(n,t);F.set([t.x,t.y,t.z,b.x,b.y,b.z,n.x,n.y,n.z],i*9)}return F};
const KS=16,R0=weld(P0),RS=smooth(R0,KS),RF=frames(RS,normals(RS)),DL=new Float32Array(nw*3);
for(let i=0;i<nw;i++)for(let a=0;a<3;a++){let s=0;for(let e=0;e<3;e++)s+=RF[i*9+a*3+e]*(R0[i*3+e]-RS[i*3+e]);DL[i*3+a]=s}
const SI=mesh.geometry.attributes.skinIndex,SW=mesh.geometry.attributes.skinWeight;
const GN=normals(R0);
function mush(){mesh.skeleton.update();const bm=mesh.skeleton.boneMatrices,M=new Array(NV),D=new Float32Array(NV*3),v=V();
 for(let i=0;i<NV;i++){const m=new Float32Array(16);for(let k=0;k<4;k++){const w=SW.getComponent(i,k);if(!w)continue;const b=SI.getComponent(i,k)*16;for(let q=0;q<16;q++)m[q]+=bm[b+q]*w}const X=new T.Matrix4().fromArray(m);M[i]=X;v.set(P0[i*3],P0[i*3+1],P0[i*3+2]).applyMatrix4(X);D[i*3]=v.x;D[i*3+1]=v.y;D[i*3+2]=v.z}
 const W=weld(D),S=smooth(W,KS),F=frames(S,normals(S)),G=new Float32Array(nw*3);for(let i=0;i<nw;i++)for(let e=0;e<3;e++){let s=S[i*3+e];for(let a=0;a<3;a++)s+=F[i*9+a*3+e]*DL[i*3+a];G[i*3+e]=s}
 for(let i=0;i<nw;i++)if(G[i*3+1]<.002)G[i*3+1]=.002;
 const NG=normals(G),dp=new Float32Array(NV*3),dn=new Float32Array(NV*3),mv=new Float32Array(NV);
 for(let i=0;i<NV;i++){const j=id[i]*3;mv[i]=Math.hypot(G[j]-D[i*3],G[j+1]-D[i*3+1],G[j+2]-D[i*3+2]);const I=M[i].clone().invert();v.set(G[j],G[j+1],G[j+2]).applyMatrix4(I);for(let e=0;e<3;e++)dp[i*3+e]=v.getComponent(e)-P0[i*3+e];
  v.set(NG[j],NG[j+1],NG[j+2]).transformDirection(I);for(let e=0;e<3;e++)dn[i*3+e]=v.getComponent(e)-GN[j+e]}
 return{dp,dn,mv}}
const b64=a=>{const u=new Uint8Array(a.buffer);let s='';for(let i=0;i<u.length;i+=8192)s+=String.fromCharCode(...u.subarray(i,i+8192));return btoa(s)};
const cor={};
const reset=()=>{for(const k in B){B[k].quaternion.copy(rest[k]);B[k].position.copy(rp[k])}for(const s of['l','r']){B['uppertwist_'+s].quaternion.identity()}up()};
const N=17,out={},info={};const r=new T.WebGLRenderer({antialias:true});r.setSize(1200,760);document.body.append(r.domElement);scene.background=new T.Color(0x1cb5c9);scene.add(new T.HemisphereLight(0xffffff,0x446,2));const dl=new T.DirectionalLight(0xffffff,2);dl.position.set(2,4,3);scene.add(dl);mesh.material=new T.MeshStandardMaterial({color:0xf0f4f5,roughness:.6});scene.add(new T.GridHelper(4,20));
r.setSize(1200,760);const cam=new T.PerspectiveCamera(30,300/380,.1,30);r.autoClear=false;r.setScissorTest(true);let cell=0;r.setClearColor(0x1cb5c9);
for(const n in POSES){const c={},pos=[],ph=[];const bx=new T.Box3();const prev={};
 for(let i=0;i<N;i++){reset();POSES[n](i/(N-1));up();for(const k in B){const q=B[k].quaternion;if(prev[k]&&prev[k].dot(q)<0)q.set(-q.x,-q.y,-q.z,-q.w);prev[k]=q.clone();(c[k]=c[k]||[]).push(...q.toArray().map(v=>+v.toFixed(4)))}pos.push(...B.pelvis.position.toArray().map(v=>+v.toFixed(4)));
  mesh.skeleton.update();const v=V();for(let j=0;j<mesh.geometry.attributes.position.count;j+=2){mesh.getVertexPosition(j,v);v.applyMatrix4(mesh.matrixWorld);bx.expandByPoint(v)}
  if(i%4===0)ph.push(mush());
  if(i===0||i===N-1){for(const d of[[1,.12,.04],[.8,.35,1]]){const ct=n==='wioslo2'?V(0,.75,0):V(0,.4,.8);cam.position.copy(ct).addScaledVector(V(...d).normalize(),4.2);cam.lookAt(ct);const x=(cell%4)*300,y=cell<4?380:0;r.setViewport(x,y,300,380);r.setScissor(x,y,300,380);r.clear();r.render(scene,cam);cell++}}}
 for(const k in c)if(c[k].every((v,i)=>i<4||Math.abs(v-c[k][i%4])<.0002))c[k]=c[k].slice(0,4);
 {const ix=[];for(let i=0;i<NV;i++)if(ph.some(f=>f.mv[i]>.0012))ix.push(i);const d=new Int16Array(ix.length*3*ph.length),m=new Int8Array(ix.length*3*ph.length);let q=0;for(const f of ph)for(const i of ix)for(let e=0;e<3;e++){d[q]=Math.max(-32767,Math.min(32767,Math.round(f.dp[i*3+e]*20000)));m[q++]=Math.max(-127,Math.min(127,Math.round(f.dn[i*3+e]*63)))}
  cor[n]=[b64(Uint16Array.from(ix)),b64(d),b64(m)];log.push(n+' korekta '+ix.length)}
 out[n]={pos,q:c};info[n]={lo:[bx.min.x,-bx.max.z,bx.min.y],hi:[bx.max.x,-bx.min.z,bx.max.y]}}
return{out,info,log,cor}});
fs.writeFileSync('cor.json',JSON.stringify(out.cor));await p.screenshot({path:'bake.png'});fs.writeFileSync('clips.json',JSON.stringify(out.out));fs.writeFileSync('info.json',JSON.stringify(out.info));console.log(out.log.filter(x=>/ (0.00|0.50|1.00) |korekta/.test(x)).join('\n'),JSON.stringify(out.info),fs.statSync('clips.json').size);await b.close()})()
