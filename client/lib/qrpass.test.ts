import { describe, expect, it } from 'vitest'
import { formatTime, getErrorMessage, safeWebUrl } from './qrpass'

describe('formatTime', () => {
  it('formats minutes and seconds', () => {
    expect(formatTime(0)).toBe('0:00')
    expect(formatTime(65)).toBe('1:05')
  })

  it('formats hours without showing seconds', () => {
    expect(formatTime(3600)).toBe('1 ч 0 мин')
    expect(formatTime(3660)).toBe('1 ч 1 мин')
  })

  it('does not return a negative duration', () => {
    expect(formatTime(-5)).toBe('0:00')
  })
})

describe('safeWebUrl', () => {
  it('allows http and https urls', () => {
    expect(safeWebUrl('https://example.com/a?b=1')).toBe(
      'https://example.com/a?b=1',
    )
    expect(safeWebUrl('http://example.com')).toBe('http://example.com/')
  })

  it('rejects other protocols and malformed values', () => {
    expect(safeWebUrl('javascript:alert(1)')).toBeNull()
    expect(safeWebUrl('ftp://example.com')).toBeNull()
    expect(safeWebUrl('not a url')).toBeNull()
  })
})

describe('getErrorMessage', () => {
  it('reads an error field from json', async () => {
    const response = new Response(JSON.stringify({ error: 'bad request' }), {
      status: 400,
    })
    expect(await getErrorMessage(response)).toBe('bad request')
  })

  it('falls back to a message field', async () => {
    const response = new Response(JSON.stringify({ message: 'try later' }), {
      status: 503,
    })
    expect(await getErrorMessage(response)).toBe('try later')
  })

  it('hides html error pages', async () => {
    const response = new Response('<!doctype html><html></html>', {
      status: 502,
    })
    expect(await getErrorMessage(response)).toBe(
      'Сервис временно недоступен (502)',
    )
  })

  it('returns short plain text', async () => {
    const response = new Response('gateway timeout', { status: 504 })
    expect(await getErrorMessage(response)).toBe('gateway timeout')
  })
})
