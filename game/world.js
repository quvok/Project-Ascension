const clamp=(n,a,b)=>Math.max(a,Math.min(n,b))
const sites=[
 ['Эйра',0,0,'Дом старосты и площадь Совета'],
 ['Чёрный бор',-19,0,'Старая тропа к печати'],
 ['Руины',19,0,'Восточная арка ведёт в склеп'],
 ['Сосновый дозор',-46,-23,'Дальний лагерь лесничих','Карта лесничего'],
 ['Белая обитель',0,-27,'Монастырь над северной дорогой','Псалтырь'],
 ['Зубцы бури',46,-23,'Развалины на пепельном плато','Громовой осколок'],
 ['Ивовая пристань',-46,26,'Мост и заброшенные склады','Кошель перевозчика'],
 ['Южный торг',0,28,'Рыночная площадь за рекой','Янтарная пряжка'],
 ['Красная застава',46,26,'Последний форт на тракте','Печать гарнизона']
].map(([name,x,z,note,relic],id)=>({name,x,z,note,relic,id}))
const roads=[
 [[-46,-23],[-22,-26],[0,-27],[25,-28],[46,-23]],
 [[-46,-23],[-46,-9],[-46,26],[-23,29],[0,28],[26,27],[46,26],[46,-23]],
 [[-46,0],[-19,0],[0,0],[19,0],[46,0]],
 [[0,-27],[0,-13],[0,-6],[0,0],[0,6],[0,12],[0,14],[0,28]],
 [[-46,-23],[-27,-16],[-19,0],[-27,10],[-46,10]],
 [[46,-16],[32,-14],[26,0],[31,12],[46,12]]
]
const river=x=>17+1.6*Math.sin(x*.15)
// Coordinates are shared by rendering, movement, line of sight and path finding.
function segmentDistance(x,z,a,b){
 let dx=b.x-a.x,dz=b.z-a.z,t=clamp(((x-a.x)*dx+(z-a.z)*dz)/(dx*dx+dz*dz||1),0,1)
 return Math.hypot(x-a.x-t*dx,z-a.z-t*dz)
}
const segments=roads.flatMap(path=>path.slice(1).map(([x,z],i)=>[{x:path[i][0],z:path[i][1]},{x,z}]))
function roadGap(x,z){let d=Infinity;for(let [a,b] of segments)d=Math.min(d,segmentDistance(x,z,a,b));return d}
const props=[],solids=[],bucketsByZone=[new Map(),new Map()]
function cell(x,z){return Math.floor(x/4)*100+Math.floor(z/4)}
function solid(x,z,w,d,kind,round=false,zone=0){
 let o={x,z,w:w/2+.24,d:d/2+.24,kind,round,zone}
 solids.push(o)
 let map=bucketsByZone[zone]
 for(let i=Math.floor((x-o.w)/4);i<=Math.floor((x+o.w)/4);i++)
 for(let j=Math.floor((z-o.d)/4);j<=Math.floor((z+o.d)/4);j++){
 let key=i*100+j;if(!map.has(key))map.set(key,[])
 map.get(key).push(o)
 }
}
function planWorld(){
 function put(key,x,z,size,angle=0,width=true){props.push([key,x,z,size,angle,width])}
 function building(key,x,z,size,angle=0){
 put('building_'+key,x,z,size,angle)
 solid(x,z,size*.91,size*.91,'house')
 }
 function item(key,x,z,w,d=w,angle=0){
 put(key,x,z,w,angle);solid(x,z,w,d,key)
 }
 function arch(x,z,size){
 put('wall_arched',x,z,size)
 for(let side of [-1,1])solid(x+side*size*.405,z,size*.19,.85,'post')
 }
 for(let x of [-46,0,46])for(let sign of [-1,1])solid(x+sign*1.56,river(x),.22,6.2,'rail')
 for(let x of [-10.5,-4,4]){
 let i=[-10.5,-4,4].indexOf(x)
 building(['blacksmith_red','church_blue','home_B_blue'][i],x,-9,5.1)
 building(['home_A_red','tavern_red','market_green'][i],x,9.5,5.1,Math.PI)
 }
 item('building_well_blue',-3,-3,1.9)
 item('tent',-13,-3.9,3,2.7)
 item('barrel_small_stack',4,4,1.05)
 item('table_long_decorated_A',-4,4,2.3,1.4)
 arch(22,-2.8,4)
 for(let a of sites.slice(3)){
 let {x,z,id}=a
 put('torch_lit',x-2.2,z+2.25,1.8,0,false)
 if(id===3){
 for(let k of [-1,1])item('tent',x+5*k,z-6,3.8,3.8)
 item('table_long_decorated_A',x-5,z+3.5,2.6,1.2)
 }
 if(id===4){
 building('church_blue',x,z-5.8,6.6)
 for(let n of [-1,1])building('home_B_blue',x+n*7,z+5,4.5)
 }
 if(id===5){arch(x,z-5,6);for(let n of [-1,1])item('wall',x+n*6,z-5,6,1)}
 if(id===6){
 building('tavern_red',x-6,z,6);item('tent',x+6,z+6.6,3.6)
 for(let k of [-1,1])item('barrel_small_stack',x+3.6*k,z-5,1.5)
 }
 if(id===7){
 building('market_green',x-6,z-4.8,5.5);building('market_green',x+6,z-4.8,5)
 building('home_A_red',x,z+5.2,5)
 }
 if(id===8){
 building('blacksmith_red',x,z+6.9,5.5)
 for(let j of [-1,1]){
 put('wall',x+6*j,z-4.2,5,Math.PI/2);solid(x+6*j,z-4.2,1,5,'wall')
 put('banner_blue',x+3*j,z-3,2,0,false)
 }
 }
 }
 for(let x of [-5,5])solid(x,-5,.44,.44,'torch',true,1)
 for(let x of [-2,2,20,24])solid(x,x>10?-2:-3,.38,.38,'torch',true)
 for(let x of [-1.84,1.84])solid(x,-9,.85,.85,'post',false,1)
 solid(0,-9.6,20,1,'wall',false,1)
 let seed=873,random=()=>((seed=seed*16807%2147483647)/2147483647)
 for(let i=0;i<1220;i++){
 let x=random()*119-59.5,z=random()*71-35.5
 if((Math.abs(x)<26&&Math.abs(z)<11)||sites.some(a=>Math.hypot(x-a.x,z-a.z)<9)||Math.abs(z-river(x))<3.7)continue
 let rock=(x>24&&random()<.7)||i%5===0,w=rock?.65+random()*1.75:1.55+random()*1.45
 if(roadGap(x,z)<2.05+w*.72||solids.some(o=>o.zone===0&&Math.hypot(o.x-x,o.z-z)<Math.max(o.w,o.d)+w*.5+.58))continue
 put(rock?'rock_single_A':i%3?'tree_single_A':'tree_single_B',x,z,w,i)
 solid(x,z,rock?w:w*.29,rock?w:w*.29,rock?'rock':'tree',true)
 }
}
planWorld()
export {sites,roads,river,segmentDistance,segments,roadGap,props,solids,bucketsByZone,cell}
