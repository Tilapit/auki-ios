# Shared with the web app

Copies of files from the web app's repository, [Tilapit/auki](https://github.com/Tilapit/auki), at commit [`cea5b88`](https://github.com/Tilapit/auki/commit/cea5b88fe501c103beba44c8c31ff5cf94c2d436) of 2026-11-29:

- `vectors/*.json`: its `tests/vectors/`, the cases both apps must agree on, written by `npm run vectors` from the web's own code. The test target reads them as they are.
- `brand.ts`: its `lib/brand.ts`, the product's name. A test holds `Brand.xcconfig` equal to it.
- `guidance.json`: its `data/countries/guidance.json`, written by `npm run guidance` from its `data/countries/`: the answers of every pair of countries for a prescription from one at a pharmacy in the other, the sources with their dates, the research trip's lines, and the counter card's lines with their `reviewed` flags. The app reads it from its bundle; `vectors/guidance.json` holds the web's own answers for 160 pairs, and the tests hold the app's equal to them.

Don't edit them here: change the web's code, run `npm run vectors` (and `npm run guidance`) there, then `scripts/refresh-shared.sh` here (README.md, "Shared with the web app").
