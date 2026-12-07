const app = require('./app')

const PORT = parseInt(process.env.PORT || '3000', 10)

const server = app.listen(PORT, () => {
  console.log(`cicd-docker-app listening on port ${PORT}`)
})

function shutdown (signal) {
  console.log(`Received ${signal}, shutting down gracefully...`)
  server.close(() => {
    console.log('HTTP server closed')
    process.exit(0)
  })
  // Force exit if graceful shutdown hangs
  setTimeout(() => {
    console.error('Forced shutdown')
    process.exit(1)
  }, 10000).unref()
}

process.on('SIGTERM', () => shutdown('SIGTERM'))
process.on('SIGINT', () => shutdown('SIGINT'))

module.exports = server
