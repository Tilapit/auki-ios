# Shared with the web app

Copies of files from the web app's repository, [Tilapit/auki](https://github.com/Tilapit/auki), at commit [`ff72d83`](https://github.com/Tilapit/auki/commit/ff72d8342df7680b56575126f576ecbaf54a97aa) of 2026-11-28:

- `vectors/*.json`: its `tests/vectors/`, the cases both apps must agree on, written by `npm run vectors` from the web's own code. The test target reads them as they are.
- `brand.ts`: its `lib/brand.ts`, the product's name. A test holds `Brand.xcconfig` equal to it.

Don't edit them here: change the web's code, run `npm run vectors` there, then `scripts/refresh-shared.sh` here (README.md, "Shared with the web app").
