const request = require('supertest')
const app = require('../src/app')

describe('cicd-docker-app', () => {
  test('GET / returns service info', async () => {
    const res = await request(app).get('/')
    expect(res.status).toBe(200)
    expect(res.body).toHaveProperty('name', 'cicd-docker-app')
    expect(res.body).toHaveProperty('version')
    expect(res.body).toHaveProperty('build')
  })

  test('GET /health returns ok', async () => {
    const res = await request(app).get('/health')
    expect(res.status).toBe(200)
    expect(res.body.status).toBe('ok')
    expect(typeof res.body.uptime).toBe('number')
  })

  test('GET /api/info returns environment details', async () => {
    const res = await request(app).get('/api/info')
    expect(res.status).toBe(200)
    expect(res.body.service).toBe('cicd-docker-app')
    expect(res.body).toHaveProperty('node')
  })

  test('POST /api/echo echoes payload', async () => {
    const payload = { hello: 'world', n: 1 }
    const res = await request(app).post('/api/echo').send(payload)
    expect(res.status).toBe(200)
    expect(res.body.received).toEqual(payload)
  })

  test('GET /unknown returns 404', async () => {
    const res = await request(app).get('/nope')
    expect(res.status).toBe(404)
    expect(res.body.error).toBe('Not Found')
  })
})
