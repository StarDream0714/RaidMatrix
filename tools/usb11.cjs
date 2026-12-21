const http=require('node:http'), fs=require('node:fs')
http.createServer((req,res)=>{
 if(req.url!=='/'||req.method!=='GET'){res.writeHead(404);res.end();return}
 res.writeHead(200,{'Content-Type':'text/html; charset=utf-8','Cache-Control':'no-store'})
 res.end(fs.readFileSync('build/RaidMatrix.html'))
}).listen(51811,'127.0.0.1',()=>console.log('Ready'))
