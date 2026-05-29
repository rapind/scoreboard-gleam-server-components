import {strict as assert} from "node:assert";

let pathAttr="/games",clickHandler=null,popHandler=null;
const mockHistory={pushState:(_,__,u)=>{globalThis.window.location.pathname=u}};
const el={getAttribute:n=>n==="route"?"/lustre/ws/public?path=%2Fgames":n==="path"?pathAttr:null,setAttribute:(n,v)=>{if(n==="path")pathAttr=v}};
globalThis.document={querySelector:()=>el,addEventListener:(e,h)=>{if(e==="click")clickHandler=h;if(e==="popstate")popHandler=h}};
globalThis.window={location:{pathname:"/games",host:"localhost"},history:mockHistory,addEventListener:(e,h)=>{if(e==="popstate")popHandler=h}};
globalThis.history=mockHistory;

const client=await import("../build/dev/javascript/client/client.mjs");
client.main();

function fireClick(href){if(!clickHandler)return false;let p=false;clickHandler({target:{closest:()=>({getAttribute:n=>n==="href"?href:null,href:"http://localhost"+href,host:"localhost"})},preventDefault:()=>{p=true},metaKey:false,ctrlKey:false,shiftKey:false,altKey:false});return p}

assert.equal(fireClick("/standings"),true,"public mount intercepts /standings");
assert.equal(pathAttr,"/standings","path updated on click");
assert.equal(globalThis.window.location.pathname,"/standings","history updated");

assert.equal(fireClick("/admin"),false,"public mount does not intercept /admin");

globalThis.window.location.pathname="/standings";
if(popHandler)popHandler();
assert.equal(pathAttr,"/standings","popstate updates path");

globalThis.window.location.pathname="/admin";
if(popHandler)popHandler();
assert.equal(pathAttr,"/standings","popstate to admin ignored");

console.log("DOM smoke test passed");
process.exit(0);
