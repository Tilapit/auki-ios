# Design log of the iOS app

The design decisions made while building the iOS app, from 28 Nov 2026 on, when it moved to a repository of its own. The ones before that are in the web app's [`DESIGN-LOG.md`](https://github.com/Tilapit/auki/blob/main/DESIGN-LOG.md), under "iOS". "Provisional" means waiting for Janne.

## 2026-11-28: Walking times from Apple, all twenty or none (provisional in one part)
- Where: `Auki/Core/Walking.swift`, `Auki/Data/AppleWalking.swift`, `Auki/Model/SearchModel.swift`
- Change: New, by Janne's brief of 28 Nov 2026: Apple's walking directions (`MKDirections`, walking) for the nearest pharmacies by straight line, as many as the web asks about (twenty), with the web's rule: wait at most 1.5 s, otherwise straight line and say so, never reorder.
  - The web asks openrouteservice once for all twenty, through its own server. Apple takes one pharmacy per request, so the app sends twenty estimates (`calculateETA`) at once.
  - The list waits for all twenty. If one has not come within 1.5 s, or can't be read, the whole list is by straight line and says so. A pharmacy Apple has no walking route to (`directionsNotFound`) counts as the web's null: it comes after those that have one.
  - The rest is the web's `lib/walking.ts` as it is: the position rounded to about a metre, a walk never shorter than the straight line at 5 km/h, minutes rounded up, the order by time, then distance, then straight line.
- Why all or none: a list ordered by some of the answers would put a pharmacy whose answer is late below one whose answer came, for no reason anyone could see.
- Measured in the Simulator, standing in Kamppi, 28 Nov 2026 between 20.12 and 20.17: 20 of 20 walks in 430, 331, 250, 287 and 259 ms. Three searches within about 40 s: 20, 20, then 10 of 20 after 149 ms, the other ten refused at once with MapKit's error 4 ("Reittiohjeita ei saatavilla"). That is fifty in all, which fits a limit of about fifty a minute per app; the list of the third was by straight line, as the rule says.
- Provisional: **an answer is kept in memory for ten minutes and used again for a search within 30 m.** So "Päivitä" pressed where one stands asks Apple for nothing, and two refreshes in a minute don't use up the app's share. The web keeps its walking times until a walk of 300 m, so the minutes shown are never more out of date than the web's. Nothing is written to disk.

## 2026-11-28: The minutes lead, the distance on foot under them
- Where: `Auki/Views/ResultsSheet.swift` (the card and the rows), `Auki/Views/PharmacySheet.swift`, the markers' VoiceOver names; `Texts.travel`
- Change: The web's `lib/travel.ts`. With walking times the card and a pharmacy's sheet show "9 min" large and "660 m kävellen" under it, and a row "2 min" with "90 m" under it. Without them, as before: "1,1 km" and "linnuntietä". The list's heading says "Kävelymatkan mukaan" or "Linnuntietä", and the footer "Etäisyydet ovat kävelyreittejä." or "Etäisyydet ovat linnuntietä.".
  - The farther open pharmacy has no walking time, on the web or here: it keeps its straight line, labelled as such.
  - VoiceOver reads the unit in full words: "9 minuuttia kävellen, 660 m".

## 2026-11-28: Ehditkö in the card, as the web's (provisional)
- Where: `LeadCard` and `EhditkoTimeline` in `Auki/Views/ResultsSheet.swift`, `Auki/Model/Listing.swift`
- Change: The web's `NearestOpenCard`, in the system's own parts.
  - **Closing within the hour:** the status line gives way to a line from "Perillä 23.54" to "Sulkeutuu 24.00", with "6 min pelivaraa" under it; in the soon colour when the slack is tight (under five minutes, or a fifth of the walk).
  - **The walk would end at closing time or after it:** "Et ehdi ennen sulkemista" and "Sulkeutuu klo 24, olisit perillä 0.02.", a call (it can ask them to wait), and under a line "Seuraava auki": the next open one a walk still reaches in time, from the list or farther away, with its route and call.
  - **The search** looks farther when nothing nearby is worth the walk, closed or closed by the time a walk there ends, as the web's `noneShownOpen` does; and never offers one of the list's own pharmacies as the farther one.
  - **iOS's own:** in the too-late card "Näytä tiedot" stands next to "Soita". On the web the card's name is a button that opens the pharmacy; here the card's head is not, and without the route button there was no way from the card to the pharmacy's hours.
