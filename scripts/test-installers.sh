#!/usr/bin/env bash
# Runs the generated installers for real: real downloads, Java, Claude Code, Codex and PowerShell.
# Usage: test-installers.sh <build directory>
# Needs Docker, JAVA_11_HOME, JAVA_17_HOME, and AGENT_BIN (a directory containing the claude and codex CLIs).
set -uo pipefail

# `agent-plugin install` skips a CLI it cannot find, so make sure both are there.
for agent in claude codex; do
  [ -x "$AGENT_BIN/$agent" ] || { echo "$agent not found in $AGENT_BIN"; exit 1; }
done

build="$(cd "$1" && pwd)"
versions="$(cd "$(dirname "$0")/.." && pwd)/src/constants/specmatic-versions.json"
enterprise_version="$(node -p 'require(process.argv[1])["specmatic-enterprise-version"]' "$versions")"
oss_version="$(node -p 'require(process.argv[1])["specmatic-core-version"]' "$versions")"
work="$(mktemp -d)"
downloaded_jar="$work/repository/specmatic-enterprise.jar"
mkdir -p "$work/repository"

system_path="/usr/local/bin:/usr/bin:/bin"
java_path="$JAVA_17_HOME/bin:$system_path"
agents_path="$AGENT_BIN:$(dirname "$(command -v node)"):$java_path"

python3 -u -m http.server 0 --bind 127.0.0.1 --directory "$work/repository" >"$work/server.log" 2>&1 &
server=$!
trap 'kill "$server"; rm -rf "$work"' EXIT
until port="$(sed -n 's/.* port \([0-9]*\) .*/\1/p' "$work/server.log")" && [ -n "$port" ]; do
  kill -0 "$server" || exit 1
  sleep 0.1
done
repository="http://127.0.0.1:$port"

fail() { echo "FAILED: $*"; exit 1; }

# Runs a command as a user with an empty home directory and only the given PATH.
as_user() { local path="$1"; shift; env -i HOME="$home" SHELL=/bin/bash PATH="$path" "$@"; }

# Like the documented `curl ... | bash -s -- <options>`.
shell_install() {
  local path="$1" script="$2"; shift 2
  as_user "$path" bash -s -- "$@" <"$build/$script" 2>&1 | tee "$home/output"
  return "${PIPESTATUS[0]}"
}

# Like the documented `iex "& { $(irm ...) } <options>"`.
powershell_install() {
  local script="$1" options="${2:-}"
  as_user "$java_path" pwsh -NoProfile -Command \
    "iex \"& { \$(Get-Content -Raw '$build/$script') } $options\"" 2>&1 | tee "$home/output"
  return "${PIPESTATUS[0]}"
}

assert_output() { grep -qF -- "$1" "$home/output" || fail "expected output: $1"; }

assert_jar_runs() {
  local jar="$home/.specmatic/$1.jar" version="$2" output
  output="$(as_user "$java_path" java -jar "$jar" --version)" || fail "$jar does not run"
  [[ "$output" == *"v$version("* ]] || fail "expected version $version but got: $output"
}

# `status` also exits 0 when the plugin is not installed, so check the installer's exit code first.
assert_plugin_status() {
  as_user "$agents_path" java -jar "$home/.specmatic/specmatic-enterprise.jar" agent-plugin status ||
    fail "agent-plugin status exited with $?"
}

missing_prerequisites() {
  ! as_user "$java_path" bash -c 'command -v claude || command -v codex' || fail "claude or codex is on the system PATH"

  ! shell_install "$AGENT_BIN:$JAVA_11_HOME/bin:$system_path" install-specmatic-enterprise.sh --agentic-setup ||
    fail "Java 11 was accepted"
  assert_output "Found Java 11. Please upgrade to Java 17 or newer."
  [ ! -e "$home/.specmatic" ] || fail "something was downloaded without Java 17"

  ! shell_install "$java_path" install-specmatic-enterprise.sh --agentic-setup || fail "a missing agent CLI was accepted"
  assert_output "The Claude Code or Codex CLI is required"

  ! shell_install "$JAVA_11_HOME/bin:$system_path" install-specmatic-enterprise.sh --agentic-setup ||
    fail "missing prerequisites were accepted"
  assert_output "Found Java 11. Please upgrade to Java 17 or newer."
  assert_output "The Claude Code or Codex CLI is required"
  [ ! -e "$home/.specmatic" ] || fail "something was downloaded without an agent CLI"
}

