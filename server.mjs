import {createServer} from 'vite';
const server=await createServer({configLoader:'native'});
await server.listen();
server.printUrls();
