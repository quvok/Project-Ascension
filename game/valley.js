// The quest state is plain save data. No renderer or DOM dependencies.
export const kiln={x:-8,z:3}
export const packPeace='Стая ушла к реке'
export const fence='Ограда оплачена'
export const sentryPosts=[[-6,-2.5],[-6,-1.5],[-6,1.5],[-6,2.5]]
export function packHint(s){
 if(s.q[1])return s.q[1]
 if(s.scent)return 'У западной дороги дымится яма. Залей её «Росой» или приведи Вея к яме.'
 if(s.askedOrs)return 'Осмотри тлеющую яму к западу от площади. Вей ждёт у леса. Орс берёт 12 монет за ограду.'
 return 'Орс у восточного края площади ищет помощь. Волки подходят слишком близко.'
}
export function quench(s,point,radius,resolve){
 if(s.zone||s.q[1]||Math.hypot(point.x-kiln.x,point.z-kiln.z)>radius)return false
 for(const u of s.units)if(u.kind==='wolf'&&u.hp){
   u.zone=-2
   u.alert=false
 }
 resolve(1,packPeace)
 return true
}
export function schedule(s,homes,move,clear){
 if(s.zone||s.fight)return
 const evening=s.time>=18||s.time<6
 const noon=s.time>=12&&s.time<15
 for(const u of s.units){
   if(u.kind!=='npc'||!u.hp||u.zone!==0||u.pause)continue
   const [,x,z]=homes[u.id]
   const stop=evening?({0:[-2,-1],1:[2,-1],2:[0,-2],6:[2,3],7:[-8,4]})[u.id]:
     noon?({0:[-1,2],1:[3,4],4:[3,-1],6:[4,3]})[u.id]:null
   const [tx,tz]=stop||[x,z]
   const to={x:tx,z:tz}
   if((u.x!==tx||u.z!==tz)&&clear(u,to))move(u,to,.55)
 }
}
export function intent(s,u){
 if(u.pause)return 'Время остановлено'
 if(u.stun)return 'Оглушение'
 if(u.kind==='boss'&&s.round%3===0)return 'Звон · радиус 6 м'
 if(u.kind==='shade')return 'Чары · 5 м'
 return u.kind==='wolf'?'Укус · 1,8 м':'Удар · 1,8 м'
}
