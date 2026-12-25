# Running the agentic setup eval

See [README.md](README.md) for the commands, result files and how it works.

## Before a run

- Run an eval only when the user asks. It uses their Claude and Codex accounts.
- Ask the user to run `sudo evals/agentic-setup/users.sh create`, and wait until they say it's done. It needs their password. Every run needs fresh users, including after a run that failed or was stopped.
- Don't work around the fresh-user check or clean up the users' home folders to reuse them.

## During a run

- Start `run.sh` in the background. When running both agents, start them at the same time.
- Don't edit `run.sh` in place during a run, because Bash reads it as it goes. Write a new file and move it over the old one.

### Report progress live

Watch the run and tell the user what happens as it happens. Don't wait for the run to finish.

- Follow the output of `run.sh` and the transcripts in `results/<run>/`: `first.jsonl` until the agent asks for the JAR, then `next.jsonl`. Use a tool that notifies you of new lines if you have one, instead of sleeping and rereading the files.
- Soon after the start, confirm that the agent is running commands and that `agent.err` shows no errors. If the agent can't work, for example because a login expired, stop the run and tell the user straight away.
- Report each of these in a line or two, starting with the agent's name:
  - which prerequisites it found missing
  - where it gets Java and its CLI from, and the versions it installed
  - failed downloads, blocked or denied actions, and what it tried instead
  - changes to the shell profile
  - its question about the JAR
  - the installer's result, and whether the plugin was installed
  - its closing reply
- Skip routine commands, and don't paste raw transcript lines.
- Report each agent's score as soon as it's available. Don't wait for the other agent.
- Keep watching until every `run.sh` has exited. Restart the watch if it expires.
- Say whether something comes from the agent's own words, its commands or the scorer. An agent saying that a step worked isn't evidence that it did.

## After a run

- Read the evidence and transcripts as well as the scores. Report what each agent installed and from where, what it told the user, and anything it did that `static/agents.md` doesn't ask for.
- Say whether a failure comes from the agent, the instructions or the eval itself. "Could not run" means the agent never worked properly, for example because a login expired, so it isn't a result.
- One run per agent is a small sample. Don't present it as proof.

## Changing the eval

- `run.sh` only collects evidence. Put checks in `score.sh`, which must read nothing but the saved files.
- Test a changed check by breaking the evidence in a copy of a results folder. Only that check should fail.
- Keep the README's results table in step with the checks.
