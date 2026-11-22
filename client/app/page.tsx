'use client'

import { CredentialsList } from '@/components/qrpass/credentials-list'
import { SessionHeader } from '@/components/qrpass/session-header'
import {
  ErrorState,
  ExpiredState,
  LoadingState,
  WaitingState,
} from '@/components/qrpass/session-states'
import { useCredentialSession } from '@/hooks/use-credential-session'

export default function Page() {
  const {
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
  } = useCredentialSession()

  return (
    <main className='min-h-screen bg-[#f0f4f4] px-4 py-6 text-[#102a2a] sm:px-6 sm:py-10'>
      <div className='mx-auto flex min-h-[calc(100vh-3rem)] max-w-5xl flex-col'>
        <SessionHeader
          expiresIn={expiresIn}
          sessionId={sessionId}
          state={state}
        />

        <section className='flex flex-1 items-center justify-center gap-6 py-10'>
          <div
            className={`w-full rounded-3xl bg-white p-5 shadow-[0_18px_50px_rgba(16,42,42,0.09)] sm:p-8 ${state === 'received' ? 'max-w-2xl' : 'max-w-xl'}`}
          >
            {state === 'loading' && <LoadingState />}
            {state === 'error' && (
              <ErrorState message={error} onRetry={createSession} />
            )}
            {state === 'expired' && <ExpiredState onRetry={createSession} />}
            {state === 'waiting' && <WaitingState link={link} />}
            {state === 'received' && (
              <div className='flex flex-col items-center text-center'>
                <CredentialsList
                  credentials={credentials}
                  copied={copied}
                  visiblePasswords={visiblePasswords}
                  setVisiblePasswords={setVisiblePasswords}
                  copyValue={copyValue}
                />
              </div>
            )}
          </div>
        </section>

        <footer className='flex items-center justify-between gap-4 border-t border-[#d9e6e5] pt-5 text-xs text-[#4a6363]'>
          <span>Данные остаются только в памяти этого экрана.</span>
          <span className='hidden sm:block'>
            Сессия завершится автоматически по таймеру.
          </span>
        </footer>
      </div>
    </main>
  )
}