- Status: provisional, waiting for Janne: a new state in a main view, ported from the web, with the one addition above.

## 2026-11-28: Place search with MapKit's own search (provisional)
- Where: `Auki/Views/PlaceSearchView.swift`, `Auki/Data/PlaceFinder.swift`, `Auki/Model/SearchModel.swift`; the first window, the results' header, the problem view
- Change: New, by Janne's brief of 28 Nov 2026: place search for when location is denied or unavailable, or the user prefers it, with `MKLocalSearch`, run when submitted, not while typing, and the same results view afterwards. Laid out as the web's `PlaceSearch`, in the system's own parts:
  - **The first window** has a second button under the first, outlined: "Hae paikan nimellä".
  - **The view**: "Takaisin", the heading "Hae paikan nimellä", a field ("Esim. Kamppi tai Riika") and "Hae". Opened by choice, the keyboard is up. The web's texts throughout.
  - **Every location problem lands there** (refused, not found, too slow), as on the web: a note with the problem's heading above the search, and "Avaa Asetukset" or "Yritä uudelleen" in it. Before, each had a view of its own with "Yritä uudelleen" only.
  - **A name not found** stays in the field, and a note says which name was looked for; no connection and a failed search each say so.
  - **The results** from a place say so under the heading ("Riika. Päivitetty klo 20.26."), mark the place on the map with Apple's own pin and its name, and measure every distance and walk from it. "Päivitä" looks around the same place again. A magnifier next to it, "Hae toinen paikka", opens the search from the results; "Takaisin" returns to them.
  - **The problem view** (no connection, the service, nothing within 50 km, not covered) has "Hae paikan nimellä" under "Yritä uudelleen", or "Hae toinen paikka" after a searched place.
- What Apple finds: an address or a place people name (`resultTypes` address and point of interest), the first of what it gives. The name shown is Apple's, with the town after it when the name doesn't already say it.
- Measured in the Simulator: the place in 274 to 312 ms, the results on screen 0.8 to 0.9 s after "Hae", walking times included. Once, the first search after the app was installed took more than ten seconds.
- Status: provisional, waiting for Janne: a new view, and a change to where the location problems go. The first window's second button and the magnifier in the results' header are new controls in main views.

## 2026-11-28: Old hours, said plainly, as the web says them (provisional, as on the web)
- Where: `Auki/Core/CheckedHours.swift`, `CheckedLine` in `Auki/Views/CrossGlyph.swift`, the card in `ResultsSheet.swift`, `PharmacySheet.swift`
- Change: The web's line of the same evening (its pull request #47, at c9346f4, not merged when this was written), by Janne's brief for the iOS night: "with the same rule". Where a pharmacy's hours were last checked more than a year ago, one line under the status: "Aukioloajat tarkistettu syyskuussa 2023. Varmista soittamalla." / "Hours last checked in September 2023. Call to make sure.", the second sentence a call where there is a number.
  - **The rule** is the web's `checkedLongAgo`, and its tests are the web's cases: a real check date, more than a year before the pharmacy's own date at the moment of the status (exactly a year still holds), and a status read from hours. No date, a date that is no date, missing, unreadable or uncertain hours, and data older than seven days: no line.
  - **Placement** as on the web: in the card under the status line, or under the timeline or the late warning's sentence where those carry the status, for the pharmacy the card is about; not for "Seuraava auki", nor for the small "Avautuu ensimmäisenä" under a farther open one; in a pharmacy's sheet under the status; never in the list's rows.
  - **Tone** as on the web: the meta colour, the subheadline size, no icon; the link in the action colour.
  - **iOS's own:** in the sheet the line takes the whole width under the status and the distance, instead of standing beside the distance in a narrow column of three lines.
- Seen on the real data at Kamppi: Yliopiston apteekki, the pharmacy that leads there, was last checked on 13 Sep 2023, and shows the line.
- Status: the web's provisional parts are provisional here too, and follow its review: uncertain hours without a line, the placement, the tone, the call in the line, the English wording.

