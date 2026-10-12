const API_ORIGIN = 'https://qrpass.tech'

export async function GET(request: Request) {
  const session = new URL(request.url).searchParams.get('session')
  if (!session) return Response.json({ error: 'Session is required' }, { status: 400 })

  const response = await fetch(`${API_ORIGIN}/v1/api/credentials?session=${encodeURIComponent(session)}`, {
    cache: 'no-store',
  })

  return new Response(await response.text(), {
    status: response.status,
    headers: { 'content-type': response.headers.get('content-type') ?? 'application/json' },
  })
}
