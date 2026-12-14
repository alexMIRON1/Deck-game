#!/usr/bin/env bash
# Runs after every Bash command (and GitHub pull request tool) Claude runs. If that command opened a pull request,
# remind Claude to get a fresh review, as CLAUDE.md asks. Prints nothing otherwise.
input="$(cat)"
if printf '%s' "$input" | grep -qE '"tool_name": *"mcp__[^"]*(create_pull_request|pull_request_create)' \
	|| printf '%s' "$input" | grep -qE 'gh pr create' \
	|| { printf '%s' "$input" | grep -qE 'repos/[^ "]+/pulls([ "?]|$)' \
		&& printf '%s' "$input" | grep -qE '(-X|--method) POST|-f title=|--field title='; }; then
	cat <<'JSON'
{"hookSpecificOutput":{"hookEventName":"PostToolUse","additionalContext":"A pull request was just opened. Per CLAUDE.md, if not already done for this branch: run tools/check_rules.sh, then spawn a fresh review subagent (not the one that wrote the code) on the branch diff, using the godot-prompter:godot-code-review skill if installed. Fix real findings and report what was reviewed, found, changed and left open."}}
JSON
fi
exit 0
