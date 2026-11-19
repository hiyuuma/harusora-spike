import test from 'node:test'
import assert from 'node:assert/strict'
import { SignJWT } from 'jose'
import mysql from 'mysql2/promise'
import { readMigrations, applyMigrations } from '../migrate.mjs'

// Integration test against a disposable local MySQL-compatible database.
// Set HARU_TEST_DATABASE_URL=mysql://user:pw@127.0.0.1:3307/dbname to run it.
const url = process.env.HARU_TEST_DATABASE_URL
const skip = url ? false : 'HARU_TEST_DATABASE_URL is not set'

async function cookieFor(openId, name) {
  const key = new TextEncoder().encode(process.env.MANUS_JWT_SECRET)
  const token = await new SignJWT({ openId, appId: process.env.MANUS_PROJECT_ID, name })
    .setProtectedHeader({ alg: 'HS256', typ: 'JWT' })
    .setExpirationTime(Math.floor(Date.now() / 1000) + 3600)
    .sign(key)
  return `webdev_app_session=${token}`
}

test('online backend: migrations, ranking, cloud saves, nickname', { skip }, async (t) => {
  process.env.DATABASE_URL = url
  process.env.MANUS_PROJECT_ID = 'haru-test'
  process.env.MANUS_JWT_SECRET = 'test-secret-test-secret-test-secret'
  process.env.MANUS_OAUTH_API_URL = 'http://127.0.0.1:9'
  process.env.MANUS_OAUTH_PORTAL_URL = 'http://127.0.0.1:9'

  const connection = await mysql.createConnection({ uri: url, multipleStatements: true })
  await connection.query('DROP TABLE IF EXISTS game_cloud_saves, game_lb_accounts, game_lb_best, game_lb_runs, game_lb_rate_limits, game_lb_players, game_lb_boards, game_lb_environment, game_lb_schema_migrations, users')
  await applyMigrations(connection, await readMigrations())
  // Re-applying is a no-op, and the ledger rejects edited migrations.
  await applyMigrations(connection, await readMigrations())
  await connection.query("INSERT INTO users (openId,name) VALUES ('open-a','実名アリス'),('open-b','実名ボブ')")
  const [users] = await connection.query('SELECT id,openId FROM users ORDER BY id')

  const { readFileSync } = await import('node:fs')
  const { createGameApp } = await import('../app.mjs')
  const { createGameRouter } = await import('../routers.mjs')
  const { createLeaderboardRuntime } = await import('../leaderboard/runtime.mjs')
  const leaderboard = createLeaderboardRuntime(JSON.parse(readFileSync(new URL('../leaderboard.config.json', import.meta.url), 'utf8')))
  const app = createGameApp(createGameRouter(leaderboard), { leaderboard })
  const server = app.listen(0, '127.0.0.1')
  await new Promise(resolve => server.once('listening', resolve))
  const base = `http://127.0.0.1:${server.address().port}`
  t.after(async () => { server.close(); await leaderboard.close(); await connection.end() })

  const alice = await cookieFor('open-a', '実名アリス')
  const bob = await cookieFor('open-b', '実名ボブ')

  async function query(path, input, cookie) {
    const qs = input === undefined ? '' : `?input=${encodeURIComponent(JSON.stringify({ json: input }))}`
    const res = await fetch(`${base}/api/trpc/${path}${qs}`, { headers: cookie ? { cookie } : {} })
    return { status: res.status, body: await res.json() }
  }
  async function mutate(path, input, cookie) {
    const res = await fetch(`${base}/api/trpc/${path}`, { method: 'POST', headers: { 'content-type': 'application/json', ...(cookie ? { cookie } : {}) }, body: JSON.stringify({ json: input }) })
    return { status: res.status, body: await res.json() }
  }
  const data = r => r.body.result?.data?.json

  await t.test('health endpoints', async () => {
    assert.equal((await fetch(`${base}/api/health`)).status, 200)
    const ready = await fetch(`${base}/api/leaderboards/v1/health`)
    assert.equal(ready.status, 200, await ready.text())
  })

  await t.test('anonymous: ranking is readable, writes are rejected', async () => {
    const list = await query('game.leaderboard.list', { boardId: 'haru-score-v1', limit: 10 })
    assert.equal(list.status, 200)
    assert.deepEqual(data(list).entries, [])
    assert.equal((await mutate('game.leaderboard.beginRun', { boardId: 'haru-score-v1', protocolVersion: 1, rulesVersion: 'v1' })).status, 401)
    assert.equal((await query('game.cloud.all')).status, 401)
  })

  await t.test('ranking: begin, submit, idempotent retry, best-only, nickname privacy', async () => {
    const begin = await mutate('game.leaderboard.beginRun', { boardId: 'haru-score-v1', protocolVersion: 1, rulesVersion: 'v1' }, alice)
    assert.equal(begin.status, 200, JSON.stringify(begin.body))
    const runId = data(begin).runId
    const submit = await mutate('game.leaderboard.submitRun', { runId, score: 8123, durationMs: 1500 }, alice)
    assert.equal(submit.status, 200, JSON.stringify(submit.body))
    assert.equal(data(submit).accepted, true)
    const retry = await mutate('game.leaderboard.submitRun', { runId, score: 8123, durationMs: 1500 }, alice)
    assert.equal(retry.status, 200)
    const changed = await mutate('game.leaderboard.submitRun', { runId, score: 9999, durationMs: 1500 }, alice)
    assert.equal(changed.status, 409)
    const tooHigh = await mutate('game.leaderboard.beginRun', { boardId: 'haru-score-v1', protocolVersion: 1, rulesVersion: 'v1' }, alice)
    const bad = await mutate('game.leaderboard.submitRun', { runId: data(tooHigh).runId, score: 99999, durationMs: 1500 }, alice)
    assert.notEqual(bad.status, 200)
    // Bob scores higher; Alice's lower second run keeps her best.
    const b = await mutate('game.leaderboard.beginRun', { boardId: 'haru-score-v1', protocolVersion: 1, rulesVersion: 'v1' }, bob)
    await mutate('game.leaderboard.submitRun', { runId: data(b).runId, score: 9000, durationMs: 1200 }, bob)
    const a2 = await mutate('game.leaderboard.beginRun', { boardId: 'haru-score-v1', protocolVersion: 1, rulesVersion: 'v1' }, alice)
    await mutate('game.leaderboard.submitRun', { runId: data(a2).runId, score: 5000, durationMs: 1200 }, alice)
    const list = await query('game.leaderboard.list', { boardId: 'haru-score-v1', limit: 10 }, alice)
    const entries = data(list).entries
    assert.deepEqual(entries.map(e => e.score), [9000, 8123])
    assert.equal(data(list).myRank.rank ?? data(list).myRank, 2)
    // The Manus account name must never reach the public board.
    assert.ok(!JSON.stringify(list.body).includes('実名'))
    // Old clients get an upgrade error instead of a silent rules change.
    const old = await mutate('game.leaderboard.beginRun', { boardId: 'haru-score-v1', protocolVersion: 1, rulesVersion: 'v0' }, alice)
    assert.equal(old.status, 412)
  })

  await t.test('nickname: sanitized and shown on the ranking', async () => {
    const me = await query('game.profile.me', undefined, alice)
    assert.equal(data(me).nickname, 'ななしの顧問')
    assert.equal((await mutate('game.profile.setName', { nickname: '   ' }, alice)).status, 400)
    assert.equal((await mutate('game.profile.setName', { nickname: 'あ'.repeat(13) }, alice)).status, 400)
    const set = await mutate('game.profile.setName', { nickname: ' 春空\u202e キャプテン ' }, alice)
    assert.equal(set.status, 200, JSON.stringify(set.body))
    assert.equal(data(set).nickname, '春空 キャプテン')
    const list = await query('game.leaderboard.list', { boardId: 'haru-score-v1', limit: 10 })
    assert.ok(data(list).entries.some(e => e.display_name === '春空 キャプテン' || e.displayName === '春空 キャプテン' || e.name === '春空 キャプテン'), JSON.stringify(data(list).entries))
  })

  await t.test('cloud saves: isolation, newer-wins, validation', async () => {
    const payload = JSON.stringify({ game: { turn: 12 }, summary: { week: 12 }, saved_at: 1000 })
    const put = await mutate('game.cloud.put', { slot: '1', payload, summary: '{"week":12}', savedAt: 1000 }, alice)
    assert.equal(put.status, 200, JSON.stringify(put.body))
    assert.equal(data(put).stored, true)
    const older = await mutate('game.cloud.put', { slot: '1', payload: JSON.stringify({ game: { turn: 3 } }), summary: '', savedAt: 900 }, alice)
    assert.equal(data(older).stored, false)
    assert.equal(data(older).reason, 'newer_exists')
    const newer = await mutate('game.cloud.put', { slot: '1', payload: JSON.stringify({ game: { turn: 20 } }), summary: '', savedAt: 2000 }, alice)
    assert.equal(data(newer).stored, true)
    await mutate('game.cloud.put', { slot: 'profile', payload: '{"endings":{"champion":1}}', summary: '', savedAt: 5 }, alice)
    const all = data(await query('game.cloud.all', undefined, alice))
    assert.deepEqual(all.map(s => s.slot).sort(), ['1', 'profile'])
    assert.equal(JSON.parse(all.find(s => s.slot === '1').payload).game.turn, 20)
    assert.deepEqual(data(await query('game.cloud.all', undefined, bob)), [])
    assert.equal((await mutate('game.cloud.put', { slot: '9', payload: '{}', summary: '', savedAt: 1 }, alice)).status, 400)
    assert.equal((await mutate('game.cloud.put', { slot: '2', payload: 'not json', summary: '', savedAt: 1 }, alice)).status, 400)
    assert.equal((await mutate('game.cloud.put', { slot: '2', payload: '{}', summary: '', savedAt: 1, userId: 2 }, alice)).status, 400)
    const big = await mutate('game.cloud.put', { slot: '2', payload: JSON.stringify({ x: 'a'.repeat(310000) }), summary: '', savedAt: 1 }, alice)
    assert.ok([400, 413].includes(big.status))
    const form = await fetch(`${base}/api/trpc/game.cloud.put`, { method: 'POST', headers: { 'content-type': 'text/plain', cookie: alice }, body: '{}' })
    assert.equal(form.status, 415)
  })
})
