package middleware

type Middlewares struct {
	AuthMiddleware      *AuthMiddleware
	RateLimitMiddleware *IPRateLimitMiddleware
}

type errorResponse struct {
	Error string `json:"error"`
}
