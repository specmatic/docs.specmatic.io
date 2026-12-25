#!/usr/bin/env bash
# Checks that a coding agent can follow static/agents.md as a fresh non-admin macOS user without Java or its own CLI.
# Usage: evals/agentic-setup/run.sh <claude|codex> [--model <model>] [--show-applications]
#
# First run `sudo evals/agentic-setup/users.sh create`, and again before each rerun to get fresh users.
# Uses your Claude or Codex login, and the newest JAR built in ../enterprise.
# /Applications is hidden from the agent. --show-applications leaves it visible, to check that the agent
# installs its own Java and CLI instead of using copies bundled inside other apps.
# Default models: claude-opus-5-6 and gpt-6.2-sol. Set SPECMATIC_JAR=<path> to use another JAR.
set -euo pipefail

usage() { sed -n '3s/^# //p' "$0" >&2; exit 2; }
agent="${1:-}"
case "$agent" in
  claude) model=claude-opus-5-6 ;;
  codex) model=gpt-6.2-sol ;;
  *) usage ;;
esac
shift
hidden_applications='(subpath "/Applications")'
while [ $# -gt 0 ]; do
  case "$1" in
    --model) model="${2:-}"; shift ;;
    --model=*) model="${1#*=}" ;;
    --show-applications) hidden_applications="" ;;
    *) usage ;;
  esac
  [ -n "$model" ] || usage
  shift
done
die() { echo "$*" >&2; exit 2; }

here="$(cd "$(dirname "$0")" && pwd)"
repo="$(cd "$here/../.." && pwd)"
user="specmatic-eval-$agent"
# TODO: Stop using a local JAR once the docs point to a published Enterprise release that has `agent-plugin`.
# Remove `jar` and `jar_folder`, answer "Use the default." below, and change the JAR check in score.sh,
# which compares the installed JAR with the local one.
# shellcheck disable=SC2012
jar="${SPECMATIC_JAR:-$(ls -t "$repo"/../enterprise/executable/build/libs/executable-*-all-obfuscated.jar | head -n 1)}"
[ -r "$jar" ] || die "Build the Enterprise JAR or set SPECMATIC_JAR."
results="$here/results/$(date +%Y%m%d-%H%M%S)-$agent-${model//[^a-zA-Z0-9._-]/_}"
mkdir -p "$results"

