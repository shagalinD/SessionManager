'use client'

import { useCallback, useEffect, useRef, useState } from 'react'
import {
  createBrowserKeys,
  decryptCredential,
  getErrorMessage,
  type Credential,
  type EncryptedCredential,
  type ScreenState,
  type SessionKeys,
} from '@/lib/qrpass'

const API_ORIGIN = ''

export function useCredentialSession() {
  const [sessionId, setSessionId] = useState<string | null>(null)
  const [link, setLink] = useState('')
  const [credentials, setCredentials] = useState<Credential[]>([])
  const [expiresIn, setExpiresIn] = useState(0)
  const [state, setState] = useState<ScreenState>('loading')
  const [error, setError] = useState('')
  const [copied, setCopied] = useState<string | null>(null)
  const [visiblePasswords, setVisiblePasswords] = useState<
    Record<number, boolean>
  >({})
  const requestInFlight = useRef(false)
  const sessionKeys = useRef<SessionKeys | null>(null)
  const initialSessionStarted = useRef(false)

  const createSession = useCallback(async () => {
    setState('loading')
    setError('')
    try {
      const keys = await createBrowserKeys()
      const response = await fetch(`${API_ORIGIN}/v1/api/session`, {
        method: 'POST',
        cache: 'no-store',
      })
      if (!response.ok) throw new Error(await getErrorMessage(response))
      const data = (await response.json()) as {
        session_id?: string
        expires_in?: number
      }
      if (!data.session_id)
        throw new Error('Сервис не вернул идентификатор сессии')
      sessionKeys.current = {
        sessionId: data.session_id,
        browserPriv: keys.privateKey,
        browserPub: keys.publicKey,
      }
      setSessionId(data.session_id)
      setLink(
        `${window.location.origin}/r/${encodeURIComponent(data.session_id)}#k=${keys.publicKey}`,
      )
      setExpiresIn(typeof data.expires_in === 'number' ? data.expires_in : 60)
      setState('waiting')
    } catch (caught) {
      setError(
        caught instanceof Error ? caught.message : 'Не удалось создать сессию',
      )
      setState('error')
    }
  }, [])

  useEffect(() => {
    if (initialSessionStarted.current) return
    initialSessionStarted.current = true
    void createSession()
  }, [createSession])

  useEffect(() => {
    if (
      !sessionId ||
      !sessionKeys.current ||
      state === 'loading' ||
      state === 'error' ||
      state === 'expired' ||
      state === 'received'
    )
      return
    let cancelled = false
    let shouldContinuePolling = true
    let timer: ReturnType<typeof setTimeout> | undefined

    const poll = async () => {
      if (cancelled || requestInFlight.current) return
      requestInFlight.current = true
      try {
        const response = await fetch(
          `${API_ORIGIN}/v1/api/credentials?session=${encodeURIComponent(sessionId)}`,
          { cache: 'no-store' },
        )
        if (response.status === 404) {
          shouldContinuePolling = false
          setState('expired')
          return
        }
        if (!response.ok) throw new Error(await getErrorMessage(response))
        const data = (await response.json()) as {
          credentials?: EncryptedCredential[]
          expires_in?: number
        }
        if (cancelled) return
        if (typeof data.expires_in === 'number') setExpiresIn(data.expires_in)
        const session = sessionKeys.current
        const decrypted =
          session && Array.isArray(data.credentials)
            ? (
                await Promise.all(
                  data.credentials.map((blob) =>
                    decryptCredential(blob, session).catch(() => null),
                  ),
                )
              ).filter(
                (credential): credential is Credential => credential !== null,
              )
            : []
        if (decrypted.length > 0) {
          shouldContinuePolling = false
          sessionKeys.current = null
          setCredentials(decrypted)
          setState('received')
        } else if (
          typeof data.expires_in === 'number' &&
          data.expires_in <= 0
        ) {
          shouldContinuePolling = false
          setState('expired')
        }
      } catch (caught) {
        shouldContinuePolling = false
        if (!cancelled) {
          setError(
            caught instanceof Error
              ? caught.message
              : 'Не удалось получить данные сессии',
          )
          setState('error')
        }
      } finally {
        requestInFlight.current = false
        if (!cancelled && shouldContinuePolling && expiresIn > 0)
          timer = setTimeout(poll, 2500)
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
      window.setTimeout(
        () => setCopied((current) => (current === key ? null : current)),
        1800,
      )
    } catch {
      setCopied(null)
    }
  }

  return {
    copied,
    copyValue,
    createSession,
    credentials,
    error,
    expiresIn,
    link,
    sessionId,
    setVisiblePasswords,
    state,
    visiblePasswords,
  }
}
