import { Check, Copy, Eye, EyeOff } from 'lucide-react'
import { safeWebUrl, type Credential } from '@/lib/qrpass'

type CredentialsListProps = {
  credentials: Credential[]
  copied: string | null
  visiblePasswords: Record<number, boolean>
  setVisiblePasswords: React.Dispatch<
    React.SetStateAction<Record<number, boolean>>
  >
  copyValue: (value: string, key: string) => void
}

export function CredentialsList({
  credentials,
  copied,
  visiblePasswords,
  setVisiblePasswords,
  copyValue,
}: CredentialsListProps) {
  return (
    <div className='w-full text-left'>
      <div className='mb-4 text-sm font-semibold text-[#4a6363]'>
        {credentials.length} {credentials.length === 1 ? 'запись' : 'записей'}
      </div>
      <div className='flex flex-col gap-3'>
        {credentials.map((credential, index) => {
          const webUrl = safeWebUrl(credential.url)
          const shown = visiblePasswords[index]
          return (
            <article
              key={`${credential.url}-${index}`}
              className='rounded-2xl border border-[#dce9e8] bg-[#fbfdfd] p-4'
            >
              <div className='flex items-start justify-between gap-3'>
                <div className='min-w-0'>
                  <p
                    className='truncate text-sm font-bold'
                    title={credential.url}
                  >
                    {webUrl ? (
                      <a
                        href={webUrl}
                        target='_blank'
                        rel='noreferrer'
                        className='text-[#006766] hover:underline'
                      >
                        {credential.url}
                      </a>
                    ) : (
                      credential.url
                    )}
                  </p>
                </div>
              </div>
              <div className='mt-3 flex items-center gap-2 rounded-xl bg-[#f0f4f4] px-3 py-2'>
                <span
                  className='min-w-0 flex-1 truncate font-mono text-sm'
                  title={credential.login}
                >
                  {credential.login}
                </span>
                <button
                  aria-label='Скопировать логин'
                  onClick={() => copyValue(credential.login, `login-${index}`)}
                  className='rounded-md p-1.5 text-[#4a6363] hover:bg-white'
                >
                  {copied === `login-${index}` ? (
                    <Check
                      aria-hidden='true'
                      className='size-4 text-[#006766]'
                    />
                  ) : (
                    <Copy aria-hidden='true' className='size-4' />
                  )}
                </button>
              </div>
              <div className='mt-2 flex items-center gap-2 rounded-xl bg-[#f0f4f4] px-3 py-2'>
                <span
                  className='min-w-0 flex-1 truncate font-mono text-sm'
                  title={credential.password}
                >
                  {shown ? credential.password : '••••••••••••'}
                </span>
                <button
                  aria-label={shown ? 'Скрыть пароль' : 'Показать пароль'}
                  onClick={() =>
                    setVisiblePasswords((current) => ({
                      ...current,
                      [index]: !shown,
                    }))
                  }
                  className='rounded-md p-1.5 text-[#4a6363] hover:bg-white'
                >
                  {shown ? (
                    <EyeOff aria-hidden='true' className='size-4' />
                  ) : (
                    <Eye aria-hidden='true' className='size-4' />
                  )}
                </button>
                <button
                  aria-label='Скопировать пароль'
                  onClick={() =>
                    copyValue(credential.password, `password-${index}`)
                  }
                  className='rounded-md p-1.5 text-[#4a6363] hover:bg-white'
                >
                  {copied === `password-${index}` ? (
                    <Check
                      aria-hidden='true'
                      className='size-4 text-[#006766]'
                    />
                  ) : (
                    <Copy aria-hidden='true' className='size-4' />
                  )}
                </button>
              </div>
            </article>
          )
        })}
      </div>
    </div>
  )
}
