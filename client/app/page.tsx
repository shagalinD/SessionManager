'use client'

import { useCallback, useEffect, useRef, useState } from 'react'
import { QRCodeSVG } from 'qrcode.react'
import {
  Clipboard,
  Clock3,
  Copy,
  Eye,
  EyeOff,
  LoaderCircle,
  RefreshCw,
  ShieldCheck,
  X,
} from 'lucide-react'

type Credential = {
  url: string
  login: string
  password: string
  created_at?: string
  ts?: number
}

type EncryptedCredential = {
  ciphertext?: string
  ct?: string
  nonce: string
  phone_pub: string
  version?: string
  v?: string
}

type ScreenState = 'loading' | 'waiting' | 'received' | 'expired' | 'error'

type SessionKeys = {
  sessionId: string
  browserPriv: CryptoKey
  browserPub: string
}

const API_ORIGIN = ''
const encoder = new TextEncoder()

function base64UrlEncode(bytes: Uint8Array) {
  let binary = ''
  for (const byte of bytes) binary += String.fromCharCode(byte)
  return btoa(binary).replace(/\\+/g, '-').replace(/\\//g, '_').replace(/=+$/, '')
}

function base64UrlDecode(value: string) {
  const normalized = value.replace(/-/g, '+').replace(/_/g, '/')
  const padded = normalized + '='.repeat((4 - (normalized.length % 4)) % 4)
  const binary = atob(padded)
  return Uint8Array.from(binary, (character) => character.charCodeAt(0))
}

async function createBrowserKeys(): Promise<{ privateKey: CryptoKey; publicKey: string }> {
  const pair = await crypto.subtle.generateKey({ name: 'ECDH', namedCurve: 'P-256' }, true, ['deriveBits'])
  const rawPublicKey = await crypto.subtle.exportKey('raw', pair.publicKey)
  const privateKeyBytes = await crypto.subtle.exportKey('pkcs8', pair.privateKey)
  const privateKey = await crypto.subtle.importKey('pkcs8', privateKeyBytes, { name: 'ECDH', namedCurve: 'P-256' }, false, ['deriveBits'])
  return { privateKey, publicKey: base64UrlEncode(new Uint8Array(rawPublicKey)) }
}

async function decryptCredential(blob: EncryptedCredential, session: SessionKeys) {
  const phonePublicKey = await crypto.subtle.importKey('raw', base64UrlDecode(blob.phone_pub), { name: 'ECDH', namedCurve: 'P-256' }, false, [])
  const sharedBits = await crypto.subtle.deriveBits({ name: 'ECDH', public: phonePublicKey }, session.browserPriv, 256)
  const hkdfKey = await crypto.subtle.importKey('raw', sharedBits, 'HKDF', false, ['deriveBits'])
  const phonePublic = blob.phone_pub
  const info = encoder.encode(`qrpass-v1${session.browserPub}${phonePublic}`)
  const keyBits = await crypto.subtle.deriveBits({ name: 'HKDF', hash: 'SHA-256', salt: encoder.encode(session.sessionId), info }, hkdfKey, 256)
  const aesKey = await crypto.subtle.importKey('raw', keyBits, { name: 'AES-GCM', length: 256 }, false, ['decrypt'])
  const version = blob.version ?? blob.v ?? ''
  const plaintext = await crypto.subtle.decrypt({ name: 'AES-GCM', iv: base64UrlDecode(blob.nonce), additionalData: encoder.encode(session.sessionId + version), tagLength: 128 }, aesKey, base64UrlDecode(blob.ciphertext ?? blob.ct ?? ''))
  return JSON.parse(new TextDecoder().decode(plaintext)) as Credential
}

async function getErrorMessage(response: Response) {
  const body = await response.text()
  try {
    const parsed = JSON.parse(body) as { error?: string; message?: string }
    return parsed.error || parsed.message || `Ошибка сервера (${response.status})`
  } catch {
    const trimmed = body.trim()
    if (!trimmed || /<!doctype html|<html[\s>]/i.test(trimmed)) return `Сервис временно недоступен (${response.status})`
    return trimmed.slice(0, 240)
  }
}

function formatTime(seconds: number) {
  const safeSeconds = Math.max(0, seconds)
  const hours = Math.floor(safeSeconds / 3600)
  const minutes = Math.floor((safeSeconds % 3600) / 60)
  const remainingSeconds = safeSeconds % 60
  if (hours > 0) return `${hours} ч ${minutes} мин`
  return `${minutes}:${remainingSeconds.toString().padStart(2, '0')}`
}

function safeWebUrl(value: string) {
  try {
    const parsed = new URL(value)
    return parsed.protocol === 'http:' || parsed.protocol === 'https:' ? parsed.href : null
  } catch {
    return null
  }
}

export default function Page() {
  const [sessionId, setSessionId] = useState<string | null>(null)
  const [link, setLink] = useState('')
  const [credentials, setCredentials] = useState<Credential[]>([])
  const [expiresIn, setExpiresIn] = useState(0)
  const [state, setState] = useState<ScreenState>('loading')
  const [error, setError] = useState('')
  const [copied, setCopied] = useState<string | null>(null)
  const [visiblePasswords, setVisiblePasswords] = useState<Record<number, boolean>>({})
  const requestInFlight = useRef(false)
  const sessionKeys = useRef<SessionKeys | null>(null)

  const reset = useCallback(() => {
    sessionKeys.current = null
    setSessionId(null)
    setLink('')
    setCredentials([])
    setExpiresIn(0)
    setError('')
    setCopied(null)
    setVisiblePasswords({})
    setState('loading')
  }, [])

  const createSession = useCallback(async () => {
    setState('loading')
    setError('')
    try {
      const keys = await createBrowserKeys()
      const response = await fetch(`${API_ORIGIN}/api/session`, { method: 'POST', cache: 'no-store' })
      if (!response.ok) throw new Error(await getErrorMessage(response))
      const data = (await response.json()) as { session_id?: string; expires_in?: number }
      if (!data.session_id) throw new Error('Сервис не вернул идентификатор сессии')
      sessionKeys.current = { sessionId: data.session_id, browserPriv: keys.privateKey, browserPub: keys.publicKey }
      setSessionId(data.session_id)
      setLink(`${window.location.origin}/r/${encodeURIComponent(data.session_id)}#k=${keys.publicKey}`)
      setExpiresIn(typeof data.expires_in === 'number' ? data.expires_in : 3600)
      setState('waiting')
    } catch (caught) {
      setError(caught instanceof Error ? caught.message : 'Не удалось создать сессию')
      setState('error')
    }
  }, [])

  useEffect(() => {
    if (!sessionId || !sessionKeys.current || state === 'loading' || state === 'error' || state === 'expired' || state === 'received') return
    let cancelled = false
    let timer: ReturnType<typeof setTimeout> | undefined

    const poll = async () => {
      if (cancelled || requestInFlight.current) return
      requestInFlight.current = true
      try {
        const response = await fetch(`${API_ORIGIN}/api/credentials?session=${encodeURIComponent(sessionId)}`, { cache: 'no-store' })
        if (response.status === 404) {
          setState('expired')
          return
        }
        if (!response.ok) throw new Error(await getErrorMessage(response))
        const data = (await response.json()) as { credentials?: EncryptedCredential[]; expires_in?: number }
        if (cancelled) return
        if (typeof data.expires_in === 'number') setExpiresIn(data.expires_in)
        const session = sessionKeys.current
        const decrypted = session && Array.isArray(data.credentials)
          ? (await Promise.all(data.credentials.map((blob) => decryptCredential(blob, session).catch(() => null)))).filter((credential): credential is Credential => credential !== null)
          : []
        if (decrypted.length > 0) {
          sessionKeys.current = null
          setCredentials(decrypted)
          setState('received')
        } else if (typeof data.expires_in === 'number' && data.expires_in <= 0) {
          setState('expired')
        }
      } catch (caught) {
        if (!cancelled) {
          setError(caught instanceof Error ? caught.message : 'Не удалось получить данные сессии')
          setState('error')
        }
      } finally {
        requestInFlight.current = false
        if (!cancelled && state !== 'received' && expiresIn > 0) timer = setTimeout(poll, 2500)
      }
    }

    void poll()
    return () => {
      cancelled = true
      if (timer) clearTimeout(timer)
      requestInFlight.current = false
    }
  }, [sessionId, state, expiresIn])

  useEffect(() => {
    if (!sessionId || expiresIn <= 0 || state === 'expired') return
    const timer = window.setInterval(() => {
      setExpiresIn((current) => {
        if (current <= 1) {
          setState('expired')
          return 0
        }
        return current - 1
      })
    }, 1000)
    return () => window.clearInterval(timer)
  }, [sessionId, state, expiresIn])

  const copyValue = async (value: string, key: string) => {
    try {
      await navigator.clipboard.writeText(value)
      setCopied(key)
      window.setTimeout(() => setCopied((current) => (current === key ? null : current)), 1800)
    } catch {
      setCopied(null)
    }
  }

  return (
    <main className="min-h-screen bg-[#f0f4f4] px-4 py-6 text-[#102a2a] sm:px-6 sm:py-10">
      <div className="mx-auto flex min-h-[calc(100vh-3rem)] max-w-5xl flex-col">
        <header className="flex items-center justify-between gap-4">
          <div className="flex items-center gap-3">
            <div className="flex size-11 items-center justify-center rounded-xl bg-[#006766] text-white shadow-sm" aria-label="QRPass">
              <ShieldCheck aria-hidden="true" className="size-6" strokeWidth={2.2} />
            </div>
            <div>
              <p className="text-lg font-extrabold tracking-tight">QRPass</p>
              <p className="text-xs font-medium text-[#4a6363]">Безопасная передача данных</p>
            </div>
          </div>
          {sessionId && state !== 'loading' && state !== 'error' && state !== 'expired' && (
            <div className="sticky top-4 z-10 flex items-center gap-2 rounded-full bg-white px-3 py-2 text-sm font-semibold text-[#4a6363] shadow-sm">
              <Clock3 aria-hidden="true" className="size-4 text-[#006766]" />
              {formatTime(expiresIn)}
            </div>
          )}
        </header>

        <section className={`flex flex-1 content-center gap-6 py-10 ${state === 'received' ? 'items-center justify-center' : 'items-center justify-center'}`}>
          <div className={`w-full rounded-3xl bg-white p-5 shadow-[0_18px_50px_rgba(16,42,42,0.09)] sm:p-8 ${state === 'received' ? 'max-w-2xl' : 'max-w-xl'}`}>
            {state === 'loading' && <LoadingState />}
            {state === 'error' && <ErrorState message={error} onRetry={createSession} />}
            {state === 'expired' && <ExpiredState onRetry={createSession} />}
            {(state === 'waiting' || state === 'received') && (
              <div className="flex flex-col items-center text-center">
                {state === 'waiting' ? (
                  <>
                    <div className="rounded-2xl border border-[#dce9e8] bg-[#fbfdfd] p-6"><QRCodeSVG value={link} size={260} bgColor="#fbfdfd" fgColor="#102a2a" level="M" includeMargin /></div>
                    <p className="mt-5 text-lg font-bold">Отсканируйте QR-код</p>
                    <p className="mt-2 max-w-xs text-sm leading-6 text-[#4a6363]">Откройте приложение QRPass на телефоне и наведите камеру на код.</p>
                  </>
                ) : <CredentialsList credentials={credentials} copied={copied} visiblePasswords={visiblePasswords} setVisiblePasswords={setVisiblePasswords} copyValue={copyValue} />}
                <button onClick={reset} className="mt-5 inline-flex items-center gap-2 text-sm font-bold text-[#006766] underline-offset-4 hover:underline"><X aria-hidden="true" className="size-4" />Завершить на этом экране</button>
              </div>
            )}
          </div>
        </section>
        <footer className="flex items-center justify-between gap-4 border-t border-[#d9e6e5] pt-5 text-xs text-[#4a6363]"><span>Данные остаются только в памяти этого экрана.</span><span className="hidden sm:block">Сессия завершится автоматически по таймеру.</span></footer>
      </div>
    </main>
  )
}

function LoadingState() { return <div className="flex min-h-96 flex-col items-center justify-center text-center"><LoaderCircle aria-hidden="true" className="size-8 animate-spin text-[#006766]" /><p className="mt-4 font-bold">Создаём сессию</p><p className="mt-2 text-sm text-[#4a6363]">Подготавливаем защищённый канал передачи.</p></div> }
function ErrorState({ message, onRetry }: { message: string; onRetry: () => void }) { return <div className="flex min-h-96 flex-col items-center justify-center text-center"><div className="flex size-14 items-center justify-center rounded-full bg-[#fff1f0] text-[#a33a32]"><X aria-hidden="true" className="size-7" /></div><p className="mt-4 font-bold">Не удалось создать сессию</p><p className="mt-2 max-w-xs text-sm leading-6 text-[#4a6363]">{message}</p><button onClick={onRetry} className="mt-6 inline-flex items-center gap-2 rounded-xl bg-[#006766] px-4 py-3 text-sm font-bold text-white hover:bg-[#005655]"><RefreshCw aria-hidden="true" className="size-4" />Попробовать снова</button></div> }
function ExpiredState({ onRetry }: { onRetry: () => void }) { return <div className="flex min-h-96 flex-col items-center justify-center text-center"><div className="flex size-14 items-center justify-center rounded-full bg-[#f0f4f4] text-[#4a6363]"><Clock3 aria-hidden="true" className="size-7" /></div><p className="mt-4 font-bold">Сессия истекла или недоступна</p><p className="mt-2 max-w-xs text-sm leading-6 text-[#4a6363]">Создайте новую сессию, чтобы снова передать данные с телефона.</p><button onClick={onRetry} className="mt-6 inline-flex items-center gap-2 rounded-xl bg-[#006766] px-4 py-3 text-sm font-bold text-white hover:bg-[#005655]"><RefreshCw aria-hidden="true" className="size-4" />Новая сессия</button></div> }

function CredentialsList({ credentials, copied, visiblePasswords, setVisiblePasswords, copyValue }: { credentials: Credential[]; copied: string | null; visiblePasswords: Record<number, boolean>; setVisiblePasswords: React.Dispatch<React.SetStateAction<Record<number, boolean>>>; copyValue: (value: string, key: string) => void }) {
  return <div className="w-full text-left"><div className="mb-4 text-sm font-semibold text-[#4a6363]">{credentials.length} {credentials.length === 1 ? 'запись' : 'записей'}</div><div className="flex flex-col gap-3">{credentials.map((credential, index) => { const webUrl = safeWebUrl(credential.url); const shown = visiblePasswords[index]; return <article key={`${credential.url}-${index}`} className="rounded-2xl border border-[#dce9e8] bg-[#fbfdfd] p-4"><div className="flex items-start justify-between gap-3"><div className="min-w-0"><p className="truncate text-sm font-bold" title={credential.url}>{webUrl ? <a href={webUrl} target="_blank" rel="noreferrer" className="text-[#006766] hover:underline">{credential.url}</a> : credential.url}</p></div></div><div className="mt-3 flex items-center gap-2 rounded-xl bg-[#f0f4f4] px-3 py-2"><span className="min-w-0 flex-1 truncate font-mono text-sm" title={credential.login}>{credential.login}</span><button aria-label="Скопировать логин" onClick={() => copyValue(credential.login, `login-${index}`)} className="rounded-md p-1.5 text-[#4a6363] hover:bg-white">{copied === `login-${index}` ? <Check aria-hidden="true" className="size-4 text-[#006766]" /> : <Copy aria-hidden="true" className="size-4" />}</button></div><div className="mt-2 flex items-center gap-2 rounded-xl bg-[#f0f4f4] px-3 py-2"><span className="min-w-0 flex-1 truncate font-mono text-sm" title={credential.password}>{shown ? credential.password : '••••••••••••'}</span><button aria-label={shown ? 'Скрыть пароль' : 'Показать пароль'} onClick={() => setVisiblePasswords((current) => ({ ...current, [index]: !shown }))} className="rounded-md p-1.5 text-[#4a6363] hover:bg-white">{shown ? <EyeOff aria-hidden="true" className="size-4" /> : <Eye aria-hidden="true" className="size-4" />}</button><button aria-label="Скопировать пароль" onClick={() => copyValue(credential.password, `password-${index}`)} className="rounded-md p-1.5 text-[#4a6363] hover:bg-white">{copied === `password-${index}` ? <Check aria-hidden="true" className="size-4 text-[#006766]" /> : <Copy aria-hidden="true" className="size-4" />}</button></div><div className="hidden"><button onClick={() => copyValue(credential.login, `login-${index}`)} className="inline-flex items-center gap-1.5 rounded-lg px-2 py-1 text-xs font-bold text-[#006766] hover:bg-[#b2dfdb]/40">{copied === `login-${index}` ? <Check aria-hidden="true" className="size-3.5" /> : <Clipboard aria-hidden="true" className="size-3.5" />}Скопировать логин</button></div></article> })}</div></div>
}