agentic_setup() {
  local exit_code=0
  shell_install "$agents_path" install-specmatic-enterprise.sh --agentic-setup || exit_code=$?
  # Save the JAR even if the plugin could not be installed, because the later scenarios reuse it.
  cp "$home/.specmatic/specmatic-enterprise.jar" "$downloaded_jar" || fail "the JAR was not downloaded"
  assert_jar_runs specmatic-enterprise "$enterprise_version"
  [ "$exit_code" -eq 0 ] || fail "the installer exited with $exit_code"
  assert_output "Next steps:"
  assert_plugin_status
}

agentic_setup_from_file() {
  shell_install "$agents_path" install-specmatic-enterprise.sh --agentic-setup --jar-file="$downloaded_jar" ||
    fail "the installer exited with $?"
  assert_jar_runs specmatic-enterprise "$enterprise_version"
  assert_plugin_status
}

agentic_setup_from_internal_repository() {
  shell_install "$agents_path" install-specmatic-enterprise.sh --agentic-setup --jar-url="$repository/specmatic-enterprise.jar" ||
    fail "the installer exited with $?"
  assert_jar_runs specmatic-enterprise "$enterprise_version"
  assert_plugin_status

  ! shell_install "$agents_path" install-specmatic-enterprise.sh --agentic-setup --jar-url="$repository/missing.jar" ||
    fail "a failed download was reported as a success"
  assert_jar_runs specmatic-enterprise "$enterprise_version"
}

enterprise_powershell() {
  local script=install-specmatic-enterprise.ps1
  powershell_install "$script" || fail "the default install exited with $?"
  assert_jar_runs specmatic-enterprise "$enterprise_version"

  ! powershell_install "$script" "--jar-url $repository/missing.jar" || fail "a failed download was reported as a success"
  assert_jar_runs specmatic-enterprise "$enterprise_version"

  rm "$home/.specmatic/specmatic-enterprise.jar"
  powershell_install "$script" "--jar-file $downloaded_jar" || fail "--jar-file exited with $?"
  assert_jar_runs specmatic-enterprise "$enterprise_version"

  rm "$home/.specmatic/specmatic-enterprise.jar"
  powershell_install "$script" "--jar-url $repository/specmatic-enterprise.jar" || fail "--jar-url exited with $?"
  assert_jar_runs specmatic-enterprise "$enterprise_version"
}

oss_shell() {
  shell_install "$java_path" install-specmatic.sh || fail "the installer exited with $?"
  assert_jar_runs specmatic "$oss_version"
}

oss_powershell() {
  powershell_install install-specmatic.ps1 || fail "the installer exited with $?"
  assert_jar_runs specmatic "$oss_version"
}

# Installs on Alpine using the given downloader, then checks that the JAR runs there.
alpine_install() {
  local downloader="$1" script="$2" jar="$3" version="$4"
  docker run --rm -i -v "$build:/build:ro" alpine:3 sh -s -- "$downloader" "$script" "$jar" <<'EOF' 2>&1 | tee "$home/output"
set -e
apk add --quiet --no-cache bash openjdk17-jre-headless
# Alpine includes BusyBox wget, but not curl.
if [ "$1" = curl ]; then
  apk add --quiet --no-cache curl
elif command -v curl; then
  echo "curl is installed, so wget would not be tested"
  exit 1
fi
bash -s <"/build/$2"
if bash -s -- --version=0.0.0 <"/build/$2"; then echo "a failed download was reported as a success"; exit 1; fi
java -jar "$HOME/.specmatic/$3.jar" --version
EOF
  [ "${PIPESTATUS[0]}" -eq 0 ] || fail "$script does not work on Alpine with $downloader"
  assert_output "Using downloader: $downloader"
  assert_output "v$version("
}

enterprise_alpine_curl() { alpine_install curl install-specmatic-enterprise.sh specmatic-enterprise "$enterprise_version"; }

enterprise_alpine_wget() { alpine_install wget install-specmatic-enterprise.sh specmatic-enterprise "$enterprise_version"; }

oss_alpine_curl() { alpine_install curl install-specmatic.sh specmatic "$oss_version"; }

oss_alpine_wget() { alpine_install wget install-specmatic.sh specmatic "$oss_version"; }

results=()
failed=0
for scenario in missing_prerequisites agentic_setup agentic_setup_from_file agentic_setup_from_internal_repository \
  enterprise_powershell enterprise_alpine_curl enterprise_alpine_wget \
  oss_shell oss_powershell oss_alpine_curl oss_alpine_wget; do
  home="$work/home"
  mkdir "$home"
  echo "::group::$scenario"
  if ("$scenario"); then
    result=PASS
  else
    result=FAIL
    failed=1
  fi
  echo "::endgroup::"
  results+=("$result $scenario")
  rm -rf "$home"
done

printf '%s\n' "" "${results[@]}"
exit "$failed"
