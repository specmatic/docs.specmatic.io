# Set up Specmatic Enterprise

For coding agents. Supports macOS and Linux.

1. Ask the user where to get the Specmatic Enterprise JAR:
   - repo.specmatic.io (default)
   - a URL, such as an internal Artifactory
   - a file already on this machine
2. Download https://docs.specmatic.io/install-specmatic-enterprise.sh and run it with `bash`, passing `--agentic-setup` and, if needed, one of:
   - `--jar-url=<url>`
   - `--jar-file=<path>`
3. If Java 17+ or the Claude Code/Codex CLI is missing, offer to install it. Ask before installing anything, then rerun the script.
4. Show the user the next steps the script prints, then stop.

Never ask for passwords or tokens. If the URL needs a login, ask the user to download the JAR themselves and use `--jar-file`.
