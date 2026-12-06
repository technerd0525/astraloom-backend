import request from 'supertest'
import { describe, expect, it } from 'vitest'
import { createApp } from '../src/app.js'

const app = createApp()

describe('health', () => {
  it('reports the database check', async () => {
    const response = await request(app).get('/api/health')

    expect(response.status).toBe(200)
    expect(response.body.success).toBe(true)
    expect(response.body.data.status).toBe('ok')
    expect(response.body.data.checks.database).toBe('ok')
    expect(response.body.data.time).toEqual(expect.any(String))
  })

  it('answers the same check at /health', async () => {
    const response = await request(app).get('/health')
    expect(response.status).toBe(200)
    expect(response.body.data.status).toBe('ok')
  })
})
