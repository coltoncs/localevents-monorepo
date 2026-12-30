package router

import (
	"time"

	"github.com/go-chi/chi/v5"
	chimiddleware "github.com/go-chi/chi/v5/middleware"
	"github.com/jackc/pgx/v5/pgxpool"
	"github.com/prometheus/client_golang/prometheus/promhttp"

	"github.com/coltonsweeney/localevents/server/internal/account"
	"github.com/coltonsweeney/localevents/server/internal/config"
	"github.com/coltonsweeney/localevents/server/internal/handler"
	"github.com/coltonsweeney/localevents/server/internal/metrics"
	"github.com/coltonsweeney/localevents/server/internal/middleware"
	"github.com/coltonsweeney/localevents/server/internal/notifier"
	"github.com/coltonsweeney/localevents/server/internal/recommend"
	"github.com/coltonsweeney/localevents/server/internal/search"
	"github.com/coltonsweeney/localevents/server/internal/social"
	"github.com/coltonsweeney/localevents/server/internal/storage"
	"github.com/coltonsweeney/localevents/server/internal/store"
)

func New(queries *store.Queries, pool *pgxpool.Pool, cfg *config.Config, digestRunner *notifier.Runner, r2 *storage.R2Client, recs *recommend.Service, alerter *notifier.AdminAlerter, socialGen *social.Generator, searchSvc *search.Service) *chi.Mux {
	r := chi.NewRouter()

	r.Use(chimiddleware.Logger)
	r.Use(chimiddleware.Recoverer)
	r.Use(chimiddleware.RealIP)
	r.Use(middleware.CORS(cfg.CORSOrigins))
	r.Use(metrics.Middleware)

	r.Handle("/metrics", promhttp.Handler())

	eventHandler := handler.NewEventHandler(queries, pool, r2, alerter, searchSvc)
	venueHandler := handler.NewVenueHandler(queries)
	userHandler := handler.NewUserHandler(queries)
	// Only pass R2 when configured: a nil *R2Client in the interface isn't nil.
	var userImages account.ImageStore
	if r2 != nil {
		userImages = r2
	}
	accountHandler := handler.NewAccountHandler(account.NewDeleter(queries, userImages), cfg.ClerkWebhookSecret)
	appHandler := handler.NewApplicationHandler(queries, alerter)
	imageHandler := handler.NewImageHandler(queries, r2)
	sitemapHandler := handler.NewSitemapHandler(queries)
	deviceHandler := handler.NewDeviceHandler(queries)
	notificationHandler := handler.NewNotificationHandler(queries, cfg.FrontendURL, cfg.ClerkSecretKey, digestRunner)
	subscribeHandler := handler.NewSubscribeHandler(queries, digestRunner.Email, cfg.FrontendURL, cfg.APIURL, cfg.TurnstileSecretKey)
	coverageHandler := handler.NewCoverageHandler(queries)
	digestHandler := handler.NewDigestHandler(digestRunner, queries)
	socialHandler := handler.NewSocialHandler(socialGen)
	suggestionHandler := handler.NewSuggestionHandler(queries, alerter)
	smsWebhookHandler := handler.NewSMSWebhookHandler(queries)
	adminHandler := handler.NewAdminHandler(queries)
	recsHandler := handler.NewRecommendationHandler(queries, recs)

	r.Route("/api", func(r chi.Router) {
		r.Get("/health", handler.NewHealthHandler(cfg.TurnstileSecretKey).Check)
		r.Get("/app-config", handler.NewAppConfigHandler(cfg.IOSMinVersion, cfg.AndroidMinVersion).Get)
		r.Get("/sitemap.xml", sitemapHandler.Sitemap)
		r.Get("/unsubscribe/{token}", notificationHandler.Unsubscribe)
		r.Post("/sms/incoming", smsWebhookHandler.Incoming)
		// Authenticated by signature, not session.
		r.Post("/webhooks/clerk", accountHandler.ClerkWebhook)
		// Public anonymous email-digest signup (double opt-in). Turnstile-gated in
		// the handler; rate-limited per IP as a second layer against abuse.
		r.With(middleware.RateLimit(10, time.Hour)).Post("/subscribe", subscribeHandler.Subscribe)
		r.Get("/subscribe/confirm/{token}", subscribeHandler.Confirm)
		// Cities we currently have events in — steers digest signup to useful areas.
		r.Get("/coverage/cities", coverageHandler.Cities)

		// Public routes with optional auth
		r.Group(func(r chi.Router) {
			r.Use(middleware.OptionalAuth())
			r.Get("/events", eventHandler.List)
			r.Get("/events/map", eventHandler.ListMap)
			r.Get("/events/featured", eventHandler.ListFeatured)
			r.Get("/events/series/{seriesId}", eventHandler.ListSeriesEvents)
			r.Get("/events/{id}", eventHandler.Get)
			r.Get("/events/{id}/save-count", eventHandler.SaveCount)
			r.Get("/venues", venueHandler.List)
			r.Get("/venues/{id}", venueHandler.Get)
			// Anyone may submit a suggestion; unauthenticated submissions are
			// rate-limited per IP to blunt spam and still land in the review queue.
			r.With(middleware.RateLimit(10, time.Hour)).Post("/suggestions", suggestionHandler.Create)
		})

		// Authenticated routes (any signed-in user)
		r.Group(func(r chi.Router) {
			r.Use(middleware.RequireAuth())
			r.Get("/me", userHandler.GetMe)
			r.Put("/me", userHandler.UpdateMe)
			r.Delete("/me", accountHandler.DeleteMe)
			r.Get("/me/events", userHandler.ListMyEvents)
			r.Get("/me/feature-quota", eventHandler.FeatureQuota)
			r.Get("/me/featured-events", eventHandler.ListMyFeatured)
			// Featuring is open to any signed-in user; the handler enforces the
			// feature_events subscription entitlement and the monthly cap.
			r.Post("/events/{id}/feature", eventHandler.Feature)
			r.Delete("/events/{id}/feature", eventHandler.Unfeature)
			r.Get("/me/saved", userHandler.ListSaved)
			r.Post("/me/saved/{eventId}", userHandler.SaveEvent)
			r.Delete("/me/saved/{eventId}", userHandler.UnsaveEvent)
			r.Post("/author-applications", appHandler.Submit)
			r.Get("/me/application", appHandler.GetMyApplication)
			r.Get("/me/notifications", notificationHandler.GetPreferences)
			r.Put("/me/notifications", notificationHandler.UpdatePreferences)
			r.Post("/me/devices", deviceHandler.Register)
			r.Delete("/me/devices/{token}", deviceHandler.Remove)
			r.Post("/me/notifications/trigger-digest", notificationHandler.TriggerDigest)
			r.Get("/me/recommendations", recsHandler.List)
			r.Post("/me/event-views/{eventId}", recsHandler.RecordView)
			r.Post("/images/presign", imageHandler.Presign)
			r.Post("/images/confirm", imageHandler.Confirm)
			r.Get("/images", imageHandler.List)
			r.Delete("/images/{id}", imageHandler.Delete)
		})

		// Author/Admin routes
		r.Group(func(r chi.Router) {
			r.Use(middleware.RequireAuth())
			r.Use(middleware.RequireRole(middleware.RoleAuthor, middleware.RoleAdmin))
			r.Post("/events", eventHandler.Create)
			r.Post("/events/series", eventHandler.CreateSeries)
			r.Put("/events/series/{seriesId}", eventHandler.UpdateSeries)
			r.Put("/events/{id}", eventHandler.Update)
			r.Delete("/events/{id}", eventHandler.Delete)
			r.Post("/venues", venueHandler.Create)
			r.Put("/venues/{id}", venueHandler.Update)
			r.Get("/me/suggestions", suggestionHandler.ListMyEventSuggestions)
			r.Post("/suggestions/{id}/approve", suggestionHandler.Approve)
			r.Post("/suggestions/{id}/reject", suggestionHandler.Reject)
		})

		// Admin routes
		r.Group(func(r chi.Router) {
			r.Use(middleware.RequireAuth())
			r.Use(middleware.RequireRole(middleware.RoleAdmin))
			r.Get("/admin/applications", appHandler.ListPending)
			r.Get("/admin/applications/past", appHandler.ListPast)
			r.Post("/admin/applications/{id}/approve", appHandler.Approve)
			r.Post("/admin/applications/{id}/reject", appHandler.Reject)
			r.Post("/admin/digest/trigger", digestHandler.Trigger)
			r.Post("/admin/push/test", digestHandler.TestPush)
			r.Post("/admin/social/trigger", socialHandler.Trigger)
			r.Get("/admin/social/cities", socialHandler.Cities)
			r.Post("/admin/social/generate", socialHandler.GenerateRange)
			r.Get("/admin/social/backgrounds", socialHandler.Backgrounds)
			r.Post("/admin/social/background", socialHandler.UploadBackground)
			r.Get("/admin/suggestions", suggestionHandler.ListPending)
			r.Get("/admin/suggestions/past", suggestionHandler.ListPast)
			r.Get("/admin/stats", adminHandler.GetStats)
		})
	})

	return r
}
