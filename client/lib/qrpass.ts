export type Credential = {
  url: string
  login: string
  password: string
  created_at?: string
  ts?: number
}

export type EncryptedCredential = {
  ciphertext?: string
  ct?: string
  nonce: string
  phone_pub: string
  version?: string
  v?: string
}

export type ScreenState =
  'loading' | 'waiting' | 'received' | 'expired' | 'error'

export type SessionKeys = {
  sessionId: string
  browserPriv: CryptoKey
  browserPub: string
}

const encoder = new TextEncoder()

function base64UrlEncode(bytes: Uint8Array) {
  let binary = ''
  for (const byte of bytes) binary += String.fromCharCode(byte)
  return btoa(binary).replace(/\+/g, '-').replace(/\//g, '_').replace(/=+$/, '')
}

function base64UrlDecode(value: string) {
  const normalized = value.replace(/-/g, '+').replace(/_/g, '/')
  const padded = normalized + '='.repeat((4 - (normalized.length % 4)) % 4)
  const binary = atob(padded)
  return Uint8Array.from(binary, (character) => character.charCodeAt(0))
}

export async function createBrowserKeys(): Promise<{
  privateKey: CryptoKey
  publicKey: string
}> {
  const pair = await crypto.subtle.generateKey(
    { name: 'ECDH', namedCurve: 'P-256' },
    true,
    ['deriveBits'],
  )
  const rawPublicKey = await crypto.subtle.exportKey('raw', pair.publicKey)
  const privateKeyBytes = await crypto.subtle.exportKey(
    'pkcs8',
    pair.privateKey,
  )
  const privateKey = await crypto.subtle.importKey(
    'pkcs8',
    privateKeyBytes,
    { name: 'ECDH', namedCurve: 'P-256' },
    false,
    ['deriveBits'],
  )
  return {
    privateKey,
    publicKey: base64UrlEncode(new Uint8Array(rawPublicKey)),
  }
}

export async function decryptCredential(
  blob: EncryptedCredential,
  session: SessionKeys,
) {
  const phonePublicKey = await crypto.subtle.importKey(
    'raw',
    base64UrlDecode(blob.phone_pub),
    { name: 'ECDH', namedCurve: 'P-256' },
    false,
    [],
  )
  const sharedBits = await crypto.subtle.deriveBits(
    { name: 'ECDH', public: phonePublicKey },
    session.browserPriv,
    256,
  )
  const hkdfKey = await crypto.subtle.importKey(
    'raw',
    sharedBits,
    'HKDF',
    false,
    ['deriveBits'],
  )
  const info = encoder.encode(`qrpass-v1${session.browserPub}${blob.phone_pub}`)
  const keyBits = await crypto.subtle.deriveBits(
    {
      name: 'HKDF',
      hash: 'SHA-256',
      salt: encoder.encode(session.sessionId),
      info,
    },
    hkdfKey,
    256,
  )
  const aesKey = await crypto.subtle.importKey(
    'raw',
    keyBits,
    { name: 'AES-GCM', length: 256 },
    false,
    ['decrypt'],
  )
  const version = blob.version ?? blob.v ?? ''
  const plaintext = await crypto.subtle.decrypt(
    {
      name: 'AES-GCM',
      iv: base64UrlDecode(blob.nonce),
      additionalData: encoder.encode(session.sessionId + version),
      tagLength: 128,
    },
    aesKey,
    base64UrlDecode(blob.ciphertext ?? blob.ct ?? ''),
  )
  return JSON.parse(new TextDecoder().decode(plaintext)) as Credential
}

export async function getErrorMessage(response: Response) {
  const body = await response.text()
  try {
    const parsed = JSON.parse(body) as { error?: string; message?: string }
    return (
      parsed.error || parsed.message || `Ошибка сервера (${response.status})`
    )
  } catch {
    const trimmed = body.trim()
    if (!trimmed || /<!doctype html|<html[\s>]/i.test(trimmed))
      return `Сервис временно недоступен (${response.status})`
    return trimmed.slice(0, 240)
  }
}

export function formatTime(seconds: number) {
  const safeSeconds = Math.max(0, seconds)
  const hours = Math.floor(safeSeconds / 3600)
  const minutes = Math.floor((safeSeconds % 3600) / 60)
  const remainingSeconds = safeSeconds % 60
  if (hours > 0) return `${hours} ч ${minutes} мин`
  return `${minutes}:${remainingSeconds.toString().padStart(2, '0')}`
}

export function safeWebUrl(value: string) {
  try {
    const parsed = new URL(value)
    return parsed.protocol === 'http:' || parsed.protocol === 'https:'
      ? parsed.href
      : null
  } catch {
    return null
  }
}
