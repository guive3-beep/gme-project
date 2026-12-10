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