## 2026-11-28: The walking route on the map, and its glow (provisional, as on the web)
- Where: `Auki/Model/RouteLine.swift`, `Auki/Data/AppleWalking.swift` and `Walk.path`, `Auki/Views/ResultsView.swift` (`RouteStroke`, `HaloMotion`, `Halo`, the markers)
- Change: by Janne's brief of 28 Nov 2026, the same evening as the web's: the walking route and the nearest open pharmacy glow. The values are the web's, from its branch `glow` of that evening.
  - **The route is drawn now.** To the picked pharmacy, whatever its status; with none picked, to the nearest open one when a walk there ends before it closes. Only with walking times and within 3 km in a straight line: the web's `routeTo`. The line is joined to the position and to the pharmacy, as the web's `routeLine`.
  - **From the answer the app already has.** The twenty walking requests now ask for the route (`calculate`) where they asked for an estimate (`calculateETA`). The same twenty requests, with the same position and destinations; the answer now carries the line. So drawing the route, or picking another pharmacy, asks Apple for nothing more.
  - **The glow under the line**, by day: the route's cobalt, 28 pt with an 18 pt blur at 0.34, under the white casing and the line. In the dark: sky blue, 30 pt with a 20 pt blur at 0.42, under the web's 14 pt glow and the line. Apple's map can't blur a line, so the glow is six (by day) or nine (in the dark) faint strokes, each narrower than the one before, which add up to the web's strength at every distance from the line. It never moves.
  - **The halo**: 88 pt, the web's `radial-gradient(closest-side, inner 30 %, outer 62 %, transparent)`. The lit green, 0.6 and 0.26 (0.24 in the dark). The amber of the sign when the pharmacy closes soon, 0.7 and 0.3 (0.55 and 0.22 in the dark): a green halo would say open where the sign says soon. It lies behind its own marker. As an annotation of its own, MapKit sometimes laid it over the marker: annotations at one coordinate have no set order.
  - **Motion**: only the halo, once, when the results first appear. It lasts 1.4 s from 0.18 s: from nothing at 70 % to full strength at 118 % at 40 % of the way, then to its size, on `cubic-bezier(0.33, 0, 0.25, 1)`. Not again for "Päivitä", a pan or a new minute. With Reduce Motion it is there at full strength from the start.
  - **Nothing else on the map glows.** In the dark the open markers lose their own mint glow, as the web's do. The lit cross in the card and the list keeps its glow: that is not the map.
- Measured in the Simulator, standing in Kamppi, 28 Nov 2026 from 22.01 to 22.27:
  - Once, the route and the estimate were both asked for each of the twenty. Distance and time were the same for all twenty, to the metre and the second. The lines had 5 to 73 points.
  - With routes, 20 of 20 came in 272 to 497 ms in 17 searches launched by hand. With estimates the earlier measurement was 250 to 475 ms.
  - During the touch tests, which launch the app every 12 s or so, 20 of 20 came in 556 to 778 ms. Apple's limit cut in there as it did with estimates (10 of 20, then none), and the list went by straight line as it should.
- Status: provisional, as the web's: new marks on the main view, and the dark theme's marker glow taken away. The values follow the web's if they change there.

## 2026-11-28: Open question: twenty rows or ten
- The web shows the first ten of the twenty it asks walking times for: "routing 20 to show 10" lets a pharmacy across a river or a railway drop to where it belongs. The iOS app has listed all twenty since I1, and still does. With walking times the rows past the tenth are in walking order among the twenty, and a pharmacy just beyond them by straight line could be nearer on foot. Cutting the list to ten is a one-line change; it also takes ten markers off the map, which shows only the pharmacies found.

## 2026-11-29: A prescription from another country: "Resepti kotimaasta?" and the counter card, as on the web
- Where: `Auki/Core/Guidance.swift`, `Auki/Views/CountryBanner.swift` (with `CounterRow`), `Auki/Views/CounterCard.swift`, `ResultsSheet.swift`, `Shared/guidance.json`
- Change: by Janne's brief of 29 Nov 2026. The web's banner and counter card (`components/CountryBanner.tsx`, `CounterCard.tsx`), with the web's texts.
  - **One source.** Everything the two show comes from the web's `data/countries/`, through one JSON file its `npm run guidance` writes (Tilapit/auki #55). It holds the answers of all 992 pairs as the web shows them, the sources with their dates, the research trip's line per country, and the card's lines by language with their `reviewed` flags. The app builds no sentence about a pair. It only puts the card's lines together as the web's `phrases.ts` does, with the country names the web's `Intl.DisplayNames` gave. Apple's names for the same countries can differ, so they are not used.
  - **The same answer in both apps**: `vectors/guidance.json` has the web's `guideFor` for 160 pairs, and a test holds the app's equal to it. On the web, a test reads all 992 pairs back from the file and holds them equal to `guideFor`.
  - **The home country** is the device's region (`Locale.current.region`), and nobody is asked. A region the list doesn't have is "Muu maa", which is what the web's `guideFor` makes of any code it doesn't know. The one control is a menu in the banner, with the list in the reader's own order as the web exports it. A pick is kept in `UserDefaults`, as the web keeps it in local storage, and is never sent.
  - **Where**: the banner is a section of the results under the card, wherever the pharmacy the card leads with is in a covered country other than the prescription's, as on the web. "Näytä apteekissa" is a row under the card, only where the pair has a card. Nothing is shown at home. The web's footer link that shows the banner at home too is not here.
  - **The card** fills the screen (`fullScreenCover`), with the pharmacy's language large and English under it, and stays light in dark mode, the status bar too. While it is open, `isIdleTimerDisabled` keeps the screen on. The card says so only when that is set, as the web's says it only when the browser gave the lock. "Käännös tarkistamatta" is a badge at the top, before the lines; the web has it at the foot of the card. The formats switch is a segmented control, shown where the pair has more than one.
