# Releasing on the App Store

A walk-through for a first release, in the order to do it. It assumes you already belong to the
Apple Developer Program. Apple changes these screens from time to time, so where a number matters
(screenshot sizes, character limits) trust what App Store Connect shows you over what is written
here. The figures below were read from Apple's help pages in November 2026.

The words for the listing itself are in `app-store-listing.md`.

## 0. Before you start

Settle these first; several steps cannot be undone easily.

| Decision | Status |
| --- | --- |
| App name | **Mahjong Atlas.** Must be unique on the App Store; it is reserved when you create the app record. If App Store Connect says it is taken, see the fallbacks in the listing file. |
| Bundle identifier | **`com.irendi.mahjong-atlas`**, already set on both app targets. **It can never be changed once the app record exists.** Sharing one identifier is what makes iPhone, iPad and Mac a single purchase. |
| SKU | Any private label for your own records, for example `mahjong-atlas-1`. Never shown to customers. |
| Support mailbox | Create `mahjong-atlas-support@irendi.com` before the site goes live. It is printed in the privacy policy, on the support page and in the app's Settings (`AppInfo.supportEmail`). If you choose a different address, change it in those places. |
| Website live | The privacy policy and support pages must be reachable when you submit. Upload the `site/` folder so that it answers at `https://irendi.com/mahjong/`. |
| Source published | Done on 2 December 2026. The app's Settings, the site and the privacy policy link to `github.com/msharpe248/mahjong-atlas` and its issues page. |

## 1. One-time account setup

Do these first: the banking and tax checks can take a few days, and a paid app cannot go on sale
until they are finished.

1. **Paid Apps agreement.** In App Store Connect, open *Business* (older accounts: *Agreements,
   Tax, and Banking*). Accept the Paid Apps agreement, add a bank account, and fill in the tax
   forms. Wait until the agreement shows as active.
2. **Small Business Program.** Apple's commission on a paid app is 30%, or 15% if you are enrolled
   in the App Store Small Business Program. Developers new to the App Store qualify. Enrol at
   <https://developer.apple.com/app-store/small-business-program/>; you must be the Account Holder
   and have accepted the Paid Apps agreement. The lower rate starts 15 days after the end of the
   fiscal month in which you are approved, so enrol before launch.
3. **Trader status (European Union).** Apple asks every developer to say whether they are a
   "trader" under the EU Digital Services Act; you will be asked when you submit your first app if
   you have not already answered. If you are a trader, an address or P.O. box, a phone number and
   an email address are shown on your product page in EU countries. Selling a paid app is one of
   the things that points towards being a trader, though Apple says a hobbyist with no intention of
   commercialising may not be one, and suggests asking a legal adviser if unsure. Decide this
   before launch: your choices are to declare as a trader and publish contact details, declare as
   a non-trader if that is accurate, or leave the EU countries out of the app's availability.

## 1a. Publish the source on GitHub

Done: the repository at `github.com/msharpe248/mahjong-atlas` was made public on 2 December 2026,
with *Issues* switched on and the website set to `https://irendi.com/mahjong/`. The app's links to
the source and to the issues page answer for anyone.

Two things to keep in mind from now on, because every push is public:

- Every commit carries an author name and email address, and GitHub shows them. This repository
  is set up so that the address is your GitHub private "noreply" address, not a real one. Check
  with `git log --format='%an <%ae>' | sort -u`, and make any clone you commit from use the same
  address (`git config user.email ...` inside the clone), because your global git settings are
  separate.
- The commit messages end with a `Co-Authored-By` line and a session link added by Claude Code.

The issue forms in `.github/ISSUE_TEMPLATE` appear automatically once the repository is on
GitHub: one for problems, one for rules. GitHub will show the licence as "Other", because the
Commons Clause makes it more than plain MIT; that is expected.

## 2. Sign Xcode in to your developer account

The project already names the bundle identifier (`com.irendi.mahjong-atlas`, both app targets) and
the team (`VMSX33UB7F`, set once for the whole project; it is the team of the Developer ID
certificate on this Mac). If the app should be sold by a different team, change `DEVELOPMENT_TEAM`
under the project's build settings.

