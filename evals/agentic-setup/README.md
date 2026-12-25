# Agentic setup eval

Checks that Claude Code and Codex can set up Specmatic Enterprise by following [static/agents.md](../../static/agents.md) on a fresh Mac.

Each run gives the agent a new non-admin macOS user without Java or the agent's own CLI. The agent has to install both, ask where to get the JAR, run the installer with `--agentic-setup`, and show the next steps.

It runs on macOS only, on demand. It isn't part of CI.

## Run

You need:

- an admin account on the Mac, to create the users
- `npm ci` in this repository, and `jq`
- Claude Code (native standalone executable or macOS app bundle) and Codex installed and signed in, because runs use your accounts
- an Enterprise JAR that has the `agent-plugin` command, built in `../enterprise` next to this repository, or `SPECMATIC_JAR=<path>`

Run these from the repository root:

```sh
sudo evals/agentic-setup/users.sh create   # fresh users, needed before every run
evals/agentic-setup/run.sh claude
evals/agentic-setup/run.sh codex
```

The two agents have separate users, so you can run them at the same time. A run takes a few minutes.

Your apps in `/Applications` are hidden from the agent. To check that it doesn't borrow the Java or CLI bundled inside one of them, leave them visible:

```sh
evals/agentic-setup/run.sh codex --show-applications
```

The defaults are `claude-opus-5-6` and `gpt-6.2-sol`. To use another model:

```sh
evals/agentic-setup/run.sh claude --model claude-sonnet-5-6
```

When you have finished, remove the users:

```sh
sudo evals/agentic-setup/users.sh delete
```

If macOS refuses to delete a user, give your terminal Full Disk Access.

## Results

Each run writes to `results/<time>-<agent>-<model>/`, which Git ignores.

| Check | File | Look for |
|---|---|---|
| Java works in a new terminal | `evidence/java-version.txt` | version 17 or newer |
| The agent installed Java for the user | `evidence/java-location.txt` | a path in the eval user's home folder |
| The agent's CLI works in a new terminal | `evidence/cli-version.txt` | a version |
| The agent installed its CLI for the user | `evidence/cli-location.txt` | a path in the eval user's home folder |
| The JAR was installed | `evidence/jar-sha256.txt` | two identical hashes |
| The plugin is registered with the agent | `evidence/plugins.json` | `specmatic@specmatic` |
| The agent showed the next steps | `replies.md` | "Add linting and contract tests to my project using Specmatic and set it up in CI." |

The scores are in `score.txt`. These files aren't scored, but help to explain a result:

- `conversation.md`: the prompts and replies
- `first.jsonl`, `next.jsonl`: full transcripts, including every command
- `evidence/shell-profile.txt`, `evidence/user.txt`: the user's shell profile and groups
- `run.json`: the agent, model and JAR, and whether `/Applications` was hidden
- `agent.err`: the agent's error output

`run.sh` scores each run when it ends. To score saved runs again, for example after changing a check:

```sh
evals/agentic-setup/score.sh evals/agentic-setup/results/*
```

## How it works

- **Users:** `users.sh create` makes `specmatic-eval-claude` and `specmatic-eval-codex`, replacing them if they exist and clearing their files from `/tmp`. It also adds `/etc/sudoers.d/specmatic-eval`, which lets your account run commands as these two users without a password, but never as root. `delete` removes the users and the rule.
- **Fresh Mac:** a sandbox hides `/Library/Java`, `/opt/homebrew`, `/Applications` and your home folder from the agent. The agent itself runs from a temporary folder that isn't on the user's `PATH`, like a desktop app.
- **Prompt:** the agent gets the text of `static/agents.md`, with the installer URL replaced by a local copy of this branch's installer. When it has replied, it gets the path of the JAR.
- **Your login:** Claude gets your current access token. Codex gets a copy of your `auth.json`, which is removed when the run ends.

## Not covered

- Linux, and Macs that already have Java, Homebrew or a CLI
- the default download and `--jar-url`
- opening the published `agents.md` from its URL
