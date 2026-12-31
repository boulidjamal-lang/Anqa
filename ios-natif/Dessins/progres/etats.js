// ===== Les états de la page : les textes viennent des règles (cas/etats.json), le dessin suit la place de chacun.
const E=JSON.parse(fs.readFileSync(D+'cas/etats.json','utf8')), nf=x=>String(x).replace('.',',');
const large=(t,px)=>t.length*px*.56;            // largeur approchée d'un texte en Nunito noir
/** Le chemin. e : un état ; cas particuliers : point d'interrogation, plateau (garder son poids), sommet atteint. */
function chemin(e,sombre){
  g=23; const E1=sombre?'#F6EEE1':'#211A1D', o=sombre?'#A3BC4E':'#7F9437', gr=sombre?'#A79C8C':'#6A6052', co=sombre?'#FF7A59':'#F2603C', fl=sombre?'#5A5148':'#C6B697';
  const plat=['maintien','tropBas','saut'].includes(e.cas), sommet=300;
  const crete=plat?lisse([[4,86],[44,82],[96,85],[150,80],[210,83],[268,79],[330,83],[372,80]],14):lisse([[22,101],[52,95],[86,85],[116,82],[148,70],[180,61],[208,62],[238,45],[266,31],[288,23],[sommet,14]],16);
  const descente=plat?[]:lisse([[sommet,14],[316,30],[336,35],[372,58]],12);
  const a=e.cas==='maintien'||e.cas==='tropBas'||e.cas==='saut'?.5:e.avance==null?0:e.avance;
  const x0=crete[0][0], x1=crete[crete.length-1][0], cx=e.cas==='atteint'?sommet-29:Math.max(x0+(plat?0:4),Math.min(sommet-24,x0+(x1-x0)*a));
  let k=crete.findIndex(q=>q[0]>=cx); if(k<0)k=crete.length-1; const p=crete[k]; let s='';
  for(let i=0;i<46;i++){const c=crete[Math.floor((i+.5)/46*crete.length)], l=(plat?9:10)+h()*(plat?9:16)+(plat?4:(c[0]/318)*16); if(h()<.16||(!plat&&c[0]<74))continue; s+=`<path d="${pinceau(lisse([[c[0]+3,c[1]+9],[c[0]+7,c[1]+9+l*.5],[c[0]+9+hh(3),c[1]+9+l]],6),[1.5,1.2,.2],.2)}" fill="${E1}" opacity=".5"/>`}
  for(let i=0;i<9&&!plat;i++){const c=descente[Math.floor((i+.6)/9*descente.length)]; s+=`<path d="${pinceau(lisse([[c[0]-3,c[1]+8],[c[0]-6,c[1]+20],[c[0]-7+hh(2),c[1]+32+h()*14]],6),[2.4,2,.2],.3)}" fill="${E1}" opacity=".62"/>`}
  if(!plat) s+=`<path d="${pinceau(descente,[3,2.4,.6],.4)}" fill="${E1}"/>`;
  s+=`<path d="${pinceau(crete.slice(Math.max(0,k-1)),[3,2.6,3],.5)}" fill="${E1}"/>`;
  const fait=!['contraire','sansPesee'].includes(e.cas)&&k>5;
  if(fait) s+=`<path d="${pinceau(crete.slice(0,k+1),[5,9,8],.7)}" fill="${e.cas==='ancienne'||e.cas==='saut'?fl:o}"/><path d="${pinceau(crete.slice(0,k+1).map(q=>[q[0],q[1]+4.4]),[1.6,2,1.6],.4)}" fill="${E1}"/>`;
  else if(k>0) s+=`<path d="${pinceau(crete.slice(0,k+1),[2,2.6,3],.5)}" fill="${E1}"/>`;
  const t=(x,y,txt,px,o2={})=>`<text x="${F(x)}" y="${F(y)}" text-anchor="${o2.a||'start'}" font-weight="${o2.w||900}" font-size="${px}" fill="${o2.c||E1}">${txt}</text>`;
  // Le drapeau et ce qu'on vise : à gauche du mât tant qu'Hector est loin, sous le drapeau quand il arrive.
  if(!plat){
    const but=e.but!=null?nf(e.but)+' kg':'?', pale=e.cas==='contraire', f=x=>x+sommet-318;
    s+=`<path d="${pinceau([[f(318),15],[f(318.5),-2],[f(318),-22]],[2.6,2.8,2.2],.2)}" fill="${E1}"/><path transform="translate(${sommet-318} 0)" d="M319.500 -22C327 -25 333 -17 344 -21L340 -13L344 -6C334 -2 327 -10 319.500 -7Z" fill="${pale?fl:co}"/><path d="${pinceau(lisse([[319.5,-22],[331,-20],[344,-21],[340,-13],[344,-6],[331,-6],[319.5,-7]].map(q=>[f(q[0]),q[1]]),6),[1.4,1.6,1.4],.3)}" fill="${E1}"/>`;
    if(e.cas==='atteint') s+=t(p[0]-27,p[1]-22,nf(e.actuel)+' kg',20,{a:'end'})+t(p[0]-27,p[1]-7,e.quand,12.5,{a:'end',w:700,c:gr});
    else s+=cx>206?t(sommet+8,12,but,17):t(sommet-8,-7,but,20,{a:'end'});
    if(e.depart!=null&&fait&&e.depart!==e.actuel) s+=t(4,122,nf(e.depart)+' kg',14,{w:800,c:gr});
  }
  // Son poids : à gauche de la tête s'il y a la place, au-dessus sinon.
  if(e.actuel!=null&&e.cas!=='atteint'&&e.cas!=='contraire'){
    const v=nf(e.actuel)+' kg', w=Math.max(large(v,20),large(e.quand,12.5)), gauche=p[0]-27-w>=0;
    const c1=e.cas==='saut'?co:E1;
    if(plat) s+=t(p[0]+28,p[1]-26,v+(e.cas==='saut'?' ?':''),20,{c:c1})+t(p[0]+28,p[1]-11,e.quand,12.5,{w:700,c:gr});
    else if(gauche) s+=t(p[0]-27,p[1]-30,v,20,{a:'end'})+t(p[0]-27,p[1]-15,e.quand,12.5,{a:'end',w:700,c:gr});
    else { const x=Math.max(0,p[0]-22); s+=t(x,p[1]-68,v,20)+t(x,p[1]-53,e.quand,12.5,{w:700,c:gr}); }
  }
  if(e.cas==='contraire') s+=t(p[0]-18,p[1]-68,nf(e.actuel)+' kg',20)+t(p[0]-18,p[1]-53,e.quand,12.5,{w:700,c:gr});
  // Ça va dans l'autre sens : une flèche derrière lui.
  if(e.cas==='eloigne') s+=`<path d="${pinceau(lisse([[p[0]+30,p[1]-40],[p[0]+44,p[1]-34],[p[0]+50,p[1]-22]],8),[2.4,3.4,2.6],.3)}" fill="${co}" opacity="0"/>`;
  const pose=e.cas==='atteint'?'tete':'tete', pal=e.cas==='ancienne'?.45:1;
  return `<svg width="366" height="160" viewBox="0 -32 374 163" style="overflow:visible">${s}<g opacity="${pal}" transform="translate(${F(p[0]-22)} ${F(p[1]-46)})">${encre(44,{sombre,pose}).replace('<svg ','<svg x="0" y="0" ')}</g></svg>`;
}
const icones={Poids:mdi('scale-bathroom',19),Repas:mdi('silverware-fork-knife',18),Force:haltere(18),Cardio:mdi('heart',18)};
const tons={bien:'bien',presque:'presque',loin:'peu',neutre:'rien'};
const ligneE=l=>L(icones[l.sujet],l.sujet,tons[l.etat],l.mot,l.etat==='bien'?ic.coche:'',l.phrase,[l.a*100,(l.b-l.a)*100+(l.b>.96?3:0)],l.place==null?null:l.place*100);
const pageE=(cle,n='clair')=>{const e=E[cle],c=e.conseil; return tel(n,`<div class=moi style="left:342px;top:60px;margin:0">A</div>
<h1 style="top:62px;right:72px;font-size:28px;line-height:32px;letter-spacing:-.5px;white-space:nowrap">${e.titre}</h1><div class=sous style="top:97px;white-space:nowrap">${e.sous.replace(/(début|la mi-|fin|en) ?([a-zéû]+)\.$/,(m,a,b)=>(a==='la mi-'?'la <b>mi-'+b:a==='en'?'en <b>'+b:'<b>'+a+' '+b)+'</b>.')}</div>
<div style="left:18px;top:120px">${chemin(e,n==='sombre')}</div>
<div class=sec style="top:296px"><h2>Où tu en es</h2><p><i></i>toi<u></u>l'idéal</p></div>
<div class=lignes style="top:320px">${e.lignes.map(ligneE).join('')}</div>
<div class=conseil style="top:694px;height:58px">${encre(44,{sombre:n==='sombre',pose:'tete'})}<p><b>${c.titre}</b>${c.sous}</p>${c.bouton?`<div class=bt>${c.bouton}</div>`:''}</div>`)};
const colE=(t,s,cle,n)=>`<div class=col><h4>${t}</h4><p>${s}</p>${pageE(cle,n)}</div>`;

