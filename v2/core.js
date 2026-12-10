/* GME Project V2 — motor de dominio independiente de la interfaz.
 * No sustituye la validación normativa ni los cálculos aprobados del expediente.
 */
(function(root){
'use strict';
const num=(v,label='valor')=>{const n=Number(v);if(!Number.isFinite(n))throw new Error(label+' debe ser numérico y finito');return n};
const round=(v,d=2)=>{const p=10**d;return Math.round((num(v)*p)+Number.EPSILON)/p};
const sum=(xs,fn)=>xs.reduce((a,x)=>a+fn(x),0);
function validateBudget(items){
 const errors=[],codes=new Set(),ids=new Set();
 const byId=new Map(items.map(x=>[x.id,x]));
 for(const x of items){
  if(x.kind==='chapter' && x.parentId)errors.push('Un título no puede tener elemento superior: '+x.code);
  if(x.kind!=='chapter'){
   const parent=byId.get(x.parentId);
   if(!parent)errors.push('Falta elemento superior para '+x.code);
   else if(x.kind==='subchapter' && parent.kind!=='chapter')errors.push('Un subtítulo debe depender de un título: '+x.code);
   else if(x.kind==='item' && !['chapter','subchapter'].includes(parent.kind))errors.push('Una partida debe depender de un título o subtítulo: '+x.code);
  }
  if(x.parentId){const seen=new Set([x.id]);let parent=byId.get(x.parentId);while(parent){if(seen.has(parent.id)){errors.push('Se detectó una referencia circular en '+x.code);break}seen.add(parent.id);parent=byId.get(parent.parentId)}}
  if(!x.id)errors.push('Existe una fila sin identificador');
  if(ids.has(x.id))errors.push('Identificador duplicado: '+x.id);ids.add(x.id);
  if(!String(x.code||'').trim())errors.push('Fila sin código: '+(x.name||x.id));
  if(codes.has(x.code))errors.push('Código duplicado: '+x.code);codes.add(x.code);
  if(!String(x.name||'').trim())errors.push('Descripción vacía: '+x.code);
  if(!['chapter','subchapter','item'].includes(x.kind))errors.push('Tipo de fila no válido: '+x.code);
  if(x.kind==='item'){
   if(num(x.qty,'Metrado')<0||num(x.price,'Precio unitario')<0)errors.push('Metrado o precio negativo: '+x.code);
   if(!x.unit)errors.push('Partida sin unidad: '+x.code);
  }
 }
 return {valid:errors.length===0,errors};
}
function calcBudget(data){
 const items=data.items.filter(x=>x.kind==='item');
 const direct=sum(items,x=>num(x.qty,'Metrado')*num(x.price,'Precio unitario'));
 const gg=direct*num(data.gg||0,'Gastos generales')/100;
 const util=direct*num(data.util||0,'Utilidad')/100;
 const baseSubtotal=direct+gg+util;
 const extraLines=(data.footerLines||[]).map(line=>{
  const value=num(line.value||0,'Valor de pie'),base=line.base==='subtotal'?baseSubtotal:direct;
  const amount=line.mode==='percent'?base*value/100:value;
  return {id:line.id,name:String(line.name||'Otros costos'),mode:line.mode==='percent'?'percent':'fixed',base:line.base==='subtotal'?'subtotal':'direct',value,amount:round(amount)};
 });
 const extras=sum(extraLines,x=>x.amount),subtotal=baseSubtotal+extras;
 const igv=subtotal*num(data.igv||0,'IGV')/100;
 const result={direct:round(direct),gg:round(gg),utility:round(util),subtotal:round(subtotal),igv:round(igv),total:round(subtotal+igv)};
 if(extraLines.length){result.extras=round(extras);result.extraLines=extraLines}
 return result;
}
function calcApu(lines,resources){
 const byId=new Map(resources.map(r=>[r.id,r]));
 const details=lines.map(line=>{
  const r=byId.get(line.rid);
  if(!r && line.unitPriceSnapshot===undefined) return {rid:line.rid,missing:true,quantity:num(line.factor,'Factor'),unitPrice:0,partial:0};
  const q=num(line.factor,'Factor'),p=num(line.unitPriceSnapshot??r.price,'Precio recurso');
  if(q<0||p<0)throw new Error('El factor y el precio del recurso no pueden ser negativos');
  return {rid:line.rid,description:line.descriptionSnapshot??r?.name,resourceType:line.typeSnapshot??r?.type,unit:line.unitSnapshot??r?.unit,quantity:q,unitPrice:p,partial:round(q*p,4),snapshot:line.unitPriceSnapshot!==undefined};
 });
 return {details,cost:round(sum(details,x=>x.partial),4),hasMissing:details.some(x=>x.missing)};
}
function validatePolynomial(monomials){
 const errors=[];
 if(monomials.length===0)errors.push('Agregue al menos un monomio');
 if(monomials.length>8)errors.push('La fórmula supera ocho monomios');
 monomials.forEach((m,i)=>{
  if(!Number.isFinite(Number(m.coef))||Number(m.coef)<0.05)errors.push('Coeficiente menor que 0.05 o no válido en monomio '+(i+1));
  const iu=String(m.iu||'').split(',').map(x=>x.trim()).filter(Boolean);
  if(!iu.length)errors.push('Falta IU en monomio '+(i+1));
  if(iu.some(code=>!/^\d{2}(?:-\d+)?$/.test(code)))errors.push('Formato de IU no válido en monomio '+(i+1));
  if(iu.length>3)errors.push('Más de tres IU en monomio '+(i+1));
 });
 const coefficientSum=sum(monomials,m=>Number(m.coef)||0);
 if(Math.abs(coefficientSum-1)>0.0001)errors.push('La suma de coeficientes debe ser 1.0000');
 return {valid:errors.length===0,errors,coefficientSum:round(coefficientSum,4)};
}
function calcPolynomial(monomials){
 const validation=validatePolynomial(monomials),details=[];let factor=0;
 monomials.forEach((m,i)=>{
  const codes=String(m.iu||'').split(',').map(x=>x.trim()).filter(Boolean);
  if(codes.length!==1||!(Number(m.baseIndex)>0)||!(Number(m.currentIndex)>0)){details.push({index:i+1,calculable:false,reason:codes.length!==1?'Requiere un solo IU por monomio para este cálculo': 'Faltan índices base y/o actual'});return}
  const ratio=Number(m.currentIndex)/Number(m.baseIndex),part=Number(m.coef)*ratio;factor+=part;
  details.push({index:i+1,iu:codes[0],ratio,coefficient:Number(m.coef),partial:part,calculable:true});
 });
 const calculable=validation.valid&&details.length===monomials.length&&details.every(x=>x.calculable);
 return {valid:validation.valid,calculable,details,factor:calculable?round(factor,6):null,adjustment:calculable?round(factor-1,6):null,errors:validation.errors};
}
function parseDependencies(task){
 if(Array.isArray(task.dependencies))return task.dependencies.map(d=>({name:String(d.predecessor||d.name||'').trim(),type:String(d.type||'FS').toUpperCase(),lag:Number(d.lag||0)})).filter(d=>d.name);
 return String(task.pred||'').split(',').map(x=>x.trim()).filter(Boolean).map(token=>{
  const m=token.match(/^(.*?)(?::(FS|SS|FF|SF)([+-]\d+(?:\.\d+)?)?)?$/i);
  return {name:(m?.[1]||token).trim(),type:(m?.[2]||'FS').toUpperCase(),lag:Number(m?.[3]||0)};
 });
}
function scheduleCPM(tasks){
 const ids=new Set(),byName=new Map();
 tasks.forEach((t,i)=>{if(!t.name)throw new Error('Actividad '+(i+1)+' sin nombre');if(ids.has(t.name))throw new Error('Nombre de actividad duplicado: '+t.name);ids.add(t.name);byName.set(t.name,t)});
 const state=new Map(),result=new Map();
 function visit(t){
  if(state.get(t.name)===1)throw new Error('Se detectó un ciclo en las precedencias');
  if(state.get(t.name)===2)return result.get(t.name);
  state.set(t.name,1);
  const duration=Math.max(0,num(t.days,'Duración')),deps=parseDependencies(t);
  const links=deps.map(dep=>{
   if(!['FS','SS','FF','SF'].includes(dep.type))throw new Error('Tipo de vínculo no válido: '+dep.type);
   const p=byName.get(dep.name);if(!p)throw new Error('Predecesora no encontrada: '+dep.name);
   if(dep.name===t.name)throw new Error('Una actividad no puede depender de sí misma: '+t.name);
   const predecessor=visit(p);return {...dep,predecessor};
  });
  const constraints=links.map(d=>{
   if(d.type==='FS')return d.predecessor.earlyFinish+d.lag;
   if(d.type==='SS')return d.predecessor.earlyStart+d.lag;
   if(d.type==='FF')return d.predecessor.earlyFinish+d.lag-duration;
   return d.predecessor.earlyStart+d.lag-duration;
  });
  const es=Math.max(0,...constraints),ef=es+duration;
  const row={name:t.name,duration,earlyStart:es,earlyFinish:ef,predecessors:links.map(x=>x.name),dependencies:links.map(({name,type,lag})=>({name,type,lag}))};
  state.set(t.name,2);result.set(t.name,row);return row;
 }
 tasks.forEach(visit);
 const projectDuration=Math.max(0,...[...result.values()].map(x=>x.earlyFinish));
 const successors=new Map(tasks.map(t=>[t.name,[]]));
 tasks.forEach(t=>parseDependencies(t).forEach(dep=>successors.get(dep.name)?.push({successor:t.name,type:dep.type,lag:dep.lag})));
 const ordered=[...result.values()].reverse();
 for(const row of ordered){
  const links=successors.get(row.name)||[];
  const candidates=links.map(link=>{
   const s=result.get(link.successor),lag=link.lag||0;
   if(link.type==='FS')return s.lateStart-lag;
   if(link.type==='SS')return s.lateStart-lag+row.duration;
   if(link.type==='FF')return s.lateFinish-lag;
   return s.lateFinish-lag+row.duration;
  });
  row.lateFinish=candidates.length?Math.min(...candidates):projectDuration;
  row.lateStart=row.lateFinish-row.duration;
  row.totalFloat=row.lateStart-row.earlyStart;
  row.critical=Math.abs(row.totalFloat)<1e-8;
 }
 return {duration:projectDuration,activities:[...result.values()]};
}
function forecastCPM(tasks,asOfDay){
 const base=scheduleCPM(tasks),byName=new Map(tasks.map(t=>[t.name,t])),baseByName=new Map(base.activities.map(a=>[a.name,a])),state=new Map(),forecast=new Map();
 function visit(t){
  if(state.get(t.name)===1)throw new Error('Ciclo en proyección de plazo');
  if(state.get(t.name)===2)return forecast.get(t.name);
  state.set(t.name,1);
  const planned=baseByName.get(t.name),links=parseDependencies(t).map(dep=>({...dep,predecessor:visit(byName.get(dep.name))}));
  const constraints=links.map(d=>d.type==='FS'?d.predecessor.forecastFinish+d.lag:d.type==='SS'?d.predecessor.forecastStart+d.lag:d.type==='FF'?d.predecessor.forecastFinish+d.lag-planned.duration:d.predecessor.forecastStart+d.lag-planned.duration);
  const start=Math.max(planned.earlyStart,...constraints);
  const progress=Math.max(0,Math.min(100,num(t.progress??0,'Avance de actividad')));
  let remaining=0,finish,forecastStart=start;
  if(progress>=100){finish=Math.max(planned.earlyFinish,start)}
  else if(asOfDay<=start){remaining=planned.duration;forecastStart=start;finish=start+remaining}
  else if(progress<=0){remaining=planned.duration;forecastStart=Math.max(asOfDay,start);finish=forecastStart+remaining}
  else{
   const elapsed=Math.max(1,asOfDay-planned.earlyStart),rate=progress/elapsed;
   remaining=(100-progress)/rate;forecastStart=Math.max(asOfDay,start);finish=forecastStart+remaining;
  }
  const row={name:t.name,plannedStart:planned.earlyStart,plannedFinish:planned.earlyFinish,progress,forecastStart,forecastFinish:finish,remainingDays:remaining,delayDays:Math.max(0,finish-planned.earlyFinish)};
  state.set(t.name,2);forecast.set(t.name,row);return row;
 }
 tasks.forEach(visit);
 const rows=[...forecast.values()],projectedDuration=Math.max(0,...rows.map(x=>x.forecastFinish));
 return {plannedDuration:base.duration,projectedDuration,delayDays:Math.max(0,projectedDuration-base.duration),activities:rows};
}
function cumulativeValuations(vals){
 let acc=0;return vals.slice().sort((a,b)=>String(a.date).localeCompare(String(b.date))).map(v=>{acc+=num(v.amount,'Valorización');return {...v,cumulative:round(acc),percent:0}});
}
root.GMECore=Object.freeze({round,validateBudget,calcBudget,calcApu,validatePolynomial,calcPolynomial,scheduleCPM,forecastCPM,cumulativeValuations});
})(window);