What is left is to let Xcode use the account, because signing for the App Store needs it:

1. Xcode, *Settings*, *Accounts*, the **+** button, *Apple Account*. Sign in with the Apple
   Account that holds the developer membership.
2. Open `Mahjong.xcodeproj`, select the project, then the **Mahjong iOS** target, *Signing &
   Capabilities*. *Automatically manage signing* should be ticked, the team shown, and no error
   underneath. Check the **Mahjong Mac** target in the same way.
3. The version is 1.0 and the build is 1. The build number must go up every time you upload
   another build of the same version.

With automatic signing, Xcode registers the identifier with Apple and makes the certificates for
you. A "Developer ID Application" certificate is for Mac apps given out *outside* the App Store;
it plays no part here. Everyday debug builds of the Mac app are signed "to run locally" and need
no account; release builds, which is what an archive is, are signed with the team.

## 3. Create the app record

In App Store Connect: *Apps*, the **+** button, *New App*.

- **Platforms:** tick iOS and macOS. One record, both platforms: a customer who buys it gets both.
- **Name:** Mahjong Atlas.
- **Primary language:** English (U.S.) or English (U.K.).
- **Bundle ID:** pick `com.irendi.mahjong-atlas`. It is registered with Apple already: exporting a trial build on 1 December 2026 made Xcode register it.
- **SKU:** your private label.
- **User access:** Full Access.

## 4. App information

Under *General → App Information*:

- **Subtitle:** up to 30 characters. See the listing file.
- **Category:** Games, with the subcategories Board and Card (or Board alone).
- **Content rights:** the app does not contain or show third-party content.
  One thing to weigh when answering: since 2 December 2026 the shuffle and the tile slide are
  edited from another person's recording, released under CC0 (see `docs/sound-files.md`,
  Provenance). The owner decides whether that changes the answer; if it does, the answer is
  that the app contains third-party content and has the rights to it.
- **Age rating:** fill in the questionnaire. Answer "none" throughout, including *simulated
  gambling*. Apple defines that as "betting or wagering without using real money or in-game
  currency that can be exchanged for real money", and nothing in the app is a bet: the player
  never stakes anything on an outcome, there is no currency or chips, and the numbers that move
  between players at the end of a hand are the score. There is no real-money gambling, no loot
  boxes, no purchases inside the app, no web access and no user-generated content. The answer
  matters beyond the age shown: Australia gives any app with simulated gambling its own R 18+
  rating. If a reviewer reads the words "stake" and "pot" in the Filipino rules differently, they
  will say so and the answer can be changed then. Apple added questions on 16 November 2026;
  answer those as they are worded.
- **Privacy policy URL:** `https://irendi.com/mahjong/privacy.html`. Required.

## 5. Price and where it is sold

Under *Monetization → Pricing and Availability*:

- **Price:** choose United States $1.99 as the base price. Apple works out the equivalent in every
  other currency; you can adjust individual countries if you wish. One price covers iPhone, iPad
  and Mac.
- **Availability:** all countries and regions, then untick **China mainland**. Apple requires
  games sold there to hold a government approval number. Untick the EU countries too if that is
  how you decided the trader question.

There are no in-app purchases or subscriptions to set up.

## 6. App privacy

Under *Trust & Safety → App Privacy* (or *App Privacy* in the sidebar):

- **Data collection:** choose "No, we do not collect data from this app". The product page will
  then show "Data Not Collected".

This is true because the app has no network access at all. If a later version adds analytics,
crash reporting or online play, this answer and the privacy policy both have to change.

## 7. The version page, once for each platform

Open *iOS App → 1.0 Prepare for Submission*, and later the same under *macOS App*. Most text
carries over from one platform to the other, but the description, the promotional text and the
screenshots are entered separately for each.

**Screenshots.** PNG or JPEG, with no transparency, up to ten for each size. As listed by Apple on
1 December 2026 (the page now names iPhones by kind of display, and the size it requires changed
from the large display to the medium one):