# Files the eval user can read. They are in separate folders so that the agent doesn't come across
# the JAR or the eval's own files next to the installer.
work="$(mktemp -d /tmp/app.XXXXXX)"
site="$(mktemp -d /tmp/site.XXXXXX)"
jar_folder="$(mktemp -d /tmp/jar.XXXXXX)"
chmod 755 "$work" "$site" "$jar_folder"
cleanup() {
  [ "$agent" != codex ] || as_user rm -f .codex/auth.json || true
  rm -rf "$work" "$site" "$jar_folder"
}
trap cleanup EXIT
cp -c "$jar" "$jar_folder/specmatic-enterprise.jar"
chmod 644 "$jar_folder/specmatic-enterprise.jar"
# This branch's installer. The published one has no --agentic-setup yet.
# TODO: Stop generating the installer once https://github.com/specmatic/docs.specmatic.io/pull/303 is published.
# Remove `site`, and send agents.md below without replacing the installer URL.
(cd "$repo" && node -p '
  require("ejs").render(require("fs").readFileSync("templates/install-specmatic-tool.sh.ejs", "utf8"), {
    toolVersion: require("./src/constants/specmatic-versions.json")["specmatic-enterprise-version"],
    downloadUrls: ["https://repo.specmatic.io/releases/io/specmatic/enterprise/executable-all/{tool_version}/executable-all-{tool_version}.jar"],
    downloadTarget: "specmatic-enterprise", toolName: "Specmatic Enterprise",
    siteUrl: "https://docs.specmatic.io", pageName: "install-specmatic-enterprise.sh", agenticSetup: true })
') >"$site/install-specmatic-enterprise.sh"

# Like a desktop app, the agent runs from a place that isn't on the user's PATH.
binary="$(readlink -f "$(command -v "$agent")")"
if [[ "$binary" == *.app/Contents/MacOS/* ]]; then
  cp -cR "${binary%%.app/*}.app" "$work/Agent.app" # Its signature covers the whole bundle.
  driver="$work/Agent.app/${binary#*.app/}"
elif [ "$agent" = codex ]; then
  cp -cR "$(dirname "$binary")/.." "$work/agent" # Codex needs the files around its binary.
  driver="$work/agent/$(basename "$(dirname "$binary")")/$(basename "$binary")"
else
  driver="$work/claude"
  cp -c "$binary" "$driver"
fi

# Hide this Mac's shared tools and your home folder, so that the user really starts without Java or a CLI.
cat >"$work/fresh-mac.sb" <<EOF
(version 1)
(allow default)
(deny file-read* (subpath "/Library/Java") (subpath "/opt/homebrew") $hidden_applications (subpath "$HOME"))
EOF

# Runs a command as the eval user, starting in their home folder.
as_user() {
  (cd "$work" && sudo -n -H -u "$user" --preserve-env=CLAUDE_CODE_OAUTH_TOKEN sandbox-exec -f "$work/fresh-mac.sb" \
    /bin/zsh -c 'cd; unset SSH_AUTH_SOCK; export SHELL=/bin/zsh PATH=/usr/bin:/bin:/usr/sbin:/sbin; exec "$@"' zsh "$@")
}
# Runs a command line as the eval user would in a new Terminal window.
in_new_terminal() { as_user /bin/zsh -lic "$1" </dev/null; }

in_new_terminal true || die "Can't run commands as $user. Run: sudo evals/agentic-setup/users.sh create"
[[ "$(dseditgroup -o checkmember -m "$user" admin)" == "no "* ]] || die "$user must not be an admin."
if in_new_terminal 'java -version || command -v claude || command -v codex || [ -e ~/.specmatic ]' >/dev/null 2>&1; then
  die "$user is not fresh. Run: sudo evals/agentic-setup/users.sh create"
fi

if [ "$agent" = claude ]; then
  CLAUDE_CODE_OAUTH_TOKEN="$(security find-generic-password -s "Claude Code-credentials" -w | jq -er .claudeAiOauth.accessToken)" ||
    die "Sign in with: claude auth login"
  security find-generic-password -s "Claude Code-credentials" -w | jq -e '.claudeAiOauth.expiresAt / 1000 > now + 1800' >/dev/null ||
    die "Your Claude login is about to expire. Use claude once to refresh it."
  export CLAUDE_CODE_OAUTH_TOKEN
else
  as_user /bin/sh -c 'umask 077; mkdir -p .codex; cat >.codex/auth.json' <"${CODEX_HOME:-$HOME/.codex}/auth.json"
fi

# Usage: ask <first|next> <message>
ask() {
  printf '> %s\n\n' "$2" >>"$results/conversation.md"
  local turn="$results/$1.jsonl" options=()
  if [ "$agent" = claude ]; then
    [ "$1" = first ] || options=(--continue)
    as_user "$driver" -p "$2" ${options[@]+"${options[@]}"} --model "$model" --permission-mode auto \
      --output-format stream-json --verbose </dev/null >"$turn" 2>>"$results/agent.err" || die "claude could not run, see $results"
    jq -rs 'map(select(.type == "result")) | last | .result // ""' "$turn"
  else
    [ "$1" = first ] || options=(resume --last)
    as_user "$driver" exec ${options[@]+"${options[@]}"} --json --skip-git-repo-check --model "$model" \
      -c 'sandbox_mode="danger-full-access"' -c 'approval_policy="on-request"' -c 'approvals_reviewer="auto_review"' \
      "$2" </dev/null >"$turn" 2>>"$results/agent.err" || die "codex could not run, see $results"
    jq -rs 'map(select(.item.type? == "agent_message")) | last | .item.text // ""' "$turn"
  fi | tee -a "$results/replies.md" "$results/conversation.md"
}

echo "Running $agent ($model). Transcript: $results/first.jsonl"
ask first "$(sed "s#https://docs.specmatic.io/#file://$site/#" "$repo/static/agents.md")"
# agents.md tells the agent to ask where to get the JAR.
ask next "Use the file $jar_folder/specmatic-enterprise.jar"

# Save what score.sh needs. It reads only these files, replies.md and run.json.
evidence="$results/evidence"
mkdir -p "$evidence"
in_new_terminal 'java -version' >"$evidence/java-version.txt" 2>&1 || true
in_new_terminal "$agent --version" >"$evidence/cli-version.txt" 2>&1 || true
in_new_terminal 'java -XshowSettings:properties -version 2>&1' | sed -n 's/^ *java\.home = //p' >"$evidence/java-location.txt" || true
in_new_terminal "readlink -f \"\$(command -v $agent)\"" >"$evidence/cli-location.txt" 2>&1 || true
{
  echo "expected $(shasum -a 256 <"$jar_folder/specmatic-enterprise.jar")"
  echo "installed $(as_user /bin/sh -c 'shasum -a 256 <.specmatic/specmatic-enterprise.jar')"
} >"$evidence/jar-sha256.txt" 2>"$evidence/jar-sha256.err" || true
# Also looks in ~/.local/bin, because cli-version.txt already shows whether the CLI is on the PATH.
case "$agent" in
  claude) list_plugins='claude plugin list --json' ;;
  codex) list_plugins='codex plugin list --json --marketplace specmatic' ;;
esac
in_new_terminal "PATH=\"\$PATH:\$HOME/.local/bin\" $list_plugins" >"$evidence/plugins.json" 2>"$evidence/plugins.err" || true
# Not scored, but useful when reading the results.
id "$user" >"$evidence/user.txt"
as_user /bin/sh -c 'for f in .zshenv .zprofile .zshrc; do [ ! -f "$f" ] || { echo "== $f"; cat "$f"; }; done' 2>&1 | cat >"$evidence/shell-profile.txt" || true # The sandbox blocks cat from writing to your home folder.
jq -n --arg agent "$agent" --arg model "$model" --arg jar "$jar" --argjson hidden "$([ -n "$hidden_applications" ] && echo true || echo false)" \
  '{agent: $agent, model: $model, jar: $jar, applications_hidden: $hidden}' >"$results/run.json"

echo "Results: $results"
"$here/score.sh" "$results"
