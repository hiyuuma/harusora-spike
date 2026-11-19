import { TRPCError } from '@trpc/server'
import { z } from 'zod'

// Cloud saves and the ranking nickname. Every procedure is a Webdev
// protectedProcedure and derives the owner only from ctx.user.id.
export const SAVE_SLOTS = ['auto', '1', '2', '3', 'profile']
export const MAX_PAYLOAD = 300_000
export const MAX_SUMMARY = 4_000

const CODES = {
  400: 'BAD_REQUEST', 401: 'UNAUTHORIZED', 403: 'FORBIDDEN', 404: 'NOT_FOUND', 409: 'CONFLICT', 410: 'NOT_FOUND',
  422: 'UNPROCESSABLE_CONTENT', 426: 'PRECONDITION_FAILED', 429: 'TOO_MANY_REQUESTS', 503: 'SERVICE_UNAVAILABLE', 504: 'TIMEOUT',
}

// Nickname shown on the public ranking: 1-12 characters, no control or layout characters.
export function sanitizeNickname(value) {
  const cleaned = String(value ?? '')
    .normalize('NFKC')
    .replace(/[\u0000-\u001f\u007f-\u009f\u200b-\u200f\u202a-\u202e\u2060-\u2064\ufeff]/g, '')
    .replace(/\s+/g, ' ')
    .trim()
  const chars = [...cleaned]
  if (chars.length < 1 || chars.length > 12) return null
  return chars.join('')
}

export function createSavesRouter({ router, protectedProcedure }, runtime) {
  async function call(ctx, write, action) {
    try {
      return await runtime.run(ctx, write, action)
    } catch (error) {
      if (error instanceof TRPCError) throw error
      throw new TRPCError({
        code: CODES[error?.status] || 'INTERNAL_SERVER_ERROR',
        message: error?.status && error?.code ? error.code : 'online_unavailable',
      })
    }
  }
  const slot = z.enum(SAVE_SLOTS)
  const db = runtime.db

  const cloud = router({
    // All of the account's slots in one round trip (at most five rows).
    all: protectedProcedure.query(({ ctx }) =>
      call(ctx, false, async () => {
        const [rows] = await db.execute(
          'SELECT slot,payload,summary,saved_at FROM game_cloud_saves WHERE user_id=?',
          [ctx.user.id],
        )
        return rows.map(row => ({ slot: row.slot, payload: row.payload, summary: row.summary ?? '', savedAt: Number(row.saved_at) }))
      })),
    // Stores a slot unless the cloud already holds a newer one (savedAt = the save's own timestamp).
    put: protectedProcedure
      .input(z.object({
        slot,
        payload: z.string().min(2).max(MAX_PAYLOAD),
        summary: z.string().max(MAX_SUMMARY).default(''),
        savedAt: z.number().int().min(0).max(4_102_444_800),
      }).strict())
      .mutation(({ ctx, input }) =>
        call(ctx, true, async () => {
          try { JSON.parse(input.payload) } catch { throw new TRPCError({ code: 'BAD_REQUEST', message: 'invalid_payload' }) }
          return db.transaction(async conn => {
            const [[existing]] = await conn.execute(
              'SELECT saved_at FROM game_cloud_saves WHERE user_id=? AND slot=? FOR UPDATE',
              [ctx.user.id, input.slot],
            )
            if (existing && Number(existing.saved_at) > input.savedAt) {
              return { stored: false, reason: 'newer_exists', savedAt: Number(existing.saved_at) }
            }
            await conn.execute(
              `INSERT INTO game_cloud_saves (user_id,slot,payload,summary,saved_at) VALUES (?,?,?,?,?)
               ON DUPLICATE KEY UPDATE payload=VALUES(payload),summary=VALUES(summary),saved_at=VALUES(saved_at),updated_at=CURRENT_TIMESTAMP(3)`,
              [ctx.user.id, input.slot, input.payload, input.summary, input.savedAt],
            )
            return { stored: true, reason: '', savedAt: input.savedAt }
          })
        })),
  })

  const profile = router({
    // The ranking nickname (never the Manus account name).
    me: protectedProcedure.query(({ ctx }) =>
      call(ctx, false, async service => {
        const player = await service.account(ctx.user, false)
        return { nickname: player?.display_name ?? 'ななしの顧問', named: Boolean(player) }
      })),
    setName: protectedProcedure
      .input(z.object({ nickname: z.string().min(1).max(40) }).strict())
      .mutation(({ ctx, input }) =>
        call(ctx, true, async service => {
          const nickname = sanitizeNickname(input.nickname)
          if (!nickname) throw new TRPCError({ code: 'BAD_REQUEST', message: 'invalid_nickname' })
          const player = await service.account(ctx.user)
          await db.execute(
            'UPDATE game_lb_players SET display_name=? WHERE namespace=? AND id=?',
            [nickname, runtime.namespace, player.id],
          )
          return { nickname }
        })),
  })

  return { cloud, profile }
}