| For | Size in pixels (portrait; landscape is the reverse) |
| --- | --- |
| iPhone with Dynamic Island, medium display. **Required.** | 1206 × 2622 or 1179 × 2556 |
| iPhone with Dynamic Island, large display. Optional. | 1320 × 2868, 1290 × 2796 or 1260 × 2736 |
| iPhone Duo. Optional until April 2027 (see below). | 1398 × 2034 (closed) or 2007 × 2853 (open) |
| iPad, 13-inch. Required for an app that runs on iPad. | 2064 × 2752 or 2048 × 2732 |
| Mac | 1280 × 800, 1440 × 900, 2560 × 1600 or 2880 × 1800 |

Other sizes are scaled from these by Apple. A picture of the wrong size for the slot is refused
with "File dimensions are invalid". Apple says screenshots for the folding iPhone Duo become
required in April 2027 for apps built with the iOS 27.1 SDK or later. Screenshots must show the
app in use.

`tools/store-screenshots.sh` makes the whole set and puts it in `screenshots/` (which git
ignores, because the pictures are large and the script makes them again in about fifteen
minutes). Name one or more sets after it to remake only those.

| Folder | Size | What they are |
| --- | --- | --- |
| `screenshots/iphone` | 1206 × 2622 | The real app on an iPhone 17 Pro simulator, upright. The required size. |
| `screenshots/iphone-large` | 1320 × 2868 | The same on an iPhone 17 Pro Max simulator, for the large-display slot if App Store Connect offers it. |
| `screenshots/ipad` | 2752 × 2064 | The real app on a 13-inch iPad simulator, on its side. |
| `screenshots/duo` | 1398 × 2034 | The real app on an iPhone Duo simulator, closed and upright: its outer screen. The same ten pictures as the iPhone set. |
| `screenshots/duo-open` | 2853 × 2007 | The Duo open and on its side: the app's table drawn at the size of its inner screen (951 × 669 points, at three times the size). Drawn, not photographed, because a Duo simulator starts closed and nothing on the command line opens it; so there is no clock in the column at the right, and the margins at the top and bottom are estimates. To use photographs instead, open a Duo simulator in DeviceHub, turn it on its side, and save its screen from there. |
| `screenshots/mac` | 2880 × 1800 | The app's table drawn at the size of a 1440 × 900 Mac window, at double resolution. These are drawn from the app's own code, not photographed from a window, so they have no title bar. |

Upload them in the order of their numbers; the first two or three are what people see in search
results. Ten is the most Apple accepts for each device. Run the script again after any change to
how the app looks.

**Text.** Promotional text, description and keywords: see the listing file.

**URLs.**
- Support URL: `https://irendi.com/mahjong/support.html`
- Marketing URL (optional): `https://irendi.com/mahjong/`

**Copyright:** `2026 Michael Sharpe`

**App Review information.** Your name, phone number and email address, so that the reviewer can
reach you; these are not published. No sign-in is needed, so leave the demo account empty. Put the
notes from the listing file in the *Notes* box.

**Version release:** choose *Manually release this version*, so that passing review does not put
it on sale before you have looked at the product page.

## 8. Build and upload

Do this once for each platform.

1. In Xcode, choose the scheme **Mahjong iOS** and the destination *Any iOS Device (arm64)*.
2. *Product → Archive*. When it finishes, the Organizer window opens.
3. Select the archive, *Distribute App*, *App Store Connect*, *Upload*, and accept the defaults.
4. Repeat with the scheme **Mahjong Mac** and the destination *My Mac*.

Each build appears in App Store Connect under *TestFlight* after ten minutes or so of processing;
Apple emails you if it finds a problem. The export-compliance question is already answered in the
project (the app uses no encryption of its own), so you should not be asked.

Apple currently requires uploads to be built with Xcode 26 or later. This Mac has Xcode 27.1.

