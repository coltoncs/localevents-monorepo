import { createFileRoute } from '@tanstack/react-router'

export const Route = createFileRoute('/privacy')({
  head: () => ({
    meta: [
      { title: 'Privacy Policy | 919Events' },
      { name: 'description', content: 'Privacy policy for 919Events — how we collect, use, and protect your data.' },
      { property: 'og:title', content: 'Privacy Policy | 919Events' },
      { property: 'og:description', content: 'Privacy policy for 919Events.' },
    ],
    links: [
      { rel: 'canonical', href: 'https://919events.com/privacy' },
    ],
  }),
  component: PrivacyPage,
})

function PrivacyPage() {
  return (
    <main className="page-wrap px-4 py-12">
      <section className="island-shell rounded-2xl p-6 sm:p-8">
        <h1 className="display-title mb-6 text-3xl font-bold text-(--sea-ink)">
          Privacy Policy
        </h1>
        <p className="mb-4 text-sm text-(--sea-ink-soft)">
          Last updated: December 29, 2026
        </p>

        <div className="space-y-6 text-(--sea-ink-soft) leading-7">
          <div>
            <h2 className="mb-2 text-lg font-semibold text-(--sea-ink)">What We Collect</h2>
            <p>
              When you create an account on 919Events, we store the following information
              provided through your Clerk account:
            </p>
            <ul className="mt-2 list-disc space-y-1 pl-6">
              <li>Email address</li>
              <li>Username</li>
              <li>Default location (latitude, longitude, and search radius) that you set in your settings</li>
              <li>Phone number, if you choose to enable SMS notifications</li>
              <li>
                A push notification token from Apple that identifies your iPhone, if you allow
                notifications in the iOS app
              </li>
              <li>Events you save and view, which we use to recommend others</li>
              <li>
                Suggestions you send us. You can also send these without an account, and then
                they aren&apos;t linked to you.
              </li>
              <li>
                If you apply to post events: your name, email address, bio and experience
              </li>
              <li>Events you post and the photos you add to them, which are public</li>
            </ul>
          </div>

          <div>
            <h2 className="mb-2 text-lg font-semibold text-(--sea-ink)">How We Use Your Data</h2>
            <ul className="list-disc space-y-1 pl-6">
              <li>
                <strong>Email address:</strong> Used to send you weekly event digest emails if you opt in
              </li>
              <li>
                <strong>Phone number:</strong> Used to send you weekly event digest SMS messages if you opt in.
                This is a subscriber-only feature.
              </li>
              <li>
                <strong>Location:</strong> Used to find events near you and personalize your digest
              </li>
              <li>
                <strong>Your iPhone&apos;s location:</strong> If you tap the location button in the iOS
                app, your position is sent to our server to search for nearby events. We only store it
                if you save it as your default location.
              </li>
              <li>
                <strong>Push notification token:</strong> Used to send you a weekly notification if you
                opt in. It is removed when you sign out of the app.
              </li>
            </ul>
          </div>

          <div>
            <h2 className="mb-2 text-lg font-semibold text-(--sea-ink)">Photos You Submit</h2>
            <p>
              We may use any image you submit to 919Events to market and advertise 919Events,
              without paying you or asking again. This includes our listings and screenshots on
              the Apple App Store and Google Play, our website, social media, emails and paid ads.
              We may crop, resize or otherwise edit images for these uses. Please only submit
              images you have the right to share in this way.
            </p>
          </div>

          <div>
            <h2 className="mb-2 text-lg font-semibold text-(--sea-ink)">Opting Out</h2>
            <p>
              You can disable email or SMS notifications at any time from your{' '}
              <a href="/settings" className="text-(--lagoon-deep) hover:text-(--lagoon)">Settings</a> page.
              Email digests include a one-click unsubscribe link in every message. For SMS, you
              can reply STOP to any message to unsubscribe immediately. Push notifications can be
              turned off in the iOS app&apos;s Profile tab, or in your iPhone&apos;s Settings.
            </p>
          </div>

          <div>
            <h2 className="mb-2 text-lg font-semibold text-(--sea-ink)">Data Sharing</h2>
            <p>
              Other than using submitted photos in our marketing, as described above, we do not
              sell, rent, or share your personal data with third parties. We use the following
              services to operate the platform:
            </p>
            <ul className="mt-2 list-disc space-y-1 pl-6">
              <li><strong>Clerk</strong> for authentication and account management</li>
              <li><strong>Resend</strong> for sending email digests</li>
              <li><strong>Twilio</strong> for sending SMS digests</li>
              <li><strong>Apple</strong> for delivering push notifications, and for place search in the iOS app</li>
              <li>
                <strong>Mapbox</strong> for maps. In the iOS app, Mapbox also collects de-identified
                location and usage data, which you can turn off with the info button on the map
              </li>
            </ul>
            <p className="mt-2">
              These services only receive the minimum data necessary to perform their function
              (e.g., your email address to send an email, your phone number to send a text).
            </p>
          </div>

          <div>
            <h2 className="mb-2 text-lg font-semibold text-(--sea-ink)">Data Retention</h2>
            <p>
              Your data is retained as long as you have an active account. If you delete your
              account through Clerk, all associated data (preferences, notification logs, saved
              events, uploaded photos) is permanently removed from 919Events. Marketing materials
              we made with your photos before then may stay in use.
            </p>
          </div>

          <div>
            <h2 className="mb-2 text-lg font-semibold text-(--sea-ink)">Contact</h2>
            <p>
              If you have questions about this policy, you can reach us at{' '}
              <a href="mailto:support@919events.com" className="text-(--lagoon-deep) hover:text-(--lagoon)">
                support@919events.com
              </a>.
            </p>
          </div>
        </div>
      </section>
    </main>
  )
}
