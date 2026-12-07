const express = require('express')
const morgan = require('morgan')

const app = express()

app.use(morgan('combined'))
app.use(express.json())

const APP_VERSION = process.env.APP_VERSION || 'dev'
const BUILD_SHA = process.env.BUILD_SHA || 'local'

app.get('/', (req, res) => {
  res.json({
    name: 'cicd-docker-app',
    message: 'Hello from the end-to-end CI/CD demo app!',
    version: APP_VERSION,
    build: BUILD_SHA,
    timestamp: new Date().toISOString()
  })
})

app.get('/health', (req, res) => {
  res.status(200).json({
    status: 'ok',
    uptime: process.uptime(),
    version: APP_VERSION,
    build: BUILD_SHA,
    timestamp: new Date().toISOString()
  })
})

app.get('/api/info', (req, res) => {
  res.json({
    service: 'cicd-docker-app',
    environment: process.env.NODE_ENV || 'development',
    version: APP_VERSION,
    build: BUILD_SHA,
    node: process.version
  })
})

// Basic echo endpoint for demo/testing
app.post('/api/echo', (req, res) => {
  res.json({
    received: req.body ?? null,
    at: new Date().toISOString()
  })
})

// 404 handler
app.use((req, res) => {
  res.status(404).json({ error: 'Not Found', path: req.originalUrl })
})

// Error handler
// eslint-disable-next-line no-unused-vars
app.use((err, req, res, next) => {
  console.error(err)
  res.status(500).json({ error: 'Internal Server Error' })
})

module.exports = app
