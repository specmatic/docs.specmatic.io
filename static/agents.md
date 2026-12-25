# Set up Specmatic Enterprise

For coding agents. Supports macOS and Linux.

1. Before asking about the JAR or running the installer, check that `java -version` reports Java 17 or newer. In the same shell, check the CLIs required for your agent.
   - If you are Claude, check `claude --version` and install Claude Code if missing.
   - If you are Codex, check `codex --version` and install the Codex CLI if missing.
   - If you are any other agent, run both checks and install each missing CLI.
2. Resolve missing prerequisites automatically without asking for confirmation.
   - Check the OS, architecture, shell, existing installations, version managers and package managers. Reuse a compatible installation first. For example, if an older Java is active, select an installed Java 17+ for the setup session. Don't use a Java or CLI bundled inside another app, such as an IDE.
   - Install only what is missing. Follow the user's existing setup, such as SDKMAN! for Java, Homebrew on macOS or the distribution's package manager on Linux. Prefer user-local installs. If no suitable manager is available, use the vendor's official installer for the platform.
   - Make sure Java and the CLI also work in a new terminal. If needed, add their folders to the user's shell profile, and tell the user what you changed.
   - Recheck Java and every required CLI in the shell that will run the installer. Tell the user what you installed and the verified versions. If setup is still blocked after trying available alternatives, explain the blocker and ask only for the action needed to proceed.
3. Ask the user where to get the Specmatic Enterprise JAR if they haven't already specified a source:
   - repo.specmatic.io (default)
   - a URL, such as an internal Artifactory
   - a file already on this machine
4. Download https://docs.specmatic.io/install-specmatic-enterprise.sh and run it with `bash`, passing `--agentic-setup` and, if needed, one of:
   - `--jar-url=<url>`
   - `--jar-file=<path>`
5. Show the user the next steps the script prints, then stop.

Never ask for passwords or tokens. If the URL needs a login, ask the user to download the JAR themselves and use `--jar-file`.