The same from Terminal, in the project folder. Both steps were tried on 1 December 2026 and signed
correctly (an "Apple Distribution" certificate that Apple keeps for the team, and a store
provisioning profile for the identifier):

```
xcodebuild -project Mahjong.xcodeproj -scheme "Mahjong iOS" -destination "generic/platform=iOS" \
    -configuration Release -archivePath build/MahjongAtlas-iOS.xcarchive -allowProvisioningUpdates archive
xcodebuild -exportArchive -archivePath build/MahjongAtlas-iOS.xcarchive \
    -exportOptionsPlist ExportOptions.plist -exportPath build/export-iOS -allowProvisioningUpdates
```

Type `umask 022` in that Terminal window first. This Mac's own setting (027) makes new files
unreadable to other users, and Apple refuses a Mac package like that: "The installer package
includes files that are only readable by the root user." It was the code signature's list of
resources, which is written at archive time, so the archive has to be made again under 022, not
only the export.

For the Mac, use the scheme `Mahjong Mac` and the destination `generic/platform=macOS`.
`ExportOptions.plist` holds `method` = `app-store-connect`, `signingStyle` = `automatic`, `teamID`
= `VMSX33UB7F`, and `destination` = `export` to make the `.ipa` or `.pkg` on this Mac without
sending it, or `upload` to send it to App Store Connect. An upload needs the app record of
section 3 to exist first.

Uploaded so far, both apps each time, on 2 December 2026 unless a row says otherwise:

