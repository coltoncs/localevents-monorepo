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
> • Keep your next saved events on your Home Screen or Lock Screen with widgets
> • Check saved events and what's on today from your Apple Watch
> • Get a reminder before something you saved
> • Add events to your calendar and share them with friends
> • Get a weekly round-up of what's coming up
> • Suggest an event we've missed, or a correction
> • Run events? Apply to post your own
>
> No account is needed to browse. Sign in to save events and get reminders.

**What's New in 1.1:**

> 919events now works on iPad and Apple Watch.
>
> • iPad: layouts made for the bigger screen
> • Apple Watch: see your saved events and what's on today, save events, and get
> directions
> • Widgets: your next saved events on your Home Screen, Lock Screen or watch face
> • A tinted app icon

**Screenshots:** portrait, 1206 × 2622 or 1179 × 2556 (the 6.3-inch iPhone size
Apple requires), 1 to 10 of them, PNG or JPEG with no transparency: Discover,
Map, an event, Saved, Suggest an event. Use events whose photos you have the
right to show.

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

Expected result: 13+, because of the alcohol references. Answer no or none to
everything not listed here.

- User-generated content: yes. Approved authors post events and photos.
- Advertising: yes. Website subscribers can feature events, and the app shows
  them as Featured.
- Alcohol, tobacco or drug references: infrequent. Bars and breweries host
  events (about 5% of listings in December 2026).
- Profanity or crude humor: infrequent. Some comedy and band listings.
- Mature or suggestive themes: infrequent. Occasional burlesque shows.
- Guns or other weapons: infrequent. The odd gun and knife show.

Unrestricted web access is no: links open in Safari, not in the app. Gambling
and contests are none: bingo and trivia nights are listed, not played in the app.

## Notes for App Review

> 919events covers the Triangle area of North Carolina (Raleigh, Durham, Chapel
> Hill). If you're elsewhere, choose Raleigh to see events; there's no need to
> share your location.
>
> Browsing needs no account. To try saving, reminders and account deletion
> (Profile > Delete account), sign in with the test account below. Events come
> from public sources and approved local authors. Suggestions made in the app are
> reviewed by a person before anything is published. Only authors can post
> directly: they apply in Profile > Apply to post events, and a person approves
> each one. We can remove any event and an author's right to post, and every event
> has a "Report this event" link. The test account below is an author, so you can
> try posting; please delete what you post (Manage event > Delete).

Add a test account's sign-in details in App Store Connect, not here. The
checklist below says how to make the account.

## Launch checklist

Launching from an individual account, so the seller shown is the account
holder's legal name. It can be converted to an organization later.

### 1. Done

- [x] App record for `com.919events.app`
- [x] App privacy answers
- [x] Privacy policy and support pages live
- [x] Account deletion in the app, Sign in with Apple, "Report this event"
- [x] Encryption question answered in the build (`ITSAppUsesNonExemptEncryption`)
- [x] Build 3 uploaded, replaced by build 5 (better layout on iPhone Duo)

### 2. Test build 5 through TestFlight, on a real iPhone

- [ ] The map shows the date bar with arrows
- [ ] Sign in with email, and with Apple
- [ ] Profile > Edit account
- [ ] Post, edit and delete an event with a photo
- [ ] A saved event's reminder arrives
- [ ] An event link from Messages opens the app
- [ ] The weekly push arrives (Fridays, 9 AM Eastern)
- [ ] An approved suggestion appears
- [ ] Delete a throwaway account
- [ ] The app works on an iPad, where reviewers may open iPhone apps

### 3. Reviewer's account

Make it in Clerk's production dashboard, not in the app:

- [ ] Users > Create user, with an email address you control, a username and a
      long random password
- [ ] The user's Settings tab: turn on "App review account", so Clerk never asks
      for an emailed code (needs the Native API, which is on)
- [ ] Public metadata: `{"role": "author"}`
- [ ] Sign in on a phone or simulator that has never used the account. Only a
      password should be asked for, and Profile should offer author tools
- [ ] Test account deletion with a different, throwaway account
- [ ] Keep the account after approval: Apple reviews every update. If a reviewer
      deletes it, make it again before the next one

### 4. App Store Connect

- [ ] Name, subtitle, promotional text, description, keywords (above)
- [ ] Categories, support URL, privacy policy URL
- [ ] Copyright: the year and the account holder's name
- [ ] Screenshots
- [ ] Age rating questions (above)
- [ ] Content rights: the app shows third-party content. Before confirming the
      rights to it, check each event source's terms
- [ ] Price: free
- [ ] Availability: United States only
- [ ] EU trader status, if asked
- [ ] App Review contact name, phone and email
- [ ] Notes for App Review (above)

### 5. Submit

- [ ] Choose the tested build
- [ ] Choose "Manually release this version"
- [ ] Add for Review, then Submit to App Review
- [ ] Until it's approved, keep the server up and the reviewer's account working,
      and watch for Apple's messages in App Store Connect

If it's rejected, reply there. Text and answers can be fixed without a new
build. For a code change, raise `CURRENT_PROJECT_VERSION` in `ios/project.yml`,
then Product > Archive and Distribute App in Xcode. Uploads always warn about
missing Mapbox dSYMs, which is harmless.

### 6. Release

- [ ] Press Release This Version
- [ ] Install it from the App Store and sign in
- [x] Add the App Store link to the website
- [ ] Watch crashes, reviews and support@919events.com for the first week

Crashes show up in Xcode's Organizer for people who share data with developers,
so version 1 doesn't include a crash reporter.

## Version 1.1: iPad and Apple Watch

Don't archive this until 1.0 is approved. It needs iOS 26, iPadOS 26 or
watchOS 26, and people on older versions keep 1.0. iPad support can't easily
be taken away once it's out.

- [x] In Xcode, install watchOS under Settings > Components
- [x] The first build on a real device lets Xcode register the watch app, its
      watch face and the `group.com.919events.app` app group with Apple
- [x] Try it on a real iPhone and watch: sign in and out on the iPhone and see
      the watch follow, save an event on each, open directions, and add the
      watch face widget
- [ ] Open a reminder from the watch
- [ ] On a real iPhone: add a Home Screen and a Lock Screen widget, then save and
      remove an event and see them follow. Sign out and see them empty
- [x] iPad screenshots: 13-inch, 2064 × 2752 or 2752 × 2064
- [x] Apple Watch screenshots, all from one size, such as 422 × 514 (Ultra 3)
      or 416 × 496 (Series 11)
- [x] iPhone Duo screenshots: inner 2007 × 2853, outer 1398 × 2034, or either
      sideways. Optional until April 2027, but they add a badge to the App Store
      page
- [x] Write the description and What's New (above)
- [ ] Create version 1.1.0 in App Store Connect, add the text and screenshots,
      then archive, upload and submit
