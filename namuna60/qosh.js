// 59-qism namunasi: o'ylab topilgan uzun ro'yxatlar, hech narsa bazaga yozilmaydi
(()=>{const asl=API.sb.rpc,c=x=>JSON.parse(JSON.stringify(x)),z=n=>String(n).padStart(2,"0");window.NPIN=Math.random().toString(36).slice(2,8);window.YOZ=[];window.SOROV=[];
const T=[];for(let i=1;i<=40;i++){const q=i%3!==0,g=i%2?"G5":"G6",ket=i>36;T.push({id:"S-"+z(i),bot:0,dav:{"2026-12":.8},fan:"Ingliz tili",ism:`Sinov ${z(i)}`,kut:ket&&!T.zarar?90000+i*1000:0,och:false,oqt:"Ustoz",tel:"",tol:0,cheg:0,narx:{"2026-12":250000},qJor:q&&!ket?250000:0,qOld:0,qarz:q&&!ket?250000:0,qosh:"2026-11-01",avans:0,guruh:g,hisob:250000,holat:ket?"Ketgan":"Faol",narx0:250000,tolov:ket?"kut":q?"qarz":"toladi",zarar:0,ketgan:ket,qOylar:q&&!ket?["2026-12"]:[],reestr:false,oldingi:0,ketganSana:ket?"2026-12-10":"",oyHisob:[{oy:"2026-12",hisob:90000+i*1000,tol:0,kut:90000+i*1000,qoldi:0,zarar:0,kel:5,jami:14,narx:250000,cheg:0}]});}
const pul=T.slice(0,36).map((t,i)=>({q:i+1,sana:`2026-12-${z(24-i%20)}`,oq:t.ism,id:t.id,summa:250000,usul:"Naqd",oqt:"Ustoz",taq:"12.2026: 250000",izoh:"",qabul:"Admin",bekor:false}));
const zar=[{q:900,id:"S-40",ism:"Sinov 40",sana:"2026-12-20",kim:"Admin",summa:120000,amalda:120000}];let xato=0,yangi=0;
const RJ=()=>({oy:"2026-12",bugun:"2026-12-24",kunlar:31,kelajak:false,yopiq:false,oylar:["2026-11","2026-12"],darsSoni:13,qatorlar:T.slice(0,30).map(t=>({id:t.id,ism:t.ism,guruh:t.guruh,fan:t.fan,summa:300000,tarif:560000,k:{1:[true,1],3:[true,1],5:[false,1]},keldi:2,jami:3}))});
API.sb.rpc=async(n,a)=>{const p=(a||{}).p||{};SOROV.push([n,p]);
 const o=x=>new Promise(r=>setTimeout(()=>r({data:c(x)}),window.NKUT||120));
 if(["sayt_tolovbekor","sayt_davlatbekor","sayt_zarartasdiq","sayt_oyyop"].includes(n)||n==="sayt_tolovqosh"&&p.usul==="Zarar"){
  if(!p.pin)return{error:{message:"PIN kerak",hint:"PIN_AMAL"}};if(p.pin!==NPIN){xato++;return o({pinXato:`PIN noto'g'ri (${5-xato} ta urinish qoldi)`,kod:"PIN_XATO"});}
  YOZ.push([n,p]);if(n==="sayt_oyyop")return o({nom:"Noyabr 2026",yopildi:true,qoldi:0});
  if(n==="sayt_tolovbekor"){const t=pul.find(x=>x.q===p.q);if(t)t.bekor=true;return o({});}
  if(n==="sayt_zarartasdiq"){p.royxat.forEach(r=>{T.find(t=>t.id===r.id).kut=0;});return o({soni:p.royxat.length,summa:p.royxat.reduce((s,r)=>s+r.summa,0)});}
  return o({ok:true,summa:250000});}
 if(n==="sayt_tolovqosh"){YOZ.push([n,p]);const t=T.find(t=>t.id===p.id);t.qarz=t.qJor=0;t.tolov="toladi";t.qOylar=[];return o({summa:p.summa,taq:""});}
 if(n==="sayt_oquvchilar"){const r=(await asl(n,{p:{}})).data;r.tal=T;r.guruhlar=[{fan:"Ingliz tili",guruh:"G5"},{fan:"Ingliz tili",guruh:"G6"}];r.v=++yangi;return o(r);}
 if(n==="sayt_qarzdorlar")return o({admin:true,joriy:"2026-12",v:++yangi,tal:T.filter(t=>t.qarz>0),kut:T.filter(t=>t.kut>0),zararlar:zar});
 if(n==="sayt_tolovlar")return o({joriy:"2026-12",oylar:["2026-11","2026-12"],kassir:false,kassa:{"2026-12-24":{Naqd:250000}},tolovlar:pul,v:++yangi});
 if(n==="sayt_reestrjadval")return o(RJ());
 if(n==="sayt_oyyopish"){const r=(await asl(n,a)).data;r.oylar.forEach(x=>{if(!x.joriy){x.yopiq=false;}});return o(r);}
 if(n==="sayt_oynarx"){const r=(await asl(n,{p:{oy:"2026-11"}})).data;r.royxat=T.slice(0,36).map(t=>Object.assign({},r.royxat[0],{id:t.id,ism:t.ism,guruh:t.guruh,qarz:t.qarz}));return o(r);}
 if(n==="sayt_oquvchi"&&String(p.id).startsWith("S-")){const r=(await asl(n,{p:{id:"I-1079"}})).data;const t=T.find(t=>t.id===p.id);r.t=Object.assign(r.t,{id:t.id,ism:t.ism,guruh:t.guruh,qarz:t.qarz,kut:t.kut,tolov:t.tolov,ketgan:t.ketgan});return o(r);}
 return asl(n,a);};API.keshTozala();})();