- Status: the web's own decisions are the web's. Provisional here: the badge at the top, the menu as the control, and no way to the banner at home.

## 2026-11-30: A finger on a marker is the map's; a tap on its disc picks it
- Where: `PharmacyMap` and `MapMarker` in `Auki/Views/ResultsView.swift`, `Auki/Model/MarkerPick.swift`; `AukiUITests/MapTouchTests.swift`, `MapGestureRun.swift`, `scripts/trace-gestures.sh`
- Why: on Janne's iPhone the map often ignored a touch, pinch-zoom most of all. Measured there on 30 Nov 2026 (iPhone 15, iOS 26.6, release build, standing in Kamppi) before anything was changed:
  - **Each marker was a button, and a button keeps the touch that begins on it.** A pinch with one finger on a marker's disc pressed the marker, and its pharmacy's sheet opened: all nine that were tried. Eight of them left the map as it was.
  - **The marker with the halo measured 88 points, not 44**: the halo behind it was part of its button's frame. The others took a press up to 22 points from their middle, 7 points outside the disc.
  - Nothing else lay over the map: the sheet lets touches through up to half the screen, as set, and a pan or a pinch on bare map worked at every point of a grid over it.
  - **No lag was found that a measurement shows.** With no recorder attached, XCTest's hitch metric counted no hitch in twelve pans, ten pinches and nine sheet drags. Under `xctrace` (Animation Hitches with the Time Profiler) the pans had eleven hitches of one frame and none longer; the sheet had three longer ones while dragged down and back (50, 33 and 33 ms). The main thread was busy 7 % of the time in the pans, nearly all of it the map's own drawing, and 12 % in the sheet drags, most of it the sheet laying its content out as it moves; none of it was the app's own code.
  - What the recorder could not say: under it the app twice stood still for about seven seconds in the middle of the pinches, with no work on its main thread or in the render server, and without the recorder the same pinches each took the same 2.3 s, so that is the recorder's own. The SwiftUI template recorded no SwiftUI updates on the phone, and after it the recorder's service on the phone was gone for the evening: there is no recording from after the change.
- Change: the markers take no touch (`allowsHitTesting(false)`), so a pan or a pinch that begins on one is the map's, as anywhere else. A tap is read by the map (`MapReader`, `onTapGesture`): it picks the pharmacy whose disc it is on, the nearest middle where discs overlap (`MarkerPick`). The halo is behind the marker and no part of what VoiceOver or a test measures. To VoiceOver a marker is still a button with its name, and activating it picks the pharmacy. Nothing looks different: the screenshots before and after are the same to the pixel but for the clock.
  - **A tap now has to be on the disc**, 30 points across (48 for the picked one with its ring), by Janne's word of 30 Nov: "within its visible size". Before, 44 points counted. `MarkerPick.radius` is the one number.
  - The attribution over the map takes no touch either, and VoiceOver no longer reads it as "Kartta".
- After, on the same iPhone: every pinch with a finger on a marker zoomed the map and none opened a sheet; pans that begin on a marker moved it in all four directions; the hitch metric counted none, as before.
- Status: decided by Janne's brief. Open: whether a tap just beside a 30-point disc should count.

