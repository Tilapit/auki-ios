#!/bin/sh
# Copies the files this app shares with the web app into Shared/, and writes in
# Shared/README.md which commit of the web app's repository they come from:
#   - the test vectors, the web's tests/vectors/*.json (written there by `npm run vectors`)
#   - the product's name, the web's lib/brand.ts
#   - the prescription guidance, the web's data/countries/guidance.json (written there by
#     `npm run guidance`): what the "Resepti kotimaasta?" banner and the counter card show
#
#   scripts/refresh-shared.sh             from the main branch of github.com/Tilapit/auki
#   scripts/refresh-shared.sh <commit>    from that commit (all 40 characters), branch or tag there
#   scripts/refresh-shared.sh <folder>    from a checkout of the web app on this Mac, as it is
#                                         on disk (after `npm run vectors`, before a commit)
#
# Then run the tests (README.md, "Tests"). Needs git and nothing else.
set -eu

WEB=https://github.com/Tilapit/auki
ROOT=$(cd "$(dirname "$0")/.." && pwd)
SHARED="$ROOT/Shared"
FROM=${1:-main}

work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
mkdir -p "$work/vectors"

if [ -d "$FROM" ]; then
  # A checkout on this Mac: the files as they are on disk.
  src=$(cd "$FROM" && pwd)
  [ -f "$src/lib/brand.ts" ] || { echo "$src is not a checkout of the web app (no lib/brand.ts)" >&2; exit 1; }
  sha=$(git -C "$src" rev-parse HEAD)
  date=$(git -C "$src" log -1 --format=%cs HEAD)
  cp "$src"/tests/vectors/*.json "$work/vectors/"
  cp "$src/lib/brand.ts" "$work/brand.ts"
  cp "$src/data/countries/guidance.json" "$work/guidance.json"
  if [ -n "$(git -C "$src" status --porcelain -- tests/vectors lib/brand.ts data/countries/guidance.json)" ]; then
    extra=" plus changes not yet committed there"
  else
    extra=""
  fi
else
  # A commit, branch or tag of the repository on GitHub: one commit, no history, and only
  # the files read below.
  git -C "$work" init -q repo
  git -C "$work/repo" fetch -q --depth 1 --filter=blob:none "$WEB.git" "$FROM" ||
    { echo "$FROM: give a branch, a tag, or a commit with all 40 characters" >&2; exit 1; }
  sha=$(git -C "$work/repo" rev-parse FETCH_HEAD)
  date=$(git -C "$work/repo" log -1 --format=%cs FETCH_HEAD)
  for path in $(git -C "$work/repo" ls-tree --name-only FETCH_HEAD tests/vectors/ | grep '\.json$'); do
    git -C "$work/repo" show "FETCH_HEAD:$path" > "$work/vectors/$(basename "$path")"
  done
  git -C "$work/repo" show FETCH_HEAD:lib/brand.ts > "$work/brand.ts"
  git -C "$work/repo" show FETCH_HEAD:data/countries/guidance.json > "$work/guidance.json" ||
    { echo "$FROM has no data/countries/guidance.json: it is from before the web wrote one (npm run guidance)" >&2; exit 1; }
  extra=""
fi

ls "$work"/vectors/*.json > /dev/null 2>&1 || { echo "no vectors found at $FROM" >&2; exit 1; }

rm -rf "$SHARED/vectors"
mkdir -p "$SHARED/vectors"
cp "$work"/vectors/*.json "$SHARED/vectors/"
cp "$work/brand.ts" "$SHARED/brand.ts"
cp "$work/guidance.json" "$SHARED/guidance.json"

short=$(printf %s "$sha" | cut -c1-7)
cat > "$SHARED/README.md" <<EOF
# Shared with the web app

Copies of files from the web app's repository, [Tilapit/auki]($WEB), at commit [\`$short\`]($WEB/commit/$sha) of $date$extra:

- \`vectors/*.json\`: its \`tests/vectors/\`, the cases both apps must agree on, written by \`npm run vectors\` from the web's own code. The test target reads them as they are.
- \`brand.ts\`: its \`lib/brand.ts\`, the product's name. A test holds \`Brand.xcconfig\` equal to it.
- \`guidance.json\`: its \`data/countries/guidance.json\`, written by \`npm run guidance\` from its \`data/countries/\`: the answers of every pair of countries for a prescription from one at a pharmacy in the other, the sources with their dates, the research trip's lines, and the counter card's lines with their \`reviewed\` flags. The app reads it from its bundle; \`vectors/guidance.json\` holds the web's own answers for 160 pairs, and the tests hold the app's equal to them.

Don't edit them here: change the web's code, run \`npm run vectors\` (and \`npm run guidance\`) there, then \`scripts/refresh-shared.sh\` here (README.md, "Shared with the web app").
EOF

# A vector file the project doesn't list never reaches the test bundle: say so.
for f in "$SHARED"/vectors/*.json; do
  name=$(basename "$f")
  grep -q "path = \"*Shared/vectors/$name\"*;" "$ROOT/Auki.xcodeproj/project.pbxproj" ||
    echo "warning: Shared/vectors/$name is new: list it in Auki.xcodeproj (README.md, \"Shared with the web app\")" >&2
done

echo "Shared/ is now $WEB at $short ($date)$extra."
git -C "$ROOT" status --short -- Shared
