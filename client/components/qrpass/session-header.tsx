import { Clock3, ShieldCheck } from 'lucide-react'
import { formatTime, type ScreenState } from '@/lib/qrpass'

type SessionHeaderProps = {
  expiresIn: number
  sessionId: string | null
  state: ScreenState
}

export function SessionHeader({
  expiresIn,
  sessionId,
  state,
}: SessionHeaderProps) {
  return (
    <header className='flex items-center justify-between gap-4'>
      <div className='flex items-center gap-3'>
        <div
          className='flex size-11 items-center justify-center rounded-xl bg-[#006766] text-white shadow-sm'
          aria-label='QRPass'
        >
          <ShieldCheck
            aria-hidden='true'
            className='size-6'
            strokeWidth={2.2}
          />
        </div>
        <div>
          <p className='text-lg font-extrabold tracking-tight'>QRPass</p>
          <p className='text-xs font-medium text-[#4a6363]'>
            Безопасная передача данных
          </p>
        </div>
      </div>
      {sessionId &&
        state !== 'loading' &&
        state !== 'error' &&
        state !== 'expired' && (
          <div className='sticky top-4 z-10 flex items-center gap-2 rounded-full bg-white px-3 py-2 text-sm font-semibold text-[#4a6363] shadow-sm'>
            <Clock3 aria-hidden='true' className='size-4 text-[#006766]' />
            {formatTime(expiresIn)}
          </div>
        )}
    </header>
  )
}
