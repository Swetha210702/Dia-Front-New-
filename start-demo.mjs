import http from 'node:http';
import {readFile,stat} from 'node:fs/promises';
import {resolve,extname,sep,dirname} from 'node:path';
import {fileURLToPath} from 'node:url';
import {execFile} from 'node:child_process';
const root=resolve(dirname(fileURLToPath(import.meta.url)),'dist');
try{await stat(resolve(root,'index.html'));}catch{console.error('The ready-built website is missing. Run npm ci, then npm run build.');process.exit(1);}
const mime={'.html':'text/html; charset=utf-8','.js':'text/javascript; charset=utf-8','.css':'text/css; charset=utf-8','.json':'application/json; charset=utf-8','.png':'image/png','.jpg':'image/jpeg','.jpeg':'image/jpeg','.svg':'image/svg+xml','.ico':'image/x-icon','.ttf':'font/ttf','.woff':'font/woff','.woff2':'font/woff2','.pdf':'application/pdf','.txt':'text/plain; charset=utf-8'};
const server=http.createServer(async(req,res)=>{
 if(!['GET','HEAD'].includes(req.method)){res.writeHead(405);res.end();return;}
 try{
  const path=decodeURIComponent(new URL(req.url,'http://localhost').pathname);const file=resolve(root,'.'+(path==='/'?'/index.html':path));
  if(file!==root&&!file.startsWith(root+sep)){res.writeHead(403);res.end('Forbidden');return;}
  const bytes=await readFile(file);res.writeHead(200,{'Content-Type':mime[extname(file)]||'application/octet-stream','Content-Length':bytes.length,'Cache-Control':'no-store','X-Content-Type-Options':'nosniff'});res.end(req.method==='HEAD'?undefined:bytes);
 }catch(error){res.writeHead(error.code==='ENOENT'||error.code==='EISDIR'?404:400);res.end('File not found.');}
});
let port=Number(process.env.PORT)||5184;const initial=port;
function listen(){server.listen(port,'127.0.0.1');}
server.on('error',error=>{if(error.code==='EADDRINUSE'&&port<initial+10){port++;listen();}else{console.error('Could not start the demo:',error.message);process.exitCode=1;}});
server.on('listening',()=>{
 const base=`http://localhost:${port}`,url=base+'/?preview=demo&signin=1#create';
 console.log('\nDietograms - packaged web application\n');console.log('Sign in: '+url);console.log('Prefilled assessment: '+base+'/?preview=demo#create');console.log('Corrected draft: '+base+'/?preview=demo&draft=extracted#report-editor');console.log('\nOwner: owner@demo.invalid / DemoOwner123!');console.log('Generator: jordan@demo.invalid / DemoGenerator123!');console.log('\nKeep this window open. Press Ctrl+C to stop. Demo changes reset on refresh.\n');
 if(!process.argv.includes('--no-open')){const command=process.platform==='darwin'?'open':process.platform==='win32'?'explorer.exe':'xdg-open';execFile(command,[url],()=>{});}
});
listen();
