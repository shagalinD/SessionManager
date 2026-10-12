const API_ORIGIN = 'https://qrpass.tech'

export async function POST() {
  const response = await fetch(`${API_ORIGIN}/v1/api/session`, {
    method: 'POST',
    cache: 'no-store',
  })

  return new Response(await response.text(), {
    status: response.status,
    headers: { 'content-type': response.headers.get('content-type') ?? 'application/json' },
  })
}
