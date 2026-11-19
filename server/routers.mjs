import { router, publicProcedure, protectedProcedure } from './webdev-adapter.mjs'
import { createLeaderboardRouter } from './leaderboard/router.mjs'
import { createSavesRouter } from './saves.mjs'

// game.* procedures: login state, ranking (account mode), cloud saves and nickname.
export function createGameRouter(leaderboard) {
  const saves = createSavesRouter({ router, protectedProcedure }, leaderboard)
  return router({
    player: protectedProcedure.query(({ ctx }) => ({ id: ctx.user.id, name: ctx.user.name })),
    leaderboard: createLeaderboardRouter({ router, publicProcedure, protectedProcedure }, leaderboard),
    cloud: saves.cloud,
    profile: saves.profile,
  })
}