(async()=>{const b=await chromium.launch(), p=await b.newPage({deviceScaleFactor:+(process.env.ECH||2),viewport:{width:1800,height:1100}});
 const page=async(f,rangs)=>{fs.writeFileSync(D+f+'.html',`<!doctype html><meta charset=utf-8><style>${css}
 .rang+.rang{margin-top:34px}.col>h4{white-space:nowrap}</style><body>${rangs.map(c=>`<div class=rang>${c}</div>`).join('')}`);await p.goto('file://'+D+f+'.html');await p.evaluate(()=>document.fonts.ready);await p.waitForTimeout(200);const e=await p.$('body');await e.screenshot({path:D+f+'.png'});
  console.log(f,JSON.stringify(await p.evaluate(()=>{const r=[];
   for(const t of document.querySelectorAll('.tel')){const T=t.getBoundingClientRect();
    for(const e of t.querySelectorAll('.l h3,.sous,h1,.conseil b,.conseil p')){if(e.scrollWidth>e.clientWidth+1)r.push('déborde : '+e.textContent.slice(0,60)+' '+e.scrollWidth+'>'+e.clientWidth)}
    const mo=t.querySelector('.moi')?.getBoundingClientRect(); if(mo){const g=document.createRange(); for(const q of ['.sous','h1']){g.selectNodeContents(t.querySelector(q)); const w=g.getBoundingClientRect(); if(w.right>mo.left-6&&w.bottom>mo.top&&w.top<mo.bottom)r.push('touche le profil : '+t.querySelector(q).textContent+' '+Math.round(w.right-mo.left))}}
    for(const e of t.querySelectorAll('.l .a')){const em=e.querySelector('em').getBoundingClientRect();if(em.left<e.getBoundingClientRect().left+90)r.push('mot trop long : '+e.textContent)}
    // les textes du dessin : ni l'un sur l'autre, ni hors de l'écran, ni sur la tête d'Hector
    const tx=[...t.querySelectorAll('svg text')].map(e=>({n:e.textContent,b:e.getBoundingClientRect()})), tete=[...t.querySelectorAll('svg g[transform] > svg')][0]?.getBoundingClientRect(), so=t.querySelector('.sous').getBoundingClientRect();
    for(let i=0;i<tx.length;i++){const a=tx[i].b; if(a.left<T.left+10||a.right>T.right-6)r.push('hors écran : '+tx[i].n+' '+Math.round(a.left-T.left)+'…'+Math.round(a.right-T.left)); if(a.top<so.bottom-3&&a.left<so.right)r.push('sous le titre : '+tx[i].n);
     for(let j=i+1;j<tx.length;j++){const c=tx[j].b; if(a.left<c.right-1&&c.left<a.right-1&&a.top+4<c.bottom-4&&c.top+4<a.bottom-4)r.push('se chevauchent : '+tx[i].n+' / '+tx[j].n)}
     if(tete&&a.left<tete.right-6&&tete.left+6<a.right&&a.top+4<tete.bottom-4&&tete.top+6<a.bottom-4)r.push('sur Hector : '+tx[i].n)}
   } return r})))};
 const veut=process.argv[2];
 if(!veut||veut==='chemins'){
  // Toutes les places d'Hector, pour deux tailles de nombres : rien ne doit se chevaucher.
  const cases=[]; for(const a of [0,.02,.1,.2,.3,.36,.45,.55,.65,.75,.85,.92,.97]) for(const [d,ac,bu] of [[82,78.4,72],[126.5,118.3,104.5]]) cases.push({...E.normal,avance:a,depart:d,actuel:a===0?d:ac,but:bu});
  for(const cas of ['atteint','maintien','tropBas','saut','contraire','sansPesee','sansBut']) cases.push({...E.normal,cas,actuel:cas==='sansPesee'?null:118.3,depart:cas==='sansPesee'?null:126.5,but:cas==='sansBut'?null:104.5,avance:cas==='sansBut'?.3:0});
  E.essais=cases; const mini=e=>`<div class="tel clair" style="height:200px;border-radius:20px;box-shadow:0 0 0 1px #17130f"><h1 style="top:-60px">.</h1><div class=sous style="top:-10px;height:20px"> </div><div style="left:18px;top:14px">${chemin(e,false)}</div></div>`;
  const rg=[]; for(let i=0;i<cases.length;i+=4) rg.push(cases.slice(i,i+4).map(mini).join('')); await page('verif-chemins',rg);
 }
 if(!veut||veut==='pages'){
 await page('progres-3',[colE('La page, corrigée','Plus de « 30 jours » ici : elle parle d\'aujourd\'hui.','normal')+colE('La même, le soir','La période reste dans le détail de chaque ligne.','normal','sombre')]);
 await page('progres-4',[colE('Rien de noté','Elle dit par quoi commencer.','rien')+colE('Première semaine','Pas d\'avis tant qu\'on ne sait pas.','semaine'),colE('Plus de pesée','Elle ne fait pas semblant de savoir.','oubli')+colE('Repas à moitié notés','Et plus de séance depuis 25 jours.','moitie')]);
 await page('progres-5',[colE('Quelqu\'un d\'autre sur ta balance','Elle demande avant d\'y croire.','autre')+colE('25 000 kcal par erreur','Le repas ne fausse plus rien.','enorme'),colE('But trop bas pour ta santé','Elle ne pousse jamais à maigrir trop.','mince')+colE('Objectif et but contraires','Elle le dit, au lieu de se contredire.','contraire')]);
 await page('progres-6',[colE('Ça remonte','Hector recule, et la date s\'efface.','remonte')+colE('Trop vite','Balance, repas et force disent pareil.','vite'),colE('But atteint','Elle propose la suite.','atteint')+colE('Garder son poids','Sans but à atteindre : un plateau.','garder')]);
 }
 await b.close()})();