## 2026-11-30: The first view, as the web's: the card leads, the others are one row (provisional in parts)
- Where: `Auki/Views/ResultsSheet.swift` (`LeadCard`, `OthersRow`, `SheetGrabber`), `Auki/Views/ResultsView.swift` (`ResultsBar`, the sheet's places), `Auki/Model/SheetFold.swift`
- Change: by Janne's brief of 30 Nov 2026, the web's first view (its pull request #49) in the system's own parts.
  - **The card leads.** The sheet began with a heading of two lines, "14 apteekkia auki juuri nyt", and two round buttons; the card came under them, and the list right after it. Now the card is the first thing in the sheet.
  - **One press opens it in full.** A press anywhere on the card that is not one of its own buttons opens the pharmacy's details fully up, the card darkens a little under the finger, and a chevron after the walking time says it opens. "Reitti" still opens the pharmacy at half the screen, with the map and the route above it, and "Soita" calls: the card has those two already, so what a press adds is everything else. The web's reasoning, and its call.
  - **The others are one row**, "Muut lähellä" with "19 apteekkia" and a chevron beside it, under a hairline. A press opens the list, where the same row is the list's heading and says how the list is ordered.
  - **The sheet rests under a whole section** (`SheetFold`): as much of the card, the counter card's row and the prescription banner as fits in 60 % of the screen with "Muut lähellä" under it; otherwise under the last whole one that fits, and the row is a pull up away. The web's rule. At home in Kamppi on an iPhone 15 the sheet's edge moved from 404 to 546 points of 852: the map shows 142 points more.
  - **Three places**, as before: the card's head with its status (the lowest, about 100 points where it was 168), the card, the list. Half the screen is no longer one of them.
  - **The grabber is drawn by the app**: 40 by 5 points in the web's colour, about 3:1 against the sheet in both themes; the system's own is about 1.3:1 by day. A press moves the sheet one place up, or down from the list, and VoiceOver reads what it does ("Näytä lisää", "Näytä vähemmän"). A pharmacy's sheet has the same one.
- iOS's own, provisional:
  - **A bar over the map** holds what the sheet's heading held, as the web's does: the place ("Helsinki", a searched place's name, or "Lähelläsi"), "14 auki klo 18.01", the way to another place (the bar's left side, with a magnifier) and "Päivitä". The map's own location button and the attribution moved down by its height. Without it the card could not lead, and the sheet could not start lower.
  - **A pull up from the card opens the list**, as a sheet does. On the web it opens the pharmacy's details; here that is the press.
  - **The list is under the row all the time**, so a pull up shows it at once; at the card's place the sheet ends 12 points under the row.
- Status: provisional, waiting for Janne: a main view rearranged, with a new bar on the map.

## 2026-11-30: A picked pharmacy stays picked (provisional in parts)
- Where: `Auki/Views/ResultsView.swift` (`detailsShown`, `backToNearest`), `Auki/Views/ResultsSheet.swift` (the picked card, `BackToNearest`), `Listing.picked`
- Change: by Janne's brief of 30 Nov 2026. Until now a pharmacy was picked only for as long as its sheet was up: swiped down, the marker lost its ring and the route went back to the nearest open one.
  - **The pick and its sheet are two things now.** Swiping the sheet down, or its close button, closes the sheet. The pharmacy stays picked: its marker keeps its ring and its name, the route stays, and the map stays where it was.
  - **The results' card is the picked pharmacy's**, under "Valitsemasi apteekki", with its status or its ehditkö, its route button and its call. A press on it opens its details again, fully up.
  - **One press goes back**: an outlined button under the card, "Palaa lähimpään auki olevaan" with "Töölön apteekki · 2 min" under it (or "Palaa ensimmäisenä avautuvaan" when nothing is open). It lets the pick go, and the map shows the position and the nearest one again, with its route.
  - **The route was already at once**, and from the answer the app keeps: picking a pharmacy has never asked Apple for anything (`RouteLine`, and its tests). What is new is that the map says whose route it draws, as its value for VoiceOver ("Kävelyreitti: Yliopiston apteekki"), which a touch test now reads as soon as the pharmacy's sheet is up.
  - Picking the pharmacy the card already leads with changes nothing but its marker's ring, which it keeps.
- The chevron of a card moved from after the walking time to the end of the card's label line: beside the time it took the room a long name needs, and "Yliopiston apteekki" broke into two lines.
- Not done: a route for a pick when the list is by straight line. The web draws none there either, and the app keeps no walking answers then.
- Status: provisional, waiting for Janne: the wording "Valitsemasi apteekki" and "Palaa lähimpään auki olevaan", the button's place under the card, and the chevron's new place.
