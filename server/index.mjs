import { readFileSync } from 'node:fs'
import { createGameApp } from './app.mjs'
import { createGameRouter } from './routers.mjs'
import { createLeaderboardRuntime } from './leaderboard/runtime.mjs'

for (const name of ['MANUS_PROJECT_ID', 'MANUS_JWT_SECRET', 'MANUS_OAUTH_API_URL', 'MANUS_OAUTH_PORTAL_URL', 'DATABASE_URL']) {
  if (!process.env[name]) throw new Error(`Required Webdev runtime value is missing: ${name}`)
}
const leaderboard = createLeaderboardRuntime(
  JSON.parse(readFileSync(new URL('./leaderboard.config.json', import.meta.url), 'utf8')),
)
const app = createGameApp(createGameRouter(leaderboard), { leaderboard })
const port = Number(process.env.PORT || 3000)
if (!Number.isInteger(port) || port < 1 || port > 65535) throw new Error('Invalid PORT')
const server = app.listen(port, '0.0.0.0')
for (const signal of ['SIGINT', 'SIGTERM']) {
  process.on(signal, () => server.close(() => leaderboard.close().finally(() => process.exit(0))))
}
