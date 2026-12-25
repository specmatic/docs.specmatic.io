#!/usr/bin/env bash
# Creates or deletes the fresh non-admin macOS users for run.sh.
# Usage: sudo evals/agentic-setup/users.sh <create|delete>
#
# `create` replaces any existing eval users, and adds a sudo rule that lets you run commands
# as these users (never as root) without a password. `delete` removes the users and the rule.
set -euo pipefail

users=(specmatic-eval-claude specmatic-eval-codex)
rule=/etc/sudoers.d/specmatic-eval

die() { echo "$*" >&2; exit 1; }
[[ "${1:-}" =~ ^(create|delete)$ ]] || { sed -n '3s/^# //p' "$0"; exit 2; }
[ "$(id -u)" -eq 0 ] && [ -n "${SUDO_USER:-}" ] && [ "$SUDO_USER" != root ] || die "Run this with sudo from your own account."

rm -f "$rule"
for user in "${users[@]}"; do
  if id "$user" >/dev/null 2>&1; then
    pkill -9 -u "$user" || true
    # Downloads left in /tmp would be visible to the next run.
    find /private/tmp -mindepth 1 -maxdepth 1 -user "$user" -exec rm -rf {} +
    sysadminctl -deleteUser "$user" || true
  fi
  if id "$user" >/dev/null 2>&1 || [ -e "/Users/$user" ]; then
    die "Could not fully delete $user. Give your terminal Full Disk Access, or delete the user and /Users/$user yourself."
  fi
done
[ "$1" = create ] || { echo "Deleted the eval users."; exit 0; }

for user in "${users[@]}"; do
  sysadminctl -addUser "$user" -password "$(openssl rand -hex 16)"
  [ -d "/Users/$user" ] || createhomedir -c -u "$user"
  [ -d "/Users/$user" ] || die "Could not create $user."
  [[ "$(dseditgroup -o checkmember -m "$user" admin)" == "no "* ]] || die "$user must not be an admin."
done
new_rule="$(mktemp)"
echo "$SUDO_USER ALL=($(IFS=,; echo "${users[*]}")) NOPASSWD:SETENV: ALL" >"$new_rule"
visudo -cf "$new_rule"
install -m 0440 -o root -g wheel "$new_rule" "$rule"
rm -f "$new_rule"
echo "Created ${users[*]}"
