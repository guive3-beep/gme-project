const test = require('node:test');
const assert = require('node:assert/strict');
const fs = require('node:fs');
const vm = require('node:vm');

test('all local application modules render with seeded data and no Supabase connection',()=>{
 const storage=new Map();
 const elements=new Map();
 const document={
  getElementById(id){if(!elements.has(id))elements.set(id,{id,innerHTML:'',textContent:'',value:'',style:{},files:[],onclick:null});return elements.get(id)},
  querySelectorAll(){return []}
 };
 const context={console,document,localStorage:{getItem:k=>storage.get(k)||null,setItem:(k,v)=>storage.set(k,v)},confirm:()=>true,setTimeout:()=>0,clearTimeout:()=>{},Blob,URL,FileReader:function(){}};
 context.window=context;
 vm.createContext(context);
 vm.runInContext(fs.readFileSync(require.resolve('../core.js'),'utf8'),context);
 vm.runInContext(fs.readFileSync(require.resolve('../db.js'),'utf8'),context);
 vm.runInContext(fs.readFileSync(require.resolve('../app.js'),'utf8'),context);
 const views=['home','projects','budget','subbudgets','apu','resources','units','itemCatalog','templates','revisions','metrados','schedule','valuations','curve','analytic','poly','reports','database'];
 for(const view of views){
  context.show(view);
  const html=elements.get('app').innerHTML;
  assert.equal(typeof html,'string',view+' renders a string');
  assert.ok(html.length>20,view+' renders visible content');
  assert.ok(!html.includes('undefined'),view+' has no undefined text');
 }
 assert.ok(storage.has('gme-v2-local'));
 assert.ok(storage.has('gme-v2-project-vault'));
});
