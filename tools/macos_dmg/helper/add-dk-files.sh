#!/bin/bash
# Copies the original Dungeon Keeper files KeeperFX needs into a KeeperFX folder.
# KeeperFX can't ship them; you need your own copy of Dungeon Keeper / Dungeon
# Keeper Gold (GOG, EA, Steam or the original CD). Point it at a folder that
# contains them (for GOG/CD: the mounted or extracted CD image).
#
# Run by "Add Dungeon Keeper Files.app" (which asks for the folder), or by hand:
#   add-dk-files.sh <KeeperFX folder> <Dungeon Keeper folder>
set -u
GAME="${1:?KeeperFX folder}"; SRC="${2:?Dungeon Keeper folder}"
SRC="${SRC%/}"
cd "$GAME" || { echo "Can't open the KeeperFX folder: $GAME"; exit 1; }
LIST="files_required_from_original_dk.txt"
[ -f "$LIST" ] || { echo "$LIST is missing from the KeeperFX folder."; exit 1; }
[ -d "$SRC" ] || { echo "Not a folder: $SRC"; exit 1; }

copied=0; missing=0; missing_list=""
while IFS= read -r rel; do
    rel="${rel#./}"
    [ -n "$rel" ] || continue
    # Match case-insensitively anywhere under SRC (CD layouts vary: DATA/, keeper/data/, ...).
    found="$(find "$SRC" -type f -ipath "*/$rel" 2>/dev/null | head -n 1)"
    if [ -n "$found" ]; then
        mkdir -p "$(dirname "$rel")"
        cp "$found" "$rel" && copied=$((copied+1))
    else
        missing=$((missing+1))
        [ "$missing" -le 5 ] && missing_list="$missing_list
  $rel"
    fi
done < <(grep '^\./' "$LIST")

echo "Copied $copied file(s); $missing missing."
if [ "$missing" -eq 0 ]; then
    echo "All set. Open KeeperFX.app to play."
else
    echo "Not found:$missing_list"
    [ "$missing" -gt 5 ] && echo "  ...and $((missing-5)) more."
    echo "For the GOG version, use the files inside its CD image (mount or extract it first). The full list is in $LIST."
fi
