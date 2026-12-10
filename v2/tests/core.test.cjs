const test = require('node:test');
const assert = require('node:assert/strict');
global.window = global;
require('../core.js');
const C = global.GMECore;

test('budget totals are deterministic and separate tax',()=>{
 const x=C.calcBudget({items:[{kind:'item',qty:2,price:100},{kind:'chapter',qty:0,price:0}],gg:10,util:5,igv:18});
 assert.deepEqual(x,{direct:200,gg:20,utility:10,subtotal:230,igv:41.4,total:271.4});
});
test('budget rejects duplicate codes',()=>{
 const r=C.validateBudget([{id:'1',code:'01',name:'A',kind:'chapter'},{id:'2',code:'01',name:'B',kind:'item',unit:'m',qty:1,price:1}]);
 assert.equal(r.valid,false);assert.ok(r.errors.some(x=>x.includes('Código duplicado')));
});
test('APU returns missing resource flag and computed cost',()=>{
 const r=C.calcApu([{rid:'cement',factor:2},{rid:'unknown',factor:1}],[{id:'cement',name:'Cemento',type:'Materiales',unit:'bolsa',price:30}]);
 assert.equal(r.cost,60);assert.equal(r.hasMissing,true);
});
test('polynomial validation checks sum and monomial limits',()=>{
 assert.equal(C.validatePolynomial([{name:'MO',coef:.4,iu:'47-01'},{name:'MAT',coef:.6,iu:'21-01'}]).valid,true);
 assert.equal(C.validatePolynomial([{name:'MO',coef:.4,iu:'47-01'}]).valid,false);
});
test('CPM detects dependencies, float and cycles',()=>{
 const r=C.scheduleCPM([{name:'A',days:3,pred:''},{name:'B',days:2,pred:'A'},{name:'C',days:4,pred:'A'},{name:'D',days:1,pred:'B,C'}]);
 assert.equal(r.duration,8);
 assert.equal(r.activities.find(x=>x.name==='C').critical,true);
 assert.throws(()=>C.scheduleCPM([{name:'A',days:1,pred:'B'},{name:'B',days:1,pred:'A'}]),/ciclo/i);
});

test('budget hierarchy requires valid parent types and detects cycles',()=>{
 const valid=C.validateBudget([
  {id:'c',code:'01',name:'Título',kind:'chapter',parentId:null},
  {id:'s',code:'01.01',name:'Subtítulo',kind:'subchapter',parentId:'c'},
  {id:'i',code:'01.01.01',name:'Partida',kind:'item',parentId:'s',unit:'m',qty:1,price:2}
 ]);
 assert.equal(valid.valid,true);
 const cycle=C.validateBudget([
  {id:'c',code:'01',name:'Título',kind:'chapter',parentId:'s'},
  {id:'s',code:'01.01',name:'Subtítulo',kind:'subchapter',parentId:'c'}
 ]);
 assert.equal(cycle.valid,false);
 assert.ok(cycle.errors.some(x=>x.includes('circular')));
});

test('APU price snapshots are not changed by catalog price updates',()=>{
 const line={rid:'cement',factor:2,unitPriceSnapshot:31,descriptionSnapshot:'Cemento',typeSnapshot:'Materiales',unitSnapshot:'bolsa'};
 const r=C.calcApu([line],[{id:'cement',name:'Cemento actualizado',type:'Materiales',unit:'bolsa',price:40}]);
 assert.equal(r.cost,62);
 assert.equal(r.details[0].unitPrice,31);
 assert.equal(r.details[0].snapshot,true);
});
test('polynomial K factor uses entered base and current indices',()=>{
 const r=C.calcPolynomial([{name:'MO',coef:.4,iu:'47-01',baseIndex:100,currentIndex:110},{name:'MAT',coef:.6,iu:'21-01',baseIndex:200,currentIndex:220}]);
 assert.equal(r.calculable,true);
 assert.equal(r.factor,1.1);
 assert.equal(r.adjustment,.1);
});
test('polynomial rejects malformed IU format',()=>{
 const r=C.validatePolynomial([{name:'MO',coef:1,iu:'invalid'}]);
 assert.equal(r.valid,false);
 assert.ok(r.errors.some(x=>x.includes('Formato de IU')));
});
test('monthly valuation cumulative quantities can be summed deterministically',()=>{
 const r=C.cumulativeValuations([{date:'2026-02-01',amount:25},{date:'2026-01-01',amount:10}]);
 assert.equal(r[1].cumulative,35);
});

test('forecast CPM estimates remaining duration from declared progress',()=>{
 const r=C.forecastCPM([{name:'A',days:10,pred:'',progress:50},{name:'B',days:5,pred:'A',progress:0}],10);
 assert.equal(r.plannedDuration,15);
 assert.equal(r.projectedDuration,25);
 assert.equal(r.delayDays,10);
});

test('CPM supports SS, FF and SF links with lag',()=>{
 const r=C.scheduleCPM([
  {name:'A',days:5,pred:''},
  {name:'B',days:3,pred:'A:SS+2'},
  {name:'C',days:2,pred:'B:FF+1'},
  {name:'D',days:2,pred:'A:SF+1'}
 ]);
 const by=new Map(r.activities.map(x=>[x.name,x]));
 assert.equal(by.get('B').earlyStart,2);
 assert.equal(by.get('C').earlyStart,4);
 assert.equal(by.get('D').earlyStart,0);
 assert.equal(r.duration,6);
});

test('budget footer lines support fixed amounts and percentages',()=>{
 const r=C.calcBudget({items:[{kind:'item',qty:2,price:100}],gg:10,util:5,igv:18,footerLines:[{name:'Supervisión',mode:'percent',base:'direct',value:10},{name:'Otros',mode:'fixed',value:100}]});
 assert.equal(r.extras,120);
 assert.equal(r.subtotal,350);
 assert.equal(r.total,413);
});
