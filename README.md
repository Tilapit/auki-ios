# Auki for iOS

[![Tests](https://github.com/Tilapit/auki-ios/actions/workflows/tests.yml/badge.svg)](https://github.com/Tilapit/auki-ios/actions/workflows/tests.yml)

The iOS app of [Auki](https://auki.vercel.app): the nearest open pharmacy, on a map and in a list, with whether it is open now and when it closes. SwiftUI and Apple's map, no third-party packages.

A job application project by Janne Lappi for Treat Health. Not a Treat product, and not affiliated with Treat Health.

<a href="docs/main-flow.mp4"><img src="docs/main-flow.gif" width="270" align="right" alt="The main flow: the first window's sky and street; the first view in Kamppi, Helsinki, with the nearest open pharmacy's card and its three buttons, and the others as one row under them; the list; the same card in full, in its own place; the next open pharmacy with its route on the map above it; then Riga through the place search, where a pull up shows the card's rows and what the country's pages say of a prescription from Finland"></a>

**The main flow in 39 seconds**, on the right as a GIF and in full as a video ([`docs/main-flow.mp4`](docs/main-flow.mp4), which GitHub offers as a download), recorded in the Simulator on 4 Dec 2026 at 10.12 Helsinki time, standing in Kamppi:
- the first window, its sky at that hour's sun; then the first view: the card of the nearest open pharmacy, two minutes away on foot, with its row of three buttons, and the others as one row under them;
- "Muut lähellä" pressed: the whole list; then the card pressed: that same card in full, in its own place, with the hours, the contacts and the rows under its buttons; then "Ei varastossa? Seuraava auki": the next one open takes its place, with its route on the map above it;
- then "Riika" typed into the place search. In Riga the nearest open pharmacy is eight minutes away; a press on the grabber shows its card's rows, the counter card in Latvian among them, and another what the country's pages say of a prescription from Finland.

Nothing in it is staged: real data, Apple's walking times, the real clock.

- **The web app:** <https://auki.vercel.app>, and its repository, [Tilapit/auki](https://github.com/Tilapit/auki). It is the larger half: the data pipeline, the spec (`PLAN.md`), the design log and the research are there.
- **This app** reads the same data as the web app, the tiles and `index.json` its nightly pipeline publishes, and works out open or closed from the same intervals. The cases both must agree on are copied here from the web's repository (`Shared/`).

## What it does

- **The first window**, on the web's sky: "Näytä apteekit lähelläni" / "Show pharmacies near me", and "Hae paikan nimellä" / "Search by place name". The sky follows the sun over the device's time zone (`Sky`): no position is asked for, and nothing is fetched. The drawing is the web's, point for point, the same in both themes.
- **Place search**, with MapKit's own search, when the name is submitted and never while it is typed: for when the position is refused or can't be had, or the user would rather name a place. What it finds leads to the same results, with the walking times from the place. Every location problem lands there, with a note under the field that says what it was.
  - A search always ends. The place and the pharmacies around it have 15 seconds together; after that the view says "Haku ei vastannut ajoissa" and offers "Yritä uudelleen", with the name still in the field.
  - Of several places of the name, a town of that name comes first: "Lissabon" is the capital of Portugal, not the place called Lissabon in Simo.
- **The results:** an Apple map with a lit cross for each pharmacy, a bar over it, and one sheet over its lower part. Everything but the map has the web's structure, order, wording and look:
  - **The bar** has the app's mark, says where the results are from (the searched place, the town the nearest pharmacies agree on in the app's language, or "Lähelläsi"), how many are open and at what time that was true, and holds the ways to another place and to new results.
  - **One pharmacy card.** The pharmacy that leads (the nearest open one, or the one that opens first) is the first thing in the sheet: name, street, the walking time large with the distance, the status, the line of old hours, then one row of equal buttons: "Reitti" (Apple's map app), "Soita", and "Lääkkeen saatavuus" where the country has a stock service. A press on it opens that same card in full in its own place, in the same sheet: the details take the list's place, and no second sheet lies over the first.
  - **"Muut lähellä · 19 apteekkia" lies right under the buttons**, at home and abroad. The card's rows ("Ei varastossa? Seuraava auki", "Näytä apteekissa") and "Resepti kotimaasta?" come after the buttons, and the row lies over them while the sheet stands at its card: a pull up shows them, and a press on it opens the list. What must be seen first is never under it: the next one open when the walk ends too late, the duty lookup, 112 where nothing is open.
  - **A pharmacy's details** stand in the sheet in two places: with the map and the pharmacy's marker above them, where a row or a marker opens them, and fully up, where the card does. Under the buttons are the web's rows in the web's order: hours, accessibility, phone, email with the doctor's line, website; then the next open one, the route in Google Maps, "Näytä apteekissa" abroad, the duty lookup, and the footnote. The close button brings the sheet back to where it stood, the list included; a pull down to the lowest place closes them, and so does a tap on bare map.
  - **A picked pharmacy stays picked.** Picked from a row, a marker or the card, its walking route is on the map at once, from the answer Apple already gave. When its details are closed, it keeps its marker's ring, its route and the results' card, under "Valitsemasi apteekki"; nothing goes back to the nearest by itself. One press does: "Palaa lähimpään auki olevaan", which names the pharmacy it leads to.
  - **The sheet rests under a whole section**, so the map has the larger part. A pull down leaves the card's head alone; a pull up goes to half the screen and then to the list. Its grabber is drawn by the app, so it is seen in both themes, and a press on it moves the sheet one place.
  - **The sheet is the system's own** (its places, its spring), with no gesture of the app's in the way: its edge stays under the finger and settles with the system's spring. The moment a finger lets go, the system says the sheet's new place, and the app draws nothing for it then (`SheetStand`): what depends on the place is drawn half a second later, when the sheet stands in it.
  - A finger on the map pans and pinches it wherever it lands, on a marker too: the markers take no touch. A tap on a marker's disc picks its pharmacy; the map reads the tap.
  - **Opening a pharmacy moves the sheet and nothing else.** The map stands still, unless the pharmacy would be under the sheet, under the bar or off the screen: then it pans just as far as it takes, at the same scale (or frames the pharmacy and the position anew when both don't fit).
- **The web's type and colours** (`WebType`, `Palette`): the system's typeface in the web's sizes, 13.6 to 42 points, and its weights, 650 and 750 among them through the typeface's own axis; its radii, its buttons, its inset groups, its icons as vectors and every colour, light and dark. The sizes grow with the text size.
- **Walking times** from Apple's own directions, as the web has them from openrouteservice: the nearest twenty are asked about at once, the list waits at most a second and a half, then it is shown once, by walking time, and never reordered. Without them in time it is by straight line and says so.
- **The walking route on the map**, as on the web: to the pharmacy picked, or with none picked to the nearest open one while a walk there still ends before it closes. It is drawn from the walking answer Apple already gave for that pharmacy, so it asks Apple for nothing more. A soft glow lies under its line, and a soft halo in the open green (amber when it closes soon) around the nearest open pharmacy's marker. The halo comes in once when the results appear; with Reduce Motion it is simply there. Nothing else on the map glows.
- **Ehditkö**, "will you make it": when the pharmacy that leads closes within the hour, the card shows when you would be there, when it closes and the minutes to spare; when the walk would end too late, it says so and offers the next one open.
- **In a pharmacy's details** the week's opening hours are grouped as the web groups them. And by the pharmacy's country, as on the web, with the web's words (`Shared/guidance.json`, `details`):
  - **"Lääkkeen saatavuus"**, in the row of buttons where the country has a stock service of its own the app may hand over to (Finland, Germany, Austria, Norway, Iceland). It opens a sheet that says whose service it is and who is missing from it. Where the service's address takes a name (Finland's and Germany's), there is a field for it. The name stays on the phone until the link is opened, and goes only into that link.
  - **"Päivystävä apteekki"**, where pharmacies take turns out of hours (twelve countries) and this one is not open by its hours (and in the results' card, where nothing nearby is open or three nearer ones are closed): why these hours may miss the one on duty, the country's official lookup, its phone number with the call's price, and the source with the day it was read.
  - **A doctor can email the prescription here**: under the pharmacy's email, with a button that copies the address and the research trip's result for that country. Only where the trip saw it work (eight countries), only for a prescription from another country than the pharmacy's, and only when OpenStreetMap has the address.
- **Old hours, said plainly:** where a pharmacy's hours were last checked more than a year ago, the card says so under the status, "Aukioloajat tarkistettu syyskuussa 2023. Varmista soittamalla.", with the call in the sentence while the pharmacy is open. The web's rule.
- **A prescription from another country**, as on the web: wherever the pharmacy that leads is in another country than the prescription, a section of the card, "Resepti kotimaasta?" / "Prescription from home?". At home the footer offers it: "Resepti toisesta maasta?".
  - The prescription's country is the device's region, shown in one control that changes it. Nobody is asked. A country picked there is kept on the phone, and it is never sent anywhere.
  - Two answers in one sentence each, the electronic and the paper prescription, as the official pages say them. Under them, the research trip's line for that country, with prescriptions from Finland, and behind "Lisätiedot ja lähteet" the conditions and every source with its date.
  - **"Näytä apteekissa"** opens the card to show at the counter. It fills the screen, in the pharmacy's language with English under it, and is light also in dark mode. It keeps the screen on while it is open, and says on its face when no native speaker has reviewed the translation ("Käännös tarkistamatta").
  - Every sentence of it is the web's: the app reads `Shared/guidance.json`, which the web writes from its country data.
- Finnish, Swedish and English, as the phone's language says: iOS picks the first of the phone's languages the app has, and Settings has the app's own language choice. The Swedish is the web's, word for word where the web has the line, and like the web's a draft until Janne has read it.

Not here yet: see "What is still left out" below.

## What is here

```
Auki.xcodeproj            one app target, two test targets, a shared scheme for each ("Auki", "AukiUITests")
Brand.xcconfig            the product's name and the app's identifier, in one place
Info.plist                the app's three languages; the rest of its Info.plist comes from build settings
Auki/
  App/                    the entry, the web's tokens (Palette, WebType), the clock, the few numbers
  Core/                   the tile contract and the time logic, pure:
                          Tiles, TileFile, Search, HoursStatus, Zone, Geo, Ehditko, Week, Walking, CheckedHours;
                          Sky, the first window's; TownNames, a town in the app's language; Handoff, the links a
                          pharmacy's card leads to; Guidance, the prescription banner's answers and the counter
                          card's lines, and Details, what a pharmacy's details show by its country, both read
                          from Shared/guidance.json
  Data/                   TileStore (the data host), Locator (the device's position, once),
                          AppleWalking (the walking times, from Apple), PlaceFinder (a place by its name)
  Model/                  SearchModel (the one flow), Listing (what leads at a given moment)
  Text/                   Texts (every string, Finnish, Swedish and English side by side), Format
  Views/                  the first window and the place search on the sky (DuskScene, Skyline), the results (map and
                          sheet), the one card (PharmacyCard) and its details (PharmacyDetails), the row of buttons and
                          the groups of rows (Actions), the medicine sheet, the problem view, the prescription banner
                          (CountryBanner), the counter card
  Resources/              the app's icon, the web's icons as vectors, the accent colour, the location question in Swedish and English
AukiTests/                the tests
AukiUITests/              a finger on the map, a pharmacy's details, the place search and the counter card, in the Simulator:
                          a scheme of its own, run on demand; and the gestures for measuring on a real iPhone
Shared/                   copied from the web app's repository: the test vectors, the product's name, and the
                          prescription guidance (guidance.json), which goes into the app
scripts/refresh-shared.sh copies them again
scripts/record-tour.sh    records the video of the main flow
scripts/tour-frames.py    goes through a recording frame by frame: dropped frames, holds
scripts/trace-gestures.sh measures the map and the sheet under a finger on a real iPhone (with hitches.py)
docs/                     the video, and the figures of the pull requests
DESIGN-LOG.md             the design decisions made here; the earlier ones are in the web app's
```

New files in `Auki/`, `AukiTests/` and `AukiUITests/` belong to their target without a change to the project file: all three are folders Xcode keeps in step with the disk. A new vector file is the exception: it is listed by name, in the group "Shared with the web". So is `Shared/guidance.json`, which is a resource of the app, not of the tests.

Comments in the code name files of the web app's repository: `PLAN.md` and its sections, `docs/tiles.md` (the tile contract), `lib/…`, `tests/vectors/`. Those are in [Tilapit/auki](https://github.com/Tilapit/auki).

## Shared with the web app

The web app and this one must agree on how a tile is read, which squares a search asks for, what is open at a given instant, how the week is grouped and when "ehditkö" says you make it. The web writes those cases from its own code into `tests/vectors/` (`npm run vectors`), and this app is tested against the same files: `Shared/vectors/` holds copies of them, and `Shared/brand.ts` a copy of the web's `lib/brand.ts`, the product's name. `Shared/guidance.json` is the web's `data/countries/guidance.json`, which `npm run guidance` writes from its `data/countries/`: what the prescription banner and the counter card say for every pair of countries, and under `details` what a pharmacy's sheet shows by its country (the stock services and their addresses, the duty lookups, the research trip's email results). The app reads it as it is. `Shared/README.md` names the web's commit they come from.

When the web's time or tile logic changes:

1. In the web app: change its code, run `npm run vectors` (and `npm run guidance` after a change to `data/countries/`), commit.
2. Here: `scripts/refresh-shared.sh` copies the files from the web's `main` on GitHub. `scripts/refresh-shared.sh <commit>` takes them from that commit, and `scripts/refresh-shared.sh ~/auki` from a checkout on this Mac as it is on disk, before it is committed.
3. Run the tests. Where they fail, make the Swift agree with the web, never the other way round.
4. A new vector file needs one more step, and the script warns about it: add it to the project, in the group "Shared with the web" and to the test target's resources, under an identifier no other object of `project.pbxproj` has.

## Run it in the Simulator

1. Open `Auki.xcodeproj` in Xcode.
2. Pick an iPhone simulator at the top of the window and press Run (⌘R).
3. Give the simulator a place: in the Simulator app, Features → Location → Custom Location…, for example 60.1689 and 24.9316 (Kamppi, Helsinki).
4. Press "Näytä apteekit lähelläni" and allow the location.

The first time a new simulator shows a map it draws a plain grid for a few minutes: the simulator is downloading Apple's map styles. The pharmacies are there at once.

## Tests

```
xcodebuild test -project Auki.xcodeproj -scheme Auki -destination 'platform=iOS Simulator,name=iPhone 17'
```

Another simulator works as well: `xcrun simctl list devices available` lists them. If no simulator runtime is installed (`xcrun simctl list runtimes` prints none): `xcodebuild -runFirstLaunch`, then `xcodebuild -downloadPlatform iOS`.

182 tests, in Swift Testing, and three more against Apple that run only on demand (below):

- **The shared vectors.** The project copies `Shared/vectors/*.json` into the test bundle as they are, so both apps are checked against the same bytes: `zone.json`, `tiles.json`, `status.json`, `search.json`, `tile-file.json`, `ehditko.json`, `week.json`, `guidance.json`, `medicine.json`. Distances to within 0.5 %, everything else exactly.
- **The prescription guidance, the same in both apps.** For 160 pairs of countries, the web's own answer (`guideFor`) is in `vectors/guidance.json`, and the app's answer from `Shared/guidance.json` in its bundle must equal it: both sentences in both languages, their statuses, notes and sources, the research trip's line, and the counter card's lines word for word. Nothing at home, outside the coverage or without a home country; a country the list doesn't have answers as one outside it. The device's region is the home country until one is picked; a region that is no country is none.
- **A pharmacy's details by its country, the same in both apps.** `vectors/medicine.json` has the web's own answers for fifteen typed names (umlauts, a slash, `&=?#%`, control characters, a no-break space, an emoji, a name over 80 characters, an empty one): the name as it goes into a link, and the address each of the five services opens for it. The app's must equal each, and every address is on the service's own host. A service that takes no name has none in its link; a country without a service offers nothing. The duty lookup shows only where pharmacies take turns and the pharmacy is not open. The doctor's email line shows only abroad, in the eight countries, with an address a link can carry: the web's own cases.
- **The week in a pharmacy's details**, as it is printed in Finnish and English: "Ma–pe 8.00–21.00", "To, su suljettu", "Every day open 24 hours". Each expected line is the one the web's own test expects for the same hours.
- **The links of the card**, with the web's own cases: the route link carries the pharmacy's position and nothing else, in Apple's map app and in Google's, a call dials the number without its spaces, an email link carries one address and nothing more, and what is not a web address is not shown as one.
- **The texts and the formats**: "klo 21", "klo 20.45", "1,1 km", the non-breaking spaces, "midnight". **In Swedish** (`SwedishTests`): the web's lines for the first window, the status, the card and the week ("Öppet till kl. 21", "Må–fr", "16 min till godo"), the web's forms ("kl. 20.45", "22.11", "juni 2024"), Finland's towns by their Swedish names, the guidance's Swedish from the shared file, and that iOS picks Swedish for a phone that asks for it first. The distances are compared with what the web's `lib/format.ts` prints for the same metres.
- **Old hours**, with the web's own cases: a check holds for exactly a year and the line shows from the day after, across a leap day too; no line without a date, with one that is no date, or with one after the day of the status; a line on every status read from hours and on none of the others; the day taken on the pharmacy's own calendar; the month in Finnish in the inessive for all twelve.
- **A picked pharmacy**: it takes the card only when it is another than the one that leads, open or closed, also when nothing is open; a pick the results no longer hold is no pick.
- **What leads the list** at a given moment: the nearest open one, the farther open one only while it is open, the one that opens first, nothing from data that is too old.
- **Walking times**, from a source the test answers, never Apple: answers that come in time order the list once; answers that come late are called off and leave the straight line, also from a source that never answers and can't be called off, as Apple's directions are; one answer that can't be read, or no walking route to any of them, leaves the straight line too; a walk is never shorter than the straight line at 5 km/h; a second search from about the same place asks for nothing. Ehditkö in the card: the timeline, too late, and the next one open, among the list or farther away.
- **The route and the halo**: the route goes to the picked pharmacy whatever its status, or with none picked to the nearest open one while a walk there ends in time; there is none without walking times, beyond 3 km, or to a pharmacy Apple gave no line to, and no other is drawn instead. The line is joined to the position and to the pharmacy. It comes in the walking answers, asks for nothing of its own, and is kept with them. The halo marks the nearest open one, and comes in once, as the web's keyframes.
- **Where the sheet stands**: what is drawn for a new place waits until the sheet has come to rest in it, once, for the last place it was sent to, and not at all where the app has moved the sheet itself meanwhile; coming down from the list, to half the screen or to the card, scrolls to the card, and down from fully up a pharmacy's details scroll to their top, and nothing else does.
- **A finger that drags a sheet**: a press after it has gone more than 10 points up or down is none, whichever comes first, the press or the lift, and also when it came back to where it landed; a finger that stays, the next one, and VoiceOver's press with no finger, press as ever.
- **When the map moves for a pharmacy**: not at all when it shows above the sheet; up, down or sideways by no more than it takes when it is under the sheet, under the bar or off the side; with the position kept in view when it moves; and framed anew when a pan can't hold both.
- **Where the sheet rests**: under "Muut lähellä", which lies under the last whole section that leaves half the screen a place of its own, else under the last that fits in 60 % of it; abroad over the card's rows and the prescription's section, and never over what must be seen first; under the card alone where both don't fit, and at 60 % when not even that does; a pharmacy's details under the hours and the contacts where they fit, else under the buttons; the head alone at its lowest place; a stop at half the screen too, where that is at least 60 points above the card's place; a press on the grabber one place up, and from the list down to the card; and the heights as the system counts them over a home indicator. The town in the bar: the one the nearest three agree on, in the app's language.
- **The card's rows**: the next open one after any pharmacy, with its line in both languages; an address with its town only where the bar doesn't name it; the duty lookup's place, by the doors nearby.
- **The sky**: for seven instants in five time zones the same colours, the same sun and the same lit windows as the web's `computeSky` gives; white text on its upper half keeps 4.5:1 every ten minutes of a midsummer and a midwinter day.
- **A tap on the map**: it picks the pharmacy whose disc it is on, 30 points across, or 48 for the picked one with its ring; beside the disc, in the halo or on bare map it picks nothing; 30 points from every marker it is on bare map; where discs overlap, the nearer middle, and of two as near the one drawn on top.
- **Place search**, with a finder the test answers, never Apple: a place found leads to the same results, with the walking times from it; a name not found stays and the view names it; no connection and a failed search each say so; nothing is asked for an empty name; "Takaisin" leads where the search was opened from; "Päivitä" looks around the same place again without looking its name up again. A search that doesn't answer is given up on time and says so, and the same name searched again leads to the results; the time covers the pharmacies around the place too, and what a search that was given up brings later goes nowhere; of two places of a name, the town of that name is taken.
- **A wait that ends on time** (`Deadline`): an answer in time is given; work that never returns and can't be called off is not waited for; an answer after the time is dropped; a caller that is called off stops waiting at once.
- **The store**, against a data host the test answers: a search asks for `index.json` and for squares, and the position is in no address.
- **The name**: `Brand.xcconfig` and the web's `lib/brand.ts` (`Shared/brand.ts`) name the product the same.
- **A tile that is wrong**: an index that points nowhere, minutes no window can hold, a position that is not one. Each is refused as a failed load, and none can crash the app.

### Against Apple, on demand

```
TEST_RUNNER_AUKI_NETWORK=1 xcodebuild test -project Auki.xcodeproj -scheme Auki -destination 'platform=iOS Simulator,name=iPhone 17' -only-testing:AukiTests/AppleNetworkTests
```

Three tests that ask Apple itself over the network, so they are skipped unless `AUKI_NETWORK` is set, and never run in CI. About two minutes: the searches are paced, one every second and a half, because Apple answers an app about fifty times a minute.
- **The capital of each of the 31 covered countries is found by the names a user would type**: in English, in Finnish and as the city calls itself, 62 names in all ("Stockholm", "Tukholma"; "Lisbon", "Lissabon", "Lisboa"; "Αθήνα"). Each must come back as a place within 30 km of the capital. The list of countries is held equal to the app's own.
- **Walking times that are called off on their way answer at once.** Apple's own request never does: that was why a place search could stand at "Haetaan paikkaa…" for good.

### In CI

`.github/workflows/tests.yml` runs the same tests on GitHub's hosted macOS runner (`macos-26`), on every push to `main` and every pull request: with the newest Xcode the runner has and an iPhone simulator of the newest iOS runtime it has. On 28 Nov 2026 that was Xcode 26.6 and an iPhone 17 Pro with iOS 26.5, where this Mac has Xcode 27.2; a run took under four minutes, most of it the build. The repository is public, so the minutes cost nothing. The touch tests below are not run there: they read the live data host.

### A finger on the sheet

What a unit test can't say is tried in the Simulator, with real touches (XCUITest), in a scheme of its own:

```
xcrun simctl privacy "iPhone 17" grant location io.github.tilapit.auki
xcodebuild test -project Auki.xcodeproj -scheme AukiUITests -destination 'platform=iOS Simulator,name=iPhone 17'
```

Thirty-nine tests, in about fifteen minutes. The app's clock is set to the coming weekday afternoon (`Afternoon`), so what is open, and how tall the card is, doesn't depend on the hour of the run.
- **The map** (`MapTouchTests`): a pinch with one finger on a marker zooms the map, together and apart, and opens nothing; so does a pinch with both fingers on markers; a pan that begins on a marker moves the map, in all four directions, and so does one that begins on the dot of the device's position; a tap on a marker's disc opens its pharmacy, and a tap 20 points from its middle, beside the disc, opens nothing; the marker with the halo measures no more than the others, and a tap in the halo opens nothing.
- **The first view** (`FirstViewTouchTests`): the app opens at the card, with the others as one row under it that says how many, the list out of view, the sheet's edge below the middle of the screen and the bar over the map; a press anywhere on the card, on the name or on how far it is, opens its pharmacy fully up; the card's row waits under "Muut lähellä", out of reach, and one place up it is in view; "Muut lähellä" opens the list and a press on the grabber brings the card back; a pull down leaves the head alone and a long pull up opens the list; a slow pull from the card stops at half the screen, with the card and its row in it, and one let go short of half the way there comes back; from half the sheet goes up to the list, and from a scrolled list it stops at half, or at its card, with the card in it; a quick pull goes on; a press on the grabber goes one place up at a time; at half the screen the map pans under a finger, and a pharmacy opens and closes over it with the map standing still.
- **A drag down from the list** (`SheetDragTouchTests`): from the grabber, beside it, the card and a row, with a finger that drags at once and one that rests 0.4 s first, the sheet comes down, the next drag works too, and nothing the finger began on is pressed; from a scrolled list the grabber's strip brings it down at once, and by the list itself the first drag scrolls back to the top and the next one brings the sheet down; a press after a drag is a press; a pharmacy's details dragged up and down by the medicine button don't press it.
- **A picked pharmacy** (`PickedPharmacyTouchTests`): its route is on the map as soon as its details are; with them pulled down its marker keeps its ring, the map keeps its route and the card is its own; "Palaa lähimpään auki olevaan" names the nearest and one press on it lets the pick go; closed with the button it stays picked too, a press on its card opens it again fully up, and another pick takes its place. The map says whose route it draws ("Kävelyreitti: Kampin apteekki", for VoiceOver), and the test reads that.
- **A pharmacy's details** (`PharmacySheetGestureTests`): a row and a marker open them in the list's place, in the one sheet, with the picked marker in view above them and one row of three equal buttons, the same as the card's; under the buttons are the web's rows in the web's order, and the next open one takes this one's place; from the list the sheet comes down with them and goes back to the list when they close; a pull down closes them and leaves the pharmacy picked, with its card's head in the sheet; a finger on their content moves the sheet before anything scrolls; another marker pressed while they are open changes the pharmacy; a pharmacy whose marker shows above them opens and closes with every other marker and the position where they were, from the app's own framing and after a pan, and a tap on bare map closes it; one whose marker would be under them moves the map straight up until it stands above them; a press on the grabber brings them down from fully up, and the close button closes them.
- **A pharmacy's details by its country** (`DetailsTouchTests`): in Kamppi the details offer "Lääkkeen saatavuus", read out with "apteekki.fi"; its sheet has a field, where "Burana" stays as typed; under the link it says the name goes straight to apteekki.fi and is neither sent to this app's server nor saved; the steps name the pharmacy; closed and opened again, the field is empty. In Berlin at four in the night, a closed pharmacy's details have "Hae päivystävä apteekki" with aponet.de, why, and the number to call, and the stock service there is ihreapotheken.de. The service's link and the calls are not pressed.
- **The place search**: "Kamppi" typed and submitted leads to its results, which say they are from Kamppi, and from them the search opens and "Takaisin" returns. After a search that didn't answer in time, the note says so with the name still in the field, and "Yritä uudelleen" leads to that name's results.
- **The counter card**: with the device's region in the United States, the banner says "Muu maa" without asking and offers no card in Finland; Austria picked in its one control changes the answer and brings "Näytä apteekissa", whose card covers the screen with English under the lines, keeps the screen on and closes; the pick is still there after a new launch.

The map's tests put fingers where they want them, two at once: XCUITest's own pinch works around the middle of an element, and the map's middle is under the sheet. They are made with the classes XCUITest's own gestures are made of (`Touch`, in `AukiUITests/MapScreen.swift`), which are not public. Both fingers land at the same moment: made this way, a second finger that lands later zooms no map at all, not even a bare one, so that says nothing about the app.

They are not part of the command above, and not for every change: the app under test is the real one, standing in Kamppi with a prescription from Finland (`-home FI`, so that no banner stands between the card and the list whatever the simulator's region), so they need the network and read whatever the data host holds that day. Run them after a change to the sheet, the map, the place search or the banner. They press nothing that leaves the app: not the route, not the call. The place search asks Apple's search for one name.

### On a real iPhone

How the map and the sheet feel can only be measured on a phone. With an iPhone connected by cable and unlocked, and the signing team in `Local.xcconfig` (below):

```
scripts/trace-gestures.sh probe      a pan from every point of a grid over the map and pinches on and off the markers: which touches did nothing
scripts/trace-gestures.sh hitches    pans, pinches, sheet drags and a pharmacy opened and closed, under XCTest's own hitch metric
scripts/trace-gestures.sh before     the same gestures while xcrun xctrace records (Animation Hitches with the Time Profiler); hitches.py reads the hitches, gesture by gesture
```

The build is the release one, and the phone stands where it is, with the real data. What the recorder can and can't say (measured 30 Nov 2026, iPhone 15, iOS 26.6):
- It finds the app on the phone neither by name nor by process id, so it records every process, and the hitches are read for the app alone.
- Under it, the app's main thread twice stood still for about seven seconds in the middle of the pinches, with no work on it and none in the render server. Without the recorder the same pinches each took the same 2.3 s. So the recording says nothing reliable about pinches.
- XCTest's hitch metric, which runs without the recorder, is no evidence either way. It has read 0 in every run logged on this phone: all eleven measurements of 30 Nov and 1 Dec 2026, of pans, pinches, sheet drags and a pharmacy opened and closed, in builds before and after each day's changes. One of the eleven was a deliberate stall, a build whose main thread stood still for 100 ms every half second, opening and closing a pharmacy. The recorder found hitches in openings and closings like those: 32 and 29 in twenty of each, in the two builds of 1 Dec. Whether the metric would show a stall of another kind was not tried.
- The SwiftUI template records no SwiftUI updates this way, nor when the recorder launches the app itself.
- In the Simulator the hitch metric gives nothing: the tests pass and no value is recorded (iOS 27.2, 1 Dec 2026). What was measured there instead: the frames of a screen recording, the app's CPU time, and how often each view's body runs.

## On your own iPhone, with a free Apple ID

The labels are those of recent Xcode and iOS versions. If one has moved, the search field of Settings finds it.

1. **Your Apple ID in Xcode.** Xcode → Settings… → Accounts → the plus → Apple Account. Sign in. A free account gives you a "Personal Team".
2. **Connect the iPhone** with a cable, unlock it, and answer "Trust" to "Trust This Computer?".
3. **Developer Mode on the iPhone.** Settings → Privacy & Security → Developer Mode → on. The phone restarts and asks once more. (The switch appears after the phone has been connected to Xcode once.)
4. **Open `Auki.xcodeproj`.** In the left column click the project (the top row), then the target "Auki", then the tab "Signing & Capabilities".
5. **Team:** choose your name with "(Personal Team)". Leave "Automatically manage signing" on.
   - If Xcode says the bundle identifier can't be registered, somebody has it already: change the first part of `APP_BUNDLE_ID` in `Brand.xcconfig` to something of your own and try again.
6. **Choose your iPhone** as the run destination at the top of the window, and press Run (⌘R). macOS may ask for your login password so that Xcode can use the signing key: "Always Allow".
7. **The first launch is refused**, "Untrusted Developer". On the iPhone: Settings → General → VPN & Device Management → your Apple ID under "Developer App" → Trust. Press Run again.
8. In the app, press "Näytä apteekit lähelläni" and allow the location.

Two things to know:

- **Seven days.** An app signed with a free Apple ID stops opening after a week. Run it again from Xcode and it has another week.
- **Keep git clean.** Step 5 writes `DEVELOPMENT_TEAM = …` into `Auki.xcodeproj/project.pbxproj`. Either leave that line uncommitted, or move it: put `DEVELOPMENT_TEAM = ` and the ten characters into a new file `Local.xcconfig` next to `Brand.xcconfig` (git ignores it; `Brand.xcconfig` includes it), then `git checkout Auki.xcodeproj/project.pbxproj`.

## Screenshots

Debug builds take launch arguments, so a state can be looked at without tapping through to it. None of them is in a release build (`Auki/App/AppClock.swift`).

```
xcrun simctl boot "iPhone 17"
xcrun simctl install "iPhone 17" <the built Auki.app>
xcrun simctl privacy "iPhone 17" grant location io.github.tilapit.auki
xcrun simctl location "iPhone 17" set 60.1689,24.9316
xcrun simctl ui "iPhone 17" appearance dark
xcrun simctl launch "iPhone 17" io.github.tilapit.auki -autostart -now 1795632060 -detent card
xcrun simctl io "iPhone 17" screenshot shot.png
```

- `-autostart`: the search starts as if the button had been pressed.
- `-now <epoch seconds>`: the app's clock starts from that moment. The tiles hold eight days of hours, so an evening or a night of the same week can be looked at in the afternoon.
- `-detent peek|card|half|list`: where the results' sheet starts: at the card's head, at the card (as without the argument), at half the screen, or at the list. `-select <n>`: the nth pharmacy is picked, counting from 0, and its details open. `-detail large`: they start fully up. `-details closed`: the pick is shown as it is with its details closed. `-medicine open`: the medicine sheet opens by itself, where the pharmacy's country has a stock service (`xcrun simctl location "iPhone 17" set 52.52,13.405` stands in Berlin, where a closed pharmacy also shows the duty lookup).
- `-problem denied|unavailable|timeout|offline|failed|none|notCovered`: that view.
- `-walking off`: Apple is asked nothing, as when its walking times don't come in time: the list is by straight line.
- `-walkingwait 0.05`: the list waits that long for Apple's walking times, where it is a second and a half: they never come in time, as on a slow connection.
- `-place Kamppi`: the place search opens and looks the name up, as if it had been typed and submitted; `-place ""` only opens it. `-place Stockholm -lookup timeout` looks nothing up and shows what the view says when the search didn't answer in time. `-problem denied` shows the place search with its note, as the flow does.
- `-home DE`: the prescription is from that country, as if it had been picked in the banner (`XX` for another country; `-home ""` forgets the pick). `-banner open`: the banner's details and sources open and in view. `-counter ePrescription|paper|doctorSends`: the counter card opens by itself on that format. With `xcrun simctl location "iPhone 17" set 59.4372,24.7454` the app stands in Tallinn: `-home FI` there shows the banner and an Estonian card that says its translation is unreviewed.
- `-AppleLanguages "(en)"`: English, for the app's own texts; `"(sv)"` for Swedish. The system's location question follows the simulator's language, not this argument.
- `xcrun simctl privacy "iPhone 17" reset location io.github.tilapit.auki` brings the location question back. It stays on screen until it is answered by hand or the simulator is restarted.

**The video** at the top of this file: `scripts/record-tour.sh` records the Simulator's screen while the UI test `MainFlowTour` goes through the main flow at a reading pace, cuts the recording to the tour and makes it small (`docs/main-flow.mp4`, and `docs/main-flow.gif` for this page; needs ffmpeg). The tour is skipped in every other run of the touch tests. What it shows depends on the hour.
- **The GIF is 20 frames a second**, each frame 50 ms, with one palette read from the whole of it. That rate is the one a browser shows evenly: a GIF counts time in hundredths of a second, and 5 of them are three refreshes of a 60 Hz screen and six of a 120 Hz one. It was ten a second before, where a sheet's half second on its way is five pictures: that, and not the recording, was the stutter.
- **`scripts/tour-frames.py` goes through a recording frame by frame**, and the script runs it on every take: the recorder writes a frame when the screen changes, 60 to 110 a second in a movement, and a sixtieth of a second without one inside a movement is a dropped frame. `KEEP=build/tour scripts/record-tour.sh` keeps the recording as it came, and `FROM=build/tour` makes the two files from it again. Record with nothing else at work on the Mac.

Don't open Apple's own Maps app in the same simulator: its permission questions then stand on top of every screenshot until the simulator is erased.

## What the phone sends

- **To the data host** (`Config.tilesOrigin`): `GET /tiles/v1/index.json` and `GET /tiles/v1/10/{x}/{y}.json`. A request names a square of 20 to 30 km, never a position. The position is only compared, on the phone, with the pharmacies of the squares it has loaded. No cookies, nothing stored on disk.
- **To Apple**, by MapKit, and to nobody else:
  - the part of the map that is on screen, as any app with an Apple map sends it;
  - **the walking times**: for each of the nearest twenty pharmacies, a request for the walking route (`MKDirections`, `calculate`) from the position, rounded to about a metre, to the pharmacy's position. The answer gives the time, the distance and the line the map draws as the route. This is the one request that carries the position. The answers are kept in memory for ten minutes, so a search again within 30 m sends nothing. From a searched place, the position is the place's.
  - **a place's name**, as typed, when "Hae" is pressed (`MKLocalSearch`): nothing else with it, and not the device's position.
- **Nothing for the prescription banner and the counter card.** Their texts are in the app (`Shared/guidance.json`). The prescription's country, the device's region or the one picked, is kept on the phone and goes nowhere.
- Apple is the app's one third party, as the map tile host and openrouteservice are the web app's. There is no server of ours: nothing goes to the web app's server, and there are no analytics.

What leaves the app only when a button of a pharmacy's card or details is pressed:

- **The route**: `https://maps.apple.com/?daddr=<the pharmacy's latitude>,<its longitude>&dirflg=w`, the same link the web app makes. It carries the pharmacy's position and nothing about the user: Apple Maps uses its own location for the start. Beyond 3 km the link names no way of travel. "Reitti Google Mapsissa" is the same in Google's: `https://www.google.com/maps/dir/?api=1&destination=<latitude>,<longitude>&travelmode=walking`.
- **The call**: `tel:` and the number as OpenStreetMap has it.
- **The pharmacy's own email and website**, and OpenStreetMap's note form opened at the pharmacy ("Korjaa OpenStreetMapissa"), each as a link the system opens.
- **The country's stock service**, from "Lääkkeen saatavuus": a link to the service the button names (`apteekki.fi`, `ihreapotheken.de`, `apothekerkammer.at`, `apotek.no`, `island.is`). Finland's and Germany's carry the medicine's name as it was typed, in the address: `https://www.apteekki.fi/laakehaku.html?ehto=<the name>`. The name is typed on the phone, lives in the sheet's memory until the sheet closes, and goes nowhere else: not to the data host, not into a log, not onto disk. The keyboard doesn't correct or capitalise it. Nothing about the pharmacy or the position is in the link.
- **The duty lookup and its number**: a link to the country's official page (`aponet.de` and the like) and a `tel:` link. Neither carries anything.
- **"Kopioi"** under a pharmacy's email writes the address to the clipboard, and nothing else.

## What is still left out

Visitors' reports of a pharmacy, and the list's filters by them: they need the web's server, and this app has none. The web's card for pharmacies whose hours aren't known, and its fold of the closed ones at night ("Kiinni nyt"). The language switch: iOS has its own, in Settings. iPhone only, upright only: an iPad runs it as an iPhone app. Also not here yet: the notice near the edge of the coverage, offline use, and a refresh that follows a walk (the blue dot follows it; the list is refreshed with the button).

The web shows the first ten of the list and the iOS app all twenty: with walking times, the rows past the tenth are in walking order among the twenty, and a pharmacy just beyond them by straight line could be nearer on foot.

## History

Built from 25 Nov 2026 in the web app's repository, under `ios/`, and moved here with its history on 28 Nov 2026 (`git subtree split --prefix=ios`): the first ten commits are those. The web app's pull requests of that time describe each step, with screenshots from the Simulator.
