# 0070 — Share pictures: drawn on the first request, one at a time, kept in a bounded table

- Status: Accepted
- Date: 2027-01-01

## Context

A link posted on X, WhatsApp, Discord or LinkedIn shows the picture its page names in `og:image`. About 20 pages have
a card made by hand in `public/share`; the stocks, the comparisons, the tests and the sentence pages all showed the
general card. X keeps the first picture it fetched for a page, and people see it months later. The site runs on a
mini PC with 14 GB shared by about 30 containers, where a heavy job has already taken it down, and anyone can ask for
any address.

## Decision

- **Five pages name a picture of their own** (`SharePictures::*Picture`, set through `set_seo(share_picture:)`): a
  stock's year of closes and its change; both lines of a comparison from the same close; a finished test's strategy
  and simply holding, with the page's verdict, the same size and weight; the answer on top of "What happened next?";
  the summary on top of a stock's falls of 30%. A `share_card` made by hand wins over a picture. A test without
  holding beside it keeps the arena's card, and its picture is `noindex` unless it is a ready-made one. Only names
  from our lists go on a picture, never the name a member gave a test.
- **The tag always names the picture's address**, `/share-pictures/<kind>/<subject>.png?v=<version>`, even before it
  is drawn. The first crawler to ask gets it drawn in about 100 ms, so X keeps the real picture, not the general
  card. The version is `SharePictures::Picture::DRAWING` and the date of the last close (the finish time of a test),
  so the address moves once a day at most for a stock, never for a test, and whenever `DRAWING` is raised.
- **Drawing** (`SharePictures::DrawService`): words through Pango with four fonts kept in `vendor/fonts`, lines through
  an SVG made of numbers only, then a palette PNG of 1200 by 630 (16 to 35 KB) through libvips, which the Docker image
  already had; `ruby-vips` adds some Ruby files and nothing to the image. libvips is loaded on the first picture, so
  that a missing library costs a picture, never a boot. Words stay above 552 px, where X lays the page's title.
  Every word is escaped for Pango markup; text too long at the smallest size is cut, never drawn over the foot.
- **Bounds** (`SharePictures::FetchService`): one drawing at a time in every Puma thread and process, through an
  advisory lock; libvips on one thread with no cache. The first request to find the lock taken waits for it up to
  2 s (`lock_timeout`), then reads the row again, so that two crawlers asking at once both get the picture; a second
  one in the same process doesn't wait, since Puma has 3 threads and one must stay free for pages. A drawing that
  hangs holds the lock 30 s at most (`idle_in_transaction_session_timeout`). At most 20 drawings a minute for pages
  and 10 more for tests, which people share by hand: a crawler walking the stock pages can't use the tests' share.
  With 20 requests for new pictures at once, one draws, one waits and draws next, and the rest get the general card
  at once, cached ten minutes so that a later crawler gets the picture. A request that can't draw gets the page's
  previous picture, or its general card. An address for no page (a made-up symbol, pair, event or token, a null
  byte) is a 404; a version other than the current one is a redirect, so no cache keeps a copy under an address that
  the page never named. A page kept out of search engines keeps its picture out too (`X-Robots-Tag`).
- **Failures**: figures with nothing to draw leave a row without a picture, not tried again until they move. A
  failure goes to Sentry, keeps the previous picture, which goes out meanwhile, and is tried again an hour later, so
  that a bad deploy blanks nothing for good. Tests aren't drawn ahead when they finish: up to 192 finish in a day,
  most are never shared, and the wait above already gives the first crawler the picture.
- **Kept in `share_pictures`**, one row per kind, subject and locale, at most `SharePicture::KEPT` of each kind
  (8,000 in all, about 160 MB at 20 KB), the oldest drawn going first. Comparisons are the largest space, about 300,000
  pairs: they get 1,500. The nightly backup leaves the rows out (`--exclude-table-data`): they are drawn again.
  Each drawn picture is served with `Cache-Control: public, max-age` of a year and `immutable`, so Cloudflare answers
  the next requests by its `.png` extension. No cookie goes out: `SharePicturesController` is an API controller.
- **Measured on a copy** (production mode, a Mac shared with other work, 2027-01-01): a picture takes 40 to 150 ms,
  the first one 200 to 600 ms while libvips and the fonts load (48 MB, once). 1,000 requests for 1,000 different
  pictures from 4 processes took 15 s: 20 drawn (p50 104 ms), 980 general cards (p50 6 ms), the server 318 to
  355 MB, a stock's page p50 52 → 56 ms and p90 87 → 112 ms meanwhile.

## The fonts

Inter, Newsreader and IBM Plex Mono under the SIL Open Font License (`vendor/fonts/*-OFL.txt`), renamed Share Sans,
Share Serif and Share Mono as the licence asks of a modified font. Made with fontTools from the Google Fonts files:
`instancer.instantiateVariableFont` at Inter 400 and 600 (opsz 14) and Newsreader 500 (opsz 48), U+202F mapped to the
thin space where missing, then subset to
`U+0020-007E,U+00A0-024F,U+02BB-02BC,U+02C6,U+02DA,U+02DC,U+0300-0308,U+0327,U+1E00-1EFF,U+2000-206F,U+20A0-20C0,U+2122,U+2190-2193,U+2212,U+2248,U+2260,U+2264-2265`
with names 1, 2, 3, 4 and 6 rewritten. `spec/services/share_pictures/draw_service_spec.rb` holds every character of
`config/symbols` and `config/locales` to those ranges.

- **Found through `vendor/fonts/fonts.conf`** (`FONTCONFIG_FILE`, `SharePictures::Fonts`), which shows fontconfig our
  four faces and no other, so no system font can stand in for one. Not through libvips' `fontfile`: in 8.14, the
  Debian version, `vips_text` keys its table of added files by a string it frees, so a later call can miss it and add
  the file to fontconfig again, clearing Pango's cache each time (upstream commit 125fff338, first released in
  8.17.0). On macOS Pango's own lookup ignores fontconfig, so `PANGOCAIRO_BACKEND=fc`, which Linux uses anyway.
- **Checked before an image replaces the running one**: the Dockerfile draws "Clôtures −69,4 %" at 40 px in each face
  and compares its width and ink with `SharePictures::Fonts::EXPECTED`, as the draw spec does in CI (Ubuntu's libvips
  8.15). Measured on 2027-01-01 with libvips 8.18 on macOS and 8.14.1 in the image built on GitHub: widths 1 px
  apart at most, ink up to 4% (serif 2,255 against 2,164). `EXPECTED` is the middle of the two; the margins are 1.5%
  of width and 5% of ink, which leaves both versions 1.2% of room at least. With either set of measures, any other
  face is past a margin by 5% at least: DejaVu Sans for Share Sans by 5.2% of width, DejaVu Sans Mono for Share Mono
  by 10% of ink, Share Sans for Share Serif by 7.4% of ink, Share Sans for Share Sans SemiBold by 19% of ink.
  Without `fonts.conf`, all four fail.

## Consequences

- A new kind of picture needs a `SharePictures::Picture`, a route under `/share-pictures`, a `KEPT` limit and the
  page's `share_picture`. A change to the drawing raises `DRAWING`, which moves every address.
- A stock's picture is drawn again after each close only if someone asks for it; until then its page names the new
  address and the first request draws it.
- A newer libvips, Pango or FreeType in the image can move the ink: if the check fails, the running image stays;
  measure again there and set `EXPECTED` to the middle of the old and new measures.
