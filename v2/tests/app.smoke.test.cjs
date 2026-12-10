const test = require('node:test');
const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');
const vm = require('node:vm');

test('V2 renders all modules, scopes budget by subbudget and preserves local project data',()=>{
 const root=path.resolve(__dirname,'..');
 const storage=new Map(),elements=new Map();
 const document={
  getElementById(id){if(!elements.has(id))elements.set(id,{id,innerHTML:'',textContent:'',value:'',style:{},files:[],options:[],selectedOptions:[],onclick:null});return elements.get(id)},
  querySelectorAll(){return []}
 };
 const context={console,document,localStorage:{getItem:k=>storage.get(k)||null,setItem:(k,v)=>storage.set(k,v)},confirm:()=>true,setTimeout:()=>0,clearTimeout:()=>{},Blob,URL,FileReader:function(){}};
 context.window=context;vm.createContext(context);
 vm.runInContext(fs.readFileSync(path.join(root,'core.js'),'utf8'),context);
 vm.runInContext(fs.readFileSync(path.join(root,'db.js'),'utf8'),context);
 vm.runInContext(fs.readFileSync(path.join(root,'app.js'),'utf8'),context);
 const views=['home','projects','budget','footer','subbudgets','apu','resources','units','itemCatalog','titleCatalog','templates','revisions','metrados','schedule','valuations','curve','analytic','poly','reports','database'];
 for(const view of views){context.show(view);const html=elements.get('app').innerHTML;assert.equal(typeof html,'string',view+' renders a string');assert.ok(html.length>20,view+' renders visible content');assert.ok(!html.includes('undefined'),view+' has no undefined text');}
 const config=context.GMEDB.config();
 assert.equal(config.url,'https://tjjvbtavaypxrgrkxsxx.supabase.co');
 assert.equal(config.anonKey,'sb_publishable_xAQKWJftYshonYoT4iRtsw_nd6hfkOg');
 assert.ok(storage.has('gme-v2-local'));assert.ok(storage.has('gme-v2-project-vault'));
 context.newProjectModal();document.getElementById('npname').value='Proyecto de prueba';document.getElementById('npcode').value='TEST-002';document.getElementById('npclient').value='Cliente de prueba';document.getElementById('npdays').value='90';elements.get('saveModal').onclick();
 const vault=JSON.parse(storage.get('gme-v2-project-vault'));assert.equal(vault.projects.length,2);
 const createdId=vault.activeId;assert.notEqual(createdId,'P001');
 context.switchProject('P001');assert.equal(JSON.parse(storage.get('gme-v2-local')).projectId,'P001');
 context.switchProject(createdId);assert.equal(JSON.parse(storage.get('gme-v2-local')).project.code,'TEST-002');
 context.switchProject('P001');
 vm.runInContext("d.subbudgets.push({id:'SB_TEST',code:'SB-TEST',name:'Subpresupuesto de prueba'});d.items.push({id:'CH_TEST',subbudgetId:'SB_TEST',kind:'chapter',parentId:null,code:'90',name:'TÍTULO DE PRUEBA',unit:'',qty:0,price:0,apu:[]},{id:'IT_TEST',subbudgetId:'SB_TEST',kind:'item',parentId:'CH_TEST',code:'90.01',name:'Partida aislada',unit:'m',qty:2,price:10,apu:[]});d.activeSubbudgetId='SB_TEST';",context);
 context.show('budget');
 let budgetHtml=elements.get('app').innerHTML;
 assert.match(budgetHtml,/S\/ 20\.00/,'budget total is calculated only from the active subbudget');
 assert.match(budgetHtml,/TÍTULO DE PRUEBA/);
 assert.match(budgetHtml,/Partida aislada/);
 assert.match(budgetHtml,/Parcial \/ subtotal/);
 context.editApu('IT_TEST');
 assert.match(elements.get('app').innerHTML,/Partida aislada/,'APU shortcut opens the selected budget item');
 context.show('budget');
 context.valModal();document.getElementById('vp').value='2026-03';document.getElementById('vd').value='2026-03-31';document.getElementById('vn').value='Prueba mensual';document.getElementById('vq_i3').value='10';elements.get('saveModal').onclick();
 const active=JSON.parse(storage.get('gme-v2-local'));assert.equal(active.valuations.length,1);assert.equal(active.valuations[0].lines[0].qty,10);assert.ok(active.valuations[0].amount>active.valuations[0].directAmount);
 assert.match(fs.readFileSync(path.join(root,'index.html'),'utf8'),/FORMULACIÓN DEL PRESUPUESTO/);
});
