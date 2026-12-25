# Running the agentic setup eval

See [README.md](README.md) for the commands, result files and how it works.

## Before a run

- Run an eval only when the user asks. It uses their Claude and Codex accounts.
- Ask the user to run `sudo evals/agentic-setup/users.sh create`, and wait until they say it's done. It needs their password. Every run needs fresh users, including after a run that failed or was stopped.
- Don't work around the fresh-user check or clean up the users' home folders to reuse them.

## During a run

- Start `run.sh` in the background. When running both agents, start them at the same time.
- Shortly after the start, check that `first.jsonl` is growing and `agent.err` has no errors.
- Don't edit `run.sh` in place during a run, because Bash reads it as it goes. Write a new file and move it over the old one.

## After a run

- Read the evidence and transcripts as well as the scores. Report what each agent installed and from where, what it told the user, and anything it did that `static/agents.md` doesn't ask for.
- Say whether a failure comes from the agent, the instructions or the eval itself. "Could not run" means the agent never worked properly, for example because a login expired, so it isn't a result.
- One run per agent is a small sample. Don't present it as proof.

## Changing the eval

- `run.sh` only collects evidence. Put checks in `score.sh`, which must read nothing but the saved files.
- Test a changed check by breaking the evidence in a copy of a results folder. Only that check should fail.
- Keep the README's results table in step with the checks.