| Build | Commit tagged | What changed |
| --- | --- | --- |
| 1.0 (1) | `build-1.0-1` | The first upload. |
| 1.0 (2) | `build-1.0-2` | Findings from trying build 1 on a phone: tiles can be dragged between the two rows of the hand without being thrown, the phone's loose discards are one row of seven, every hand in the closest-hands strip opens laid out with your tiles, and the table says when your call for a discard lost to another player's. |
| 1.0 (3) | `build-1.0-3` | A table on its side: on a phone the side players' names sit down the sides with their tiles and the chart of discards is two rows the width of the table, with the loose discards in a row beneath; on an iPad or a Mac the wall is a rectangle, the chart has three rows and the player at the top has more room. A new shuffle and tile slide, and the players say Chow, Pung, Kong, Flower and Mahjong aloud, with a voice to choose for each player in Settings. |
| 1.0 (4) | `build-1.0-4` | A new shuffle and tile slide, edited from a recording of real tiles (CC0; see `docs/sound-files.md`, Provenance). Nothing else changed. |
| 1.0 (5) | `build-1.0-5` | An iPhone Duo opened and held on its side: the table is laid over the column the system keeps for the clock, the chart of discards has three rows, and the player at the top has two rows with the name in a fixed place (also on a short Mac window). The Sort, Hint and Discard buttons keep their width when your own sets share their row. Uploaded on 3 December 2026; the open Duo was checked in off-screen pictures only, not on its screen. |
| 1.0 (6) | `build-1.0-6` | The result card's Scores button is now Hands (the match so far, hand by hand), with a new Breakdown beside it: every player's tiles set by set, what each hand scored line by line, and every payment with what it was for. The all-time figures moved to Statistics on the home screen, which keeps the ten best hands won under each set of rules with their tiles. A tile carried along your hand opens a gap where it will land, the tiles in your hand sit a little unevenly, and the strip above them says "7 points, or 8 if you draw it". Uploaded on 3 December 2026. The store screenshots that show the result card still show the Scores button. |
| 1.0 (7) | `build-1.0-7` | Aim for a hand: press a hand in the strip above your tiles and tick Aim for this hand. Your tiles are kept in that hand's order with the ones it has no use for faded, the hand leads the strip with the tiles it still needs and how many of each are unseen, Hint advises for that hand, and a discard on offer says whether calling it fits the hand or would rule it out. Sort and dragging tiles into a new order are off while a hand is chosen. Of tiles that would serve a hand equally, the one kept is the one with more copies unseen. Uploaded on 3 December 2026. **Released**, and also tagged `v1.0`: approved by App Review and released by the project owner; recorded here on 4 December 2026. The Mac app's approval and release followed on 5 December 2026. The first submission was sent back for fuller review notes, which are in `app-store-listing.md`. |
| 1.1 (8) | `build-1.1-8` | Review the Play: from a hand's Breakdown, step back through the hand with all four players' tiles face up, on a sheet that grows to show all four on the Mac and the iPad. Each hand that did not go out says how many tiles it was from complete and what it was closest to, and under seven rule sets what its finished sets and flowers would have counted for. On the Mac, the note at the top of a British breakdown is no longer cut off. Uploaded on 5 December 2026. **Approved** by App Review for both iOS and macOS, and also tagged `v1.1`; recorded here on 7 December 2026. |
| 1.2 (9) | `build-1.2-9` | Vietnamese rules, a twelfth rule set: sixteen flowers and jokers that each stand for one kind of tile, set aside before play or on a turn, pushed out of a pung, or thrown for a hand of nothing else; scored in phán and mủn, with the Classic set of 160 tiles or the Modern game with two to four sets of jokers and an optional Honor Joker. New Game has the joker and bonus choices, and the help, tile guide, scoring reference, breakdown and Review the Play cover the new rules. Built from Bridget Young's "How to Play Vietnamese Mahjong" (Revised and Expanded Edition), credited in the help, which also lists each reading the game makes. Uploaded on 7 December 2026. **Released**, and also tagged `v1.2`: recorded here on 27 December 2026 on the owner's word that 1.2 is out. |
| 1.3 (10) | `build-1.3-10` | Hand lists: hands added to any game from New Game, in order, with the game's own hands among them or left out in the Australian and American games. Two lists come with the game, Thompson & Maloney (81 hands) and one club's house values to go on top of it (the U3A Social House Rules), and the Australian sheet and the American card can be read and copied as lists. Every hand in a list is shown with an example in tiles. A hand is built from parts drawn as tiles, with wildcard tiles where a tile is still open, or typed as text, and a list is passed on as text. In the Australian game, scoring is Flat or By value, and there are four more options: crossing off that starts again each round, East staying after a drawn hand, no fishing points in a drawn hand, and goulash exchanges between pairs. Games with lists added are counted apart in Statistics. Uploaded on 27 December 2026 for testing; not submitted when this was written. |
| 1.3 (11) | `build-1.3-11` | Build 10, with: the Thompson & Maloney list checked against the book's own synopsis of special hands and made complete (84 hands: two added, one value and the tiles of seven corrected); a hand the tiles cannot make says so in the editor, and why; the winner's tiles shown in the order of the hand made; the hand's number in the match on the table and on the result ("hand 10 of 16"); and, under Vietnamese rules, Beginner and Intermediate computer players that give more room. Uploaded on 27 December 2026 for testing; not submitted when this was written. |
| 1.3 (12) | `build-1.3-12` | Build 11, with a minimum to go out for the three games that set none of their own: New Game's "A hand needs at least", for the British game (on the whole score), the Australian game where hands score by value, and the American card. Hands that can never be worth the amount are left out of the game for everyone, the computer players included, and nobody fishes for one; a hand worth it only while no set has been claimed is played concealed. The Australian and American amounts are the values of the hands in play, each Australian one shown with its fishing figure. A hand list can suggest an amount (a `Minimum <rules>:` line in its text), which New Game marks and does not set; the U3A Social House Rules list suggests 1,000. A list with that line does not paste into builds 10 and 11. Uploaded on 28 December 2026 for testing; not submitted when this was written. |
| 1.3 (13) | `build-1.3-13` | Build 12, with: a third list that comes with the game, Australian Scoring Games (245 hands of an Australian scoring list, for the Australian game, each with its value; eight hands of the source that cannot be written exactly are left out and named in the help); in the hand language, a limit on which numbers of a suit a hand may hold (`; bamboo 2 3 4 6 8`, `; A 1-4`, `; numbers 3-7`); and in the hand editor, Duplicate This Hand, the limits after the semicolon set by pressing under "Only some tiles", and tiles of a shared number in the tile-by-tile picker. Uploaded on 28 December 2026 for testing; not submitted when this was written. |
| 1.3 (14) | `build-1.3-14` | Build 13, with: a switch for each hand of a player's own list, which leaves the hand out of new games and keeps it in the list (`Switch: off` in the list's text; a list with that line does not paste into builds 10 to 13); a list of the player's own saying at its head that it can be changed, with its name, notes, minimums and each hand's worth in boxes, and Copy to My Lists at the head of a list the game comes with; the result of an Australian hand saying only the way the hand was made, where a list gives several; and the result card's scroll bar beside the scores and not over them. Uploaded on 29 December 2026 for testing; not submitted when this was written. |
| 1.3 (15) | `build-1.3-15` | Build 14, with: a hand in a player's own list shown across the whole row with an arrow, as in a list to read, and its switch moved to the top of the hand's own screen; in the list, a hand switched by swiping it to the right or from its press-and-hold (right-click) menu, and marked Off when it is off. Uploaded on 29 December 2026 for testing; not submitted when this was written. The Mac app of this build takes a whole processor while a hand of a player's own list is open: use build 16. |
| 1.3 (16) | `build-1.3-16` | Build 15 with that fault of the Mac app put right: swiping a hand in the list is on iPhone and iPad only, and a Mac has the same choices in the right-click menu. Uploaded on 29 December 2026 for testing; not submitted when this was written. |
| 1.3 (17) | `build-1.3-17` | Build 16, with the buttons, switches and highlights of every page and of the end-of-hand card in the colour of the theme chosen in Settings (green, blue, red or teal, each with a shade for light and for dark) and not always green. Uploaded on 29 December 2026 for testing; not submitted when this was written. |

