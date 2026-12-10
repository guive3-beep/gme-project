const test = require('node:test');
const assert = require('node:assert/strict');
const fs = require('node:fs');
const vm = require('node:vm');

test('all local application modules render with seeded data and no Supabase connection',()=>{
 const storage=new Map();
 const elements=new Map();
 const document={
  getElementById(id){if(!elements.has(id))elements.set(id,{id,innerHTML:'',textContent:'',value:'',style:{},files:[],options:[],selectedOptions:[],onclick:null});return elements.get(id)},
  querySelectorAll(){return []}
 };
 const context={console,document,localStorage:{getItem:k=>storage.get(k)||null,setItem:(k,v)=>storage.set(k,v)},confirm:()=>true,setTimeout:()=>0,clearTimeout:()=>{},Blob,URL,FileReader:function(){}};
 context.window=context;
 vm.createContext(context);
 vm.runInContext(fs.readFileSync(require.resolve('../core.js'),'utf8'),context);
 vm.runInContext(fs.readFileSync(require.resolve('../db.js'),'utf8'),context);
 vm.runInContext(fs.readFileSync(require.resolve('../app.js'),'utf8'),context);
 const views=['home','projects','budget','footer','subbudgets','apu','resources','units','itemCatalog','titleCatalog','templates','revisions','metrados','schedule','valuations','curve','analytic','poly','reports','database'];
 for(const view of views){
  context.show(view);
  const html=elements.get('app').innerHTML;
  assert.equal(typeof html,'string',view+' renders a string');
  assert.ok(html.length>20,view+' renders visible content');
  assert.ok(!html.includes('undefined'),view+' has no undefined text');
 }
 const sbConfig=context.GMEDB.config();
 assert.equal(sbConfig.url,'https://tjjvbtavaypxrgrkxsxx.supabase.co');
 assert.equal(sbConfig.anonKey,'sb_publishable_xAQKWJftYshonYoT4iRtsw_nd6hfkOg');
 assert.ok(storage.has('gme-v2-local'));
 assert.ok(storage.has('gme-v2-project-vault'));
 context.newProjectModal();
 document.getElementById('npname').value='Proyecto de prueba';
 document.getElementById('npcode').value='TEST-002';
 document.getElementById('npclient').value='Cliente de prueba';
 document.getElementById('npdays').value='90';
 elements.get('saveModal').onclick();
 let vault=JSON.parse(storage.get('gme-v2-project-vault'));
 assert.equal(vault.projects.length,2);
 const createdId=vault.activeId;
 assert.notEqual(createdId,'P001');
 context.switchProject('P001');
 assert.equal(JSON.parse(storage.get('gme-v2-local')).projectId,'P001');
 context.switchProject(createdId);
 assert.equal(JSON.parse(storage.get('gme-v2-local')).project.code,'TEST-002');
 context.switchProject('P001');
 context.show('budget');
 context.itemModal('item');
 document.getElementById('kind').value='item';
 document.getElementById('parentId').value='i1';
 document.getElementById('code').value='99.99.01';
 document.getElementById('name').value='Partida de prueba';
 document.getElementById('unit').value='m';
 document.getElementById('qty').value='20';
 document.getElementById('price').value='5';
 document.getElementById('saveModal').onclick();
 assert.match(elements.get('app').innerHTML,/Partida de prueba/);
 context.valModal();
 document.getElementById('vp').value='2026-03';
 document.getElementById('vd').value='2026-03-31';
 document.getElementById('vn').value='Prueba mensual';
 document.getElementById('vq_i3').value='10';
 document.getElementById('saveModal').onclick();
 const active=JSON.parse(storage.get('gme-v2-local'));
 assert.equal(active.valuations.length,1);
 assert.equal(active.valuations[0].lines[0].qty,10);
 assert.ok(active.valuations[0].amount>active.valuations[0].directAmount);
});

assert.match(fs.readFileSync(path.join(root,'index.html'),'utf8'),/FORMULACIÓN DEL PRESUPUESTO/);
