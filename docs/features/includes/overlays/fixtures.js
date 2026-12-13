// A small local Products contract keeps the checks independent of GitHub.
const fs = require('node:fs')
const gateway = process.argv[2] === '2'
const operation = {
  responses: {200: {description: 'Product', content: {'text/plain': {schema: {type: 'string'}}}}},
  ...(gateway && {security: [{ProductsApiKey: []}]})
}
const id = {name: 'id', in: 'path', required: true, schema: {type: 'integer'}}
const spec = {
  openapi: '3.0.0', info: {title: 'Products', version: '1'},
  paths: {'/products': {post: operation}, '/products/{id}': {put: {...operation, parameters: [id]}}},
  components: gateway ? {securitySchemes: {ProductsApiKey: {type: 'apiKey', in: 'header', name: 'Authorization'}}} : {schemas: {}}
}
fs.writeFileSync('api_products_v1.yaml', JSON.stringify(spec))
for (const role of ['consumers', 'providers']) {
  const consumer = role === 'consumers'
  const dir = consumer
    ? 'examples/consumers/api_products_v1/consumer1_examples'
    : 'examples/providers/api_products_v1'
  fs.mkdirSync(dir, {recursive: true})
  fs.writeFileSync(dir + '/update.json', JSON.stringify({
    'http-request': {method: 'PUT', path: consumer ? '/products/956' : '/products/123',
      headers: consumer ? {Authorization: 'example-api-key'} : {}},
    'http-response': {status: 200, headers: {'Content-Type': 'text/plain'}, body: role}
  }))
}
