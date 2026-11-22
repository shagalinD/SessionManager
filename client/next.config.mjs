/** @type {import('next').NextConfig} */
const nextConfig = {
  // ✅ Включаем статический экспорт
  output: 'export',

  // ✅ Next.js обычно требует trailing slash для статики,
  // чтобы /dashboard/ корректно находил /dashboard/index.html
  trailingSlash: true,

  typescript: {
    ignoreBuildErrors: true,
  },
  images: {
    unoptimized: true, // ✅ уже правильно — обязательно для static export
  },
}

export default nextConfig
