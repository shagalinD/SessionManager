import { QRCodeSVG } from 'qrcode.react'
import { Clock3, LoaderCircle, RefreshCw, X } from 'lucide-react'

export function LoadingState() {
  return (
    <div className='flex min-h-96 flex-col items-center justify-center text-center'>
      <LoaderCircle
        aria-hidden='true'
        className='size-8 animate-spin text-[#006766]'
      />
      <p className='mt-4 font-bold'>Создаём сессию</p>
      <p className='mt-2 text-sm text-[#4a6363]'>
        Подготавливаем защищённый канал передачи.
      </p>
    </div>
  )
}

export function ErrorState({
  message,
  onRetry,
}: {
  message: string
  onRetry: () => void
}) {
  return (
    <div className='flex min-h-96 flex-col items-center justify-center text-center'>
      <div className='flex size-14 items-center justify-center rounded-full bg-[#fff1f0] text-[#a33a32]'>
        <X aria-hidden='true' className='size-7' />
      </div>
      <p className='mt-4 font-bold'>Не удалось создать сессию</p>
      <p className='mt-2 max-w-xs text-sm leading-6 text-[#4a6363]'>
        {message}
      </p>
      <button
        onClick={onRetry}
        className='mt-6 inline-flex items-center gap-2 rounded-xl bg-[#006766] px-4 py-3 text-sm font-bold text-white hover:bg-[#005655]'
      >
        <RefreshCw aria-hidden='true' className='size-4' />
        Попробовать снова
      </button>
    </div>
  )
}

export function ExpiredState({ onRetry }: { onRetry: () => void }) {
  return (
    <div className='flex min-h-96 flex-col items-center justify-center text-center'>
      <div className='flex size-14 items-center justify-center rounded-full bg-[#f0f4f4] text-[#4a6363]'>
        <Clock3 aria-hidden='true' className='size-7' />
      </div>
      <p className='mt-4 font-bold'>Сессия истекла или недоступна</p>
      <p className='mt-2 max-w-xs text-sm leading-6 text-[#4a6363]'>
        Создайте новую сессию, чтобы снова передать данные с телефона.
      </p>
      <button
        onClick={onRetry}
        className='mt-6 inline-flex items-center gap-2 rounded-xl bg-[#006766] px-4 py-3 text-sm font-bold text-white hover:bg-[#005655]'
      >
        <RefreshCw aria-hidden='true' className='size-4' />
        Новая сессия
      </button>
    </div>
  )
}

export function WaitingState({ link }: { link: string }) {
  return (
    <div className='flex flex-col items-center text-center'>
      <div className='rounded-2xl border border-[#dce9e8] bg-[#fbfdfd] p-6'>
        <QRCodeSVG
          value={link}
          size={260}
          bgColor='#fbfdfd'
          fgColor='#102a2a'
          level='M'
          includeMargin
        />
      </div>
      <p className='mt-5 text-lg font-bold'>Отсканируйте QR-код</p>
      <p className='mt-2 max-w-xs text-sm leading-6 text-[#4a6363]'>
        Откройте приложение QRPass на телефоне и наведите камеру на код.
      </p>
    </div>
  )
}