Choose the newest build in each version page's *Build* box before submitting. The archives are
in Xcode's Organizer (*Window → Organizer*); keep them, because they hold the symbols needed to
read a crash report.

## 9. Test with TestFlight

- **Internal testing** (you, and up to 100 people on your team): available as soon as the build
  has processed. Install the TestFlight app on your iPhone, iPad and Mac and play the build that
  will ship. This is the first time the real, signed app runs on real devices, so play at least
  one hand of each rule set, check the sound, and check that a match is still there after you
  close and reopen the app.
- **External testing** (anyone with a link or an invitation, up to 10,000): the first build needs
  a short review by Apple. Use this to put the less common rule sets in front of people who play
  them.

## 10. Submit for review

1. On each platform's version page, under *Build*, choose the build you tested.
2. Check that every section has a tick: screenshots, description, keywords, URLs, age rating,
   pricing, App Privacy and review information.
3. *Add for Review*, then *Submit for Review*. Submit the iOS and macOS versions together.

Most reviews finish within a day or two. If the reviewer has a question or rejects the build, it
appears in the *App Review* section with their message; reply there, or fix the problem, upload a
new build with a higher build number, and resubmit. A first submission being sent back once is
common and is not a black mark.

## 11. Release

When the status is *Pending Developer Release*, look over the product page preview, then press
*Release This Version*. It reaches the App Store within a few hours.

Afterwards:

- On the website, replace the "Coming soon" button in `site/index.html` with the App Store link.
  Apple's "Download on the App Store" badge and its rules are at
  <https://developer.apple.com/app-store/marketing/guidelines/>.
- Tag the release in git: `git tag v1.0`.
- Watch the GitHub issues and the reviews in App Store Connect.

## 12. Later versions

- Raise the version (1.0 → 1.1) in both targets and put the build number back to 1, or keep
  counting upwards; either works as long as no version-and-build pair is used twice.
- In App Store Connect, press **+** beside the platform to add the new version, fill in *What's
  New*, upload, and submit as before.
- If a version changes what the app does with data (anything that uses the network), update the
  privacy manifests in `Apps/iOS` and `Apps/macOS`, the App Privacy answers, and the privacy
  policy in both `docs/privacy-policy.md` and `site/privacy.html`.
