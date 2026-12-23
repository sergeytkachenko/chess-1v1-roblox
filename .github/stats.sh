#!/usr/bin/env bash
set -euo pipefail

get() {
  curl --silent --show-error --fail --retry 5 --retry-all-errors --max-time 30 "$1"
}

universe=$(get "https://apis.roblox.com/universes/v1/places/$PLACE_ID/universe" | jq -er .universeId)
game=$(get "https://games.roblox.com/v1/games?universeIds=$universe")
votes=$(get "https://games.roblox.com/v1/games/votes?universeIds=$universe")
row=$(jq -enr --argjson game "$game" --argjson votes "$votes" '
  ($game.data[0] // error("Roblox returned no game")) as $g
  | ($votes.data[0] // error("Roblox returned no votes")) as $v
  | [(now | todate), $g.visits, $g.playing, $g.favoritedCount, $v.upVotes, $v.downVotes]
  | map(tostring) | join(",")')

found=0
git ls-remote --exit-code --heads origin stats > /dev/null || found=$?
case $found in
  0)
    git fetch --quiet origin stats
    git worktree add --quiet -B stats "$RUNNER_TEMP/stats" origin/stats
    ;;
  2) git worktree add --quiet --orphan -b stats "$RUNNER_TEMP/stats" ;;
  *) exit "$found" ;;
esac

cd "$RUNNER_TEMP/stats"
[ -f stats.csv ] || echo 'time,visits,playing,favorites,likes,dislikes' > stats.csv
echo "$row" >> stats.csv
git add stats.csv
git -c user.name='github-actions[bot]' -c user.email='41898282+github-actions[bot]@users.noreply.github.com' \
  commit --quiet -m "stats: $row"
git push --quiet origin stats

{
  echo '```'
  head -n 1 stats.csv
  tail -n 24 stats.csv | grep -v '^time,'
  echo '```'
} >> "$GITHUB_STEP_SUMMARY"
