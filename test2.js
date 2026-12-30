const fs=require('fs');
eval(fs.readFileSync('core.js','utf8')+fs.readFileSync('machine.js','utf8')+';globalThis.M=Machine;globalThis.asm=assemble;globalThis.CPU_=CPU;');
let fail=0;const eq=(n,a,b)=>{if(a!==b){fail++;console.log('FAIL',n,a,b)}};
// CPU gegen Referenzrechnung: ADD/SUB-Flags und DAA ueber alle BCD-Paare
const c=new CPU_(()=>0,()=>{});
for(let x=0;x<256;x++)for(let y=0;y<256;y++){
 const s=v=>v<128?v:v-256;
 c.cc=0xC0;let r=c.add(x,y,0);eq('addV',!!(c.cc&2),s(x)+s(y)>127||s(x)+s(y)<-128);eq('addC',c.cc&1,x+y>255?1:0);
 c.cc=0xC0;r=c.sub(x,y,0);eq('subV',!!(c.cc&2),s(x)-s(y)>127||s(x)-s(y)<-128);eq('subC',c.cc&1,x<y?1:0);if(fail>5)break;}
const bcd=v=>((v/10|0)<<4)|v%10;
for(let x=0;x<100;x++)for(let y=0;y<100;y++){c.cc=0xC0;c.a=c.add(bcd(x),bcd(y),0);c.daa();eq('daa',c.a,bcd((x+y)%100));eq('daaC',c.cc&1,x+y>99?1:0);if(fail>5)break;}
for(let i=1;i<=5;i++){
 const m=new M(fs.readFileSync('monitor.asm','utf8'),fs.readFileSync('basic.asm','utf8'));let o='';m.out=v=>o+=String.fromCharCode(v);
 const p=asm(fs.readFileSync(`ex/${i}.asm`,'utf8'));eq('asm'+i,p.errors.length,0);if(p.errors.length)console.log(p.errors);
 p.chunks.forEach(k=>k.data.forEach((b,j)=>m.ram[k.org+j]=b));
 const run=n=>{for(let j=0;j<n;j++)m.cpu.step()};run(20000);m.switches=0xA5;for(const ch of 'G0100\r')m.rx.push(ch.charCodeAt(0));
 run(600000);if(i==5){m.cpu.irqLine=true;run(100);m.cpu.irqLine=true;run(100);}
 console.log(i,'leds',m.leds,'illegal',m.cpu.illegal,JSON.stringify(o.slice(-260)));
 if(i==2){m.cpu.nmiPending=true;o='';run(20000);console.log(JSON.stringify(o))}
}
const m=new M(fs.readFileSync('monitor.asm','utf8'),fs.readFileSync('basic.asm','utf8'));let o='';m.out=v=>o+=String.fromCharCode(v);
for(const ch of 'L\rS106020086123926\rS9030000FC\rD200\r')m.rx.push(ch.charCodeAt(0));for(let j=0;j<600000;j++)m.cpu.step();console.log(o.slice(-330));
console.log('fails',fail);
