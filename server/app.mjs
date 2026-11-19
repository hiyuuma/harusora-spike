import express from 'express'
import { createExpressMiddleware } from '@trpc/server/adapters/express'
import { registerOAuthRoutes, createContext, webdevRouter, router, publicPlatformConfig } from './webdev-adapter.mjs'

export function createGameApp(gameRouter, { leaderboard } = {}) {
  const app = express()
  app.disable('x-powered-by')
  if (leaderboard) app.use(leaderboard.middleware)
  app.get('/api/health', (_req, res) => res.json({ status: 'ok' }))
  app.get('/api/auth/config', (_req, res) => {
    res.setHeader('Cache-Control', 'no-store')
    res.json(publicPlatformConfig())
  })
  registerOAuthRoutes(app)
  // Browser mutations use Webdev's JSON tRPC transport. Do not enable CORS or
  // accept form/text bodies: cross-origin forms must not create a Checkout or
  // mutate a player's save using the SameSite=None session cookie.
  app.use('/api/trpc', (req, res, next) => {
    res.setHeader('Cache-Control', 'no-store')
    if (req.method === 'POST' && !req.is('application/json')) {
      res.status(415).json({ error: 'json_required' })
      return
    }
    next()
  }, express.json({ limit: '400kb', type: 'application/json' }), createExpressMiddleware({
    router: router({ webdev: webdevRouter, game: gameRouter }),
    createContext,
  }))
  app.use('/api/trpc', (error, _req, res, next) => {
    if (error?.type === 'entity.too.large') { res.status(413).json({ error: 'payload_too_large' }); return }
    if (error?.type === 'entity.parse.failed') { res.status(400).json({ error: 'invalid_json' }); return }
    next(error)
  })
  // Stripe webhooks belong outside /api/trpc. Register the application's
  // signature-verified raw-body handler before any JSON body parser.
  return app
}
