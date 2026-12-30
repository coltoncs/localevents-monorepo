package config

import (
	"log"
	"os"
	"strings"

	"github.com/joho/godotenv"
)

type Config struct {
	DatabaseURL         string
	ClerkSecretKey      string
	ClerkWebhookSecret  string
	Port                string
	CORSOrigins         string
	TicketmasterAPIKey  string
	SeatGeekClientID    string
	BandsintownAppID    string
	ScraperCronSchedule string
	ScraperEnabled      bool
	R2AccountID         string
	R2AccessKeyID       string
	R2SecretAccessKey   string
	R2PublicURL         string
	R2Bucket            string
	ResendAPIKey        string
	TwilioAccountSID    string
	TwilioAuthToken     string
	TwilioFromNumber    string
	DigestCronSchedule  string
	DigestEnabled       bool
	CleanupCronSchedule string
	FrontendURL         string
	APIURL              string
	OpenAIAPIKey        string
	RecsRecomputeCron   string
	AdminAlertEmail     string
	SocialEnabled       bool
	SocialMonCron       string
	SocialFriCron       string
	SocialRenderURL     string
	SocialRenderSecret  string
	SocialCities        string
	TurnstileSecretKey  string
	IOSMinVersion       string
	APNSKey             string
	APNSKeyID           string
	APNSTeamID          string
	APNSTopic           string
	AndroidMinVersion   string
	FCMServiceAccount   string
}

func Load() *Config {
	if err := godotenv.Load(); err != nil {
		log.Println("No .env file found, using environment variables")
	}

	return &Config{
		DatabaseURL:        getEnv("DATABASE_URL", "postgres://postgres:postgres@localhost:5432/localevents?sslmode=disable"),
		ClerkSecretKey:     getEnv("CLERK_SECRET_KEY", ""),
		ClerkWebhookSecret: getEnv("CLERK_WEBHOOK_SECRET", ""),
		IOSMinVersion:      getEnv("IOS_MIN_VERSION", "0.0.0"),
		// The contents of Apple's .p8 push key, not a path to it.
		APNSKey:           getEnv("APNS_KEY", ""),
		APNSKeyID:         getEnv("APNS_KEY_ID", ""),
		APNSTeamID:        getEnv("APNS_TEAM_ID", ""),
		APNSTopic:         getEnv("APNS_TOPIC", "com.919events.app"),
		AndroidMinVersion: getEnv("ANDROID_MIN_VERSION", "0.0.0"),
		// The contents of the service account's JSON key, not a path to it.
		FCMServiceAccount:   getEnv("FCM_SERVICE_ACCOUNT", ""),
		Port:                getEnv("PORT", "8080"),
		CORSOrigins:         getEnv("CORS_ORIGINS", "http://localhost:3000"),
		TicketmasterAPIKey:  getEnv("TICKETMASTER_API_KEY", ""),
		SeatGeekClientID:    getEnv("SEATGEEK_CLIENT_ID", ""),
		BandsintownAppID:    getEnv("BANDSINTOWN_APP_ID", ""),
		ScraperCronSchedule: getEnv("SCRAPER_CRON_SCHEDULE", "0 */6 * * *"),
		ScraperEnabled:      getEnv("SCRAPER_ENABLED", "true") == "true",
		R2AccountID:         getEnv("R2_ACCOUNT_ID", ""),
		R2AccessKeyID:       getEnv("R2_ACCESS_KEY_ID", ""),
		R2SecretAccessKey:   getEnv("R2_SECRET_ACCESS_KEY", ""),
		R2PublicURL:         getEnv("R2_PUBLIC_URL", ""),
		R2Bucket:            getEnv("R2_BUCKET", "localevents-images"),
		ResendAPIKey:        getEnv("RESEND_API_KEY", ""),
		TwilioAccountSID:    getEnv("TWILIO_ACCOUNT_SID", ""),
		TwilioAuthToken:     getEnv("TWILIO_AUTH_TOKEN", ""),
		TwilioFromNumber:    getEnv("TWILIO_FROM_NUMBER", ""),
		DigestCronSchedule:  getEnv("DIGEST_CRON_SCHEDULE", "CRON_TZ=America/New_York 0 9 * * 5"),
		DigestEnabled:       getEnv("DIGEST_ENABLED", "false") == "true",
		// Runs one hour before the digest so digest emails only reference
		// images that will survive until the following week's cleanup.
		CleanupCronSchedule: getEnv("CLEANUP_CRON_SCHEDULE", "CRON_TZ=America/New_York 0 8 * * 5"),
		FrontendURL:         getEnv("FRONTEND_URL", "http://localhost:3000"),
		APIURL:              apiURL(),
		OpenAIAPIKey:        getEnv("OPENAI_API_KEY", ""),
		// Nightly at 3 AM ET — quiet window for vector recomputes.
		RecsRecomputeCron: getEnv("RECS_RECOMPUTE_CRON", "CRON_TZ=America/New_York 0 3 * * *"),
		// Comma-separated recipients for admin alerts (new suggestions, author
		// applications, event submissions). Empty disables admin alerts.
		AdminAlertEmail: getEnv("ADMIN_ALERT_EMAIL", ""),
		// Bi-weekly social event-card image generator. Monday renders an "Events
		// This Week" (Mon–Fri) card per city; Friday renders "Events This Weekend"
		// (Fri–Sun). Cards are uploaded to R2 and emailed to AdminAlertEmail for
		// manual posting. Disabled by default; needs R2 + Resend + a render URL.
		SocialEnabled:      getEnv("SOCIAL_ENABLED", "false") == "true",
		SocialMonCron:      getEnv("SOCIAL_MON_CRON", "CRON_TZ=America/New_York 0 9 * * 1"),
		SocialFriCron:      getEnv("SOCIAL_FRI_CRON", "CRON_TZ=America/New_York 0 9 * * 5"),
		SocialRenderURL:    getEnv("SOCIAL_RENDER_URL", getEnv("FRONTEND_URL", "http://localhost:3000")+"/render/social-card"),
		SocialRenderSecret: getEnv("SOCIAL_RENDER_SECRET", ""),
		SocialCities:       getEnv("SOCIAL_CITIES", "Raleigh,Durham,Chapel Hill"),
		// Cloudflare Turnstile secret used to verify the widget token on the
		// public /api/subscribe endpoint. Empty disables verification (local dev).
		TurnstileSecretKey: getEnv("TURNSTILE_SECRET_KEY", ""),
	}
}

// apiURL is the publicly reachable base URL of THIS server. Links we mail out
// that land on a backend route (digest confirm, unsubscribe) must use it rather
// than FrontendURL: the frontend only proxies /api to :8080 in the Vite dev
// server, so in production `FRONTEND_URL + /api/...` is served by the
// Cloudflare Worker, which has no such route and answers 404.
//
// Railway injects RAILWAY_PUBLIC_DOMAIN, so production works with no new
// variable to set; API_URL overrides it (e.g. once a custom API domain exists).
// Locally we fall back to FRONTEND_URL, where the dev proxy makes /api work.
func apiURL() string {
	if v := os.Getenv("API_URL"); v != "" {
		return strings.TrimSuffix(v, "/")
	}
	if domain := os.Getenv("RAILWAY_PUBLIC_DOMAIN"); domain != "" {
		return "https://" + domain
	}
	return strings.TrimSuffix(getEnv("FRONTEND_URL", "http://localhost:3000"), "/")
}

func getEnv(key, fallback string) string {
	if v := os.Getenv(key); v != "" {
		return v
	}
	return fallback
}
