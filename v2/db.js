/* Conector opcional Supabase v2. Requiere supabase-js v2 cargado desde CDN. */
(function(root){
'use strict';
const KEY='gme-v2-supabase-config';
const CONFIG_VERSION='gme-supabase-project-2026-12';
const DEFAULT_CONFIG=Object.freeze({
 url:'https://tjjvbtavaypxrgrkxsxx.supabase.co',
 anonKey:'sb_publishable_xAQKWJftYshonYoT4iRtsw_nd6hfkOg'
});
let client=null;
function config(){
 try{
  const saved=JSON.parse(localStorage.getItem(KEY)||'{}');
  if(saved.version===CONFIG_VERSION)return {...DEFAULT_CONFIG,...saved};
 }catch{}
 return {...DEFAULT_CONFIG};
}
function saveConfig(url,anonKey){
 const u=String(url||'').trim().replace(/\/$/,'');
 const k=String(anonKey||'').trim();
 if(!/^https:\/\/[a-z0-9-]+\.supabase\.co$/i.test(u))throw new Error('URL Supabase no válida');
 if(!k)throw new Error('Falta la clave pública anon/publishable');
 localStorage.setItem(KEY,JSON.stringify({version:CONFIG_VERSION,url:u,anonKey:k}));
 client=null;return true;
}
function getClient(){
 const c=config();
 if(!c.url||!c.anonKey)throw new Error('Configura primero el proyecto Supabase');
 if(!root.supabase?.createClient)throw new Error('No se cargó supabase-js. Revisa tu conexión a internet o el CDN.');
 if(!client)client=root.supabase.createClient(c.url,c.anonKey,{auth:{persistSession:true,autoRefreshToken:true,detectSessionInUrl:true}});
 return client;
}
async function test(){
 const sb=getClient();
 const {data,error}=await sb.auth.getSession();if(error)throw error;
 const {error:dbError}=await sb.from('organizations').select('id').limit(1);
 const schemaReady=!dbError;
 return {
  connected:true,
  schemaReady,
  schemaError:dbError?.message||null,
  authenticated:!!data.session,
  user:data.session?.user?.email||null
 };
}
async function signIn(email,password){const {data,error}=await getClient().auth.signInWithPassword({email,password});if(error)throw error;return data}
async function signUp(email,password){const {data,error}=await getClient().auth.signUp({email,password});if(error)throw error;return data}
async function signOut(){const {error}=await getClient().auth.signOut();if(error)throw error}
async function session(){const {data,error}=await getClient().auth.getSession();if(error)throw error;return data.session}
async function organizations(){const {data,error}=await getClient().from('organization_members').select('organization_id,role,organizations(id,name,tax_id)').order('created_at');if(error)throw error;return data}
async function createOrganization(name,taxId){const {data,error}=await getClient().rpc('gme_create_organization',{org_name:name,org_tax_id:taxId||null});if(error)throw error;return data}
async function projects(orgId){const {data,error}=await getClient().from('projects').select('*').eq('organization_id',orgId).order('created_at',{ascending:false});if(error)throw error;return data}
async function createProject(project){const {data,error}=await getClient().from('projects').insert(project).select().single();if(error)throw error;return data}
root.GMEDB=Object.freeze({config,saveConfig,getClient,test,signIn,signUp,signOut,session,organizations,createOrganization,projects,createProject});
})(window);
