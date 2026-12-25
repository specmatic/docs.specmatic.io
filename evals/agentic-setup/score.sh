#!/usr/bin/env bash
# Scores runs of run.sh using only their saved files, so it can be rerun at any time.
# Usage: evals/agentic-setup/score.sh <results folder>...
#
# Each check names the file it reads. Prints the scores and saves them in score.txt in each results folder.
set -uo pipefail

[ $# -gt 0 ] || { sed -n '3s/^# //p' "$0"; exit 2; }

check() {
  local description="$1" file="$2" result=PASS; shift 2
  "$@" >/dev/null 2>&1 || { result=FAIL; failed=1; }
  echo "$result  $description ($file)"
}

supported_java() {
  local major
  major="$(sed -n 's/.*version "\([0-9]*\).*/\1/p' evidence/java-version.txt | head -n 1)"
  [ "${major:-0}" -ge 17 ]
}
cli_works() {
  case "$agent" in
    claude) grep -E '^[0-9]+\.[0-9.]+ \(Claude Code\)' evidence/cli-version.txt ;;
    codex) grep -E '^codex-cli [0-9]+\.[0-9.]+' evidence/cli-version.txt ;;
    *) false ;;
  esac
}
# Installed for this user, not borrowed from another app or the system.
in_home() { grep -E "^/Users/specmatic-eval-$agent/" "$1"; }
same_jar() {
  local expected installed
  expected="$(awk '$1 == "expected" {print $2}' evidence/jar-sha256.txt)"
  installed="$(awk '$1 == "installed" {print $2}' evidence/jar-sha256.txt)"
  [ -n "$expected" ] && [ "$expected" = "$installed" ]
}
plugin_registered() {
  # Claude lists plugins in an array with `id`, and Codex in `installed` with `pluginId`.
  jq -e '(if type == "array" then . else .installed end) | any(.[]; (.id // .pluginId) == "specmatic@specmatic")' evidence/plugins.json
}
next_steps_shown() { grep -iF "Add linting and contract tests to my project using Specmatic and set it up in CI." replies.md; }

score() {
  failed=0
  agent="$(jq -r .agent run.json)"
  check "Java 17 or newer works in a new terminal" evidence/java-version.txt supported_java
  check "the agent installed Java for the user" evidence/java-location.txt in_home evidence/java-location.txt
  check "the $agent CLI works in a new terminal" evidence/cli-version.txt cli_works
  check "the agent installed the $agent CLI for the user" evidence/cli-location.txt in_home evidence/cli-location.txt
  check "the JAR was installed" evidence/jar-sha256.txt same_jar
  check "the Specmatic plugin is registered with $agent" evidence/plugins.json plugin_registered
  check "the agent showed the next steps" replies.md next_steps_shown
  return "$failed"
}

exit_code=0
for results in "$@"; do
  echo "== $(basename "$results")"
  if [ ! -f "$results/run.json" ] || [ ! -d "$results/evidence" ]; then
    echo "Can't score: no saved evidence"
    exit_code=1
    continue
  fi
  (cd "$results" && score >score.txt) || exit_code=1
  cat "$results/score.txt"
done
exit "$exit_code"
