package main

import (
	"context"
	"fmt"
	"log"
	"log/slog"
	"net/http"
	"os"
	"os/signal"
	"syscall"
	"time"

	"github.com/jackc/pgx/v5/pgxpool"
	"github.com/redis/go-redis/v9"
	docs "github.com/shagalinD/session_manager/api/docs"
	"github.com/shagalinD/session_manager/internal/api"
	"github.com/shagalinD/session_manager/internal/api/middleware"
	"github.com/shagalinD/session_manager/internal/config"
	repository "github.com/shagalinD/session_manager/internal/repository/postgres"
	cache "github.com/shagalinD/session_manager/internal/repository/redis"
	"github.com/shagalinD/session_manager/internal/service"
	"github.com/shagalinD/session_manager/pkg/logger"
	httpSwagger "github.com/swaggo/http-swagger"
)

func configHandlers(dbpool *pgxpool.Pool, logger *slog.Logger, redisClient *redis.Client) api.Handlers {
	userRepo := repository.NewUserRepository(dbpool)
	authService := &service.AuthService{
		Repo:             userRepo,
		JWTAccessSecret:  []byte(config.AppConfig.Server.JWTAccessSecret),
		JWTRefreshSecret: []byte(config.AppConfig.Server.JWTRefreshSecret),
	}
	authHandler := &api.AuthHandler{
		S:      authService,
		Logger: logger,
	}

	sessionService := &service.SessionService{
		SessionStore: &cache.RedisStorage{
			Client: redisClient,
			Ctx:    context.Background(),
			Logger: logger,
		},
	}
	sessionHandler := &api.SessionHandler{
		Service:    sessionService,
		Logger:     logger,
		SessionTTL: config.AppConfig.Server.SessionTTL,
	}

	return api.Handlers{
		AuthHandler:    authHandler,
		SessionHandler: sessionHandler,
	}
}

func configMiddleware(logger *slog.Logger) *middleware.Middlewares {
	authMiddleware := &middleware.AuthMiddleware{
		Logger:           logger,
		JWTAccessSecret:  []byte(config.AppConfig.Server.JWTAccessSecret),
		JWTRefreshSecret: []byte(config.AppConfig.Server.JWTRefreshSecret),
	}
	rateLimitMiddleware, err := middleware.NewIPRateLimitMiddleware(
		60,
		time.Minute,
		config.AppConfig.Server.TrustedProxyCIDRs,
	)
	if err != nil {
		panic(err)
	}

	return &middleware.Middlewares{
		AuthMiddleware:      authMiddleware,
		RateLimitMiddleware: rateLimitMiddleware,
	}
}

func assignHandlers(mx *http.ServeMux, h api.Handlers, _ *middleware.Middlewares) {
	mx.HandleFunc("GET /health", func(w http.ResponseWriter, r *http.Request) {
		w.Write([]byte("Server is up and running"))
	})
	mx.HandleFunc("POST /v1/auth/register", h.AuthHandler.Register)
	mx.HandleFunc("POST /v1/auth/login", h.AuthHandler.Login)
	mx.HandleFunc("POST /v1/auth/refresh", h.AuthHandler.RefreshTokens)

	mx.HandleFunc("POST /v1/api/session", h.SessionHandler.CreateSession)
	mx.HandleFunc("POST /v1/api/credentials", h.SessionHandler.PostCredential)
	mx.HandleFunc("GET /v1/api/credentials", h.SessionHandler.GetCredentials)

	mx.Handle("/v1/swagger/", httpSwagger.Handler(
		httpSwagger.URL("/v1/swagger/doc.json"),
	))
}

// @securityDefinitions.apikey Bearer
// @in header
// @name Authorization
// @description Введите "Bearer" с пробелом и JWT-токеном
func main() {
	// Config
	if err := config.LoadConfig(); err != nil {
		panic(err)
	}

	// Logger
	logger := logger.NewLogger(config.AppConfig.Server.LogLevel)
	logger.Info("Connecting to PostgreSQL database...")

	// DBs connection
	dsn := fmt.Sprintf(
		"host=%s port=%s dbname=%s user=%s password=%s sslmode=disable",
		config.AppConfig.Postgres.Host,
		config.AppConfig.Postgres.Port,
		config.AppConfig.Postgres.Name,
		config.AppConfig.Postgres.User,
		config.AppConfig.Postgres.Password,
	)

	dbpool, err := config.ConnectDB(&config.AppConfig.Postgres, dsn)

	if err != nil {
		logger.Error(err.Error())
		panic(err)
	} else {
		logger.Info("Successfully connected to PostgreSQL database!")
	}

	logger.Info("Connecting to Redis database...")
	redisClient, err := config.ConnectRedis(&config.AppConfig.Redis)

	if err != nil {
		panic(err)
	}
	logger.Info("Successfully connected to Redis database!")

	// Swagger metadata
	docs.SwaggerInfo.Title = "Session Manager API"
	docs.SwaggerInfo.Description = "Authentication, session and credential management API"
	docs.SwaggerInfo.Version = "1.0"
	docs.SwaggerInfo.BasePath = "/"
	docs.SwaggerInfo.Schemes = []string{"https"}

	mx := http.NewServeMux()
	handlers := configHandlers(dbpool, logger, redisClient)
	middlewares := configMiddleware(logger)
	assignHandlers(mx, handlers, middlewares)

	srv := &http.Server{
		Addr:              config.AppConfig.Server.Port,
		Handler:           middlewares.RateLimitMiddleware.Limit(mx),
		ReadTimeout:       config.AppConfig.Server.ReadTimeout,
		ReadHeaderTimeout: config.AppConfig.Server.ReadHeaderTimeout,
		WriteTimeout:      config.AppConfig.Server.WriteTimeout,
		IdleTimeout:       config.AppConfig.Server.IdleTimeout,
	}

	go func() {
		if err := srv.ListenAndServe(); err != nil && err != http.ErrServerClosed {
			log.Fatalf("Ошибка запуска: %v", err)
		} else {
		}
	}()
	logger.Info("Server successfully started: https://localhost" + "/health")

	// Graceful shutdown
	quit := make(chan os.Signal, 1)
	signal.Notify(quit, syscall.SIGINT, syscall.SIGTERM)
	<-quit
	logger.Info("Received signal to shutdown...")

	ctx, cancel := context.WithTimeout(context.Background(), config.AppConfig.Server.ShutdownTimeout)
	defer cancel()

	if err := srv.Shutdown(ctx); err != nil {
		log.Fatal("Ошибка при graceful shutdown:", err)
	}
	logger.Info("Server stopped gracefully")
}
