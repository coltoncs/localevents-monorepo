# App Store submission

Draft text and answers for App Store Connect.

## Listing

| Field | Text |
| --- | --- |
| Name (30) | 919events |
| Subtitle (30) | Find things to do nearby |
| Category | Entertainment, then Lifestyle |
| Keywords (100) | raleigh,durham,chapel hill,cary,triangle,concerts,live music,festivals,things to do,local,calendar |
| Privacy policy | https://919events.com/privacy |
| Support URL | https://919events.com/support |

**Promotional text (170):** See what's on around the Triangle this week, from
concerts and festivals to markets and family days.

**Description:**

> Find things to do in Raleigh, Durham, Chapel Hill and the rest of the Triangle.
>
> 919events gathers concerts, festivals, markets, sports, theater and community
> events from around the area in one place.
>
> • Browse by date, category and city
> • See what's on near you on the map
> • Save events and see them even when you're offline
> • Get a reminder before something you saved
> • Add events to your calendar and share them with friends
> • Get a weekly round-up of what's coming up
> • Suggest an event we've missed, or a correction
> • Run events? Apply to post your own
>
> No account is needed to browse. Sign in to save events and get reminders.

**Screenshots:** 6.9-inch iPhone, portrait: Discover, Map, an event, Saved,
Suggest an event. Use events whose photos you have the right to show.

## App privacy

No tracking and no advertising. Keep in step with
`ios/App/Resources/PrivacyInfo.xcprivacy`. All of it is linked to the account.

| Data | Why |
| --- | --- |
| Name and email address | Account (Sign in with Apple can supply a name), and applying to post events |
| User ID | Account |
| Device ID | Push notification token |
| Precise location | Searching near you, and your saved area |
| Photos or videos | Photos that authors add to their events |
| Other user content | Saved events, suggestions, posted events and author applications; recommendations |
| Product interaction | Events viewed, for recommendations |

Mapbox, which draws the maps, also collects data that is **not** linked to the
account, for app functionality and analytics: precise and coarse location, and a
user ID. People can turn this off with the ⓘ button on the map.

## Age rating

No user-to-user contact, gambling or purchases. Listings include bars and
breweries, so answer yes to infrequent alcohol references. Listings link out to
ticket sites.

## Notes for App Review

> Browsing needs no account. To try saving, reminders and account deletion
> (Profile > Delete account), sign in with the test account below. Events come
> from public sources and approved local authors. Suggestions made in the app are
> reviewed by a person before anything is published. Only authors can post
> directly: they apply in Profile > Apply to post events, and a person approves
> each one. We can remove any event and an author's right to post, and every event
> has a "Report this event" link. The test account below is an author, so you can
> try posting; please delete what you post (Manage event > Delete).

Add a test account's sign-in details in App Store Connect, not here. Make it an
author first: apply from it in the app, then approve that on the website.

## Before submitting

1. Create the app record for `com.919events.app` in App Store Connect.
2. Put the production Clerk key and the app's Mapbox token in `ios/Config/Local.xcconfig`.
3. In Xcode, Product > Archive, then Distribute App > App Store Connect. Raise
   `CURRENT_PROJECT_VERSION` in `ios/project.yml` for each upload.
4. On a real iPhone, through TestFlight, check: sign-in (email and Apple), a
   saved event's reminder, a push, a link from an email, an approved suggestion,
   posting, editing and deleting an event with a photo,
   and deleting a test account.

Crashes show up in Xcode's Organizer for people who share data with developers,
so version 1 doesn't include a crash reporter.
