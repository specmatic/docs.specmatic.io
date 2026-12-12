require('node:http').createServer((req, res) => {
  if (req.headers.authorization || req.url === '/products/956') res.statusCode = 403
  res.setHeader('Content-Type', 'text/plain')
  res.end('providers')
}).listen(8080)
