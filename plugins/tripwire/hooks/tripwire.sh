#!/usr/bin/env bash
# tripwire — PreToolUse guard for Claude Code.
# Catches destructive shell commands before they run, prints blast radius, blocks.
# Exit 2 = block (stderr is shown to the agent + user). Exit 0 = allow.
#
# Wire it up in .claude/settings.json:
#   {
#     "hooks": {
#       "PreToolUse": [
#         { "matcher": "Bash",
#           "hooks": [ { "type": "command", "command": "$CLAUDE_PROJECT_DIR/hooks/tripwire.sh" } ] }
#       ]
#     }
#   }

set -euo pipefail

RULES_FILE="${TRIPWIRE_RULES:-${CLAUDE_PROJECT_DIR:-.}/.claude/tripwire.rules}"

payload="$(cat)"

# Pull the command out of the tool input. JSON-aware parsers first (handle
# escaped quotes correctly); naive grep only as a last resort.
extract() { # $1 = key
  if command -v python3 >/dev/null 2>&1; then
    printf '%s' "$payload" | python3 -I -c "import sys,json
try: d=json.load(sys.stdin)
except Exception: sys.exit(0)
print(d.get('$1') or d.get('tool_input',{}).get('$1') or '')"
  elif command -v jq >/dev/null 2>&1; then
    printf '%s' "$payload" | jq -r ".$1 // .tool_input.$1 // empty"
  else
    printf '%s' "$payload" | grep -o "\"$1\"[[:space:]]*:[[:space:]]*\"[^\"]*\"" | head -1 | sed 's/.*:[[:space:]]*"//;s/"$//'
  fi
}
tool="$(extract tool_name)"
cmd="$(extract command)"

[ "$tool" = "Bash" ] || exit 0
[ -n "$cmd" ] || exit 0

# Default danger patterns. Each line: SEVERITY<TAB>REGEX<TAB>WHY
default_rules() {
  cat <<'RULES'
CRITICAL	rm[[:space:]]+(-[a-zA-Z]*[rf][a-zA-Z]*[[:space:]]+)+(/|~|\$HOME|\*|\.[/]?([[:space:]]|$))	recursive delete of a broad path
CRITICAL	git[[:space:]]+push([[:space:]].*)?[[:space:]]--force([[:space:]]|$)	force push overwrites remote history
CRITICAL	git[[:space:]]+push([[:space:]].*)?[[:space:]]-f([[:space:]]|$)	force push overwrites remote history
CRITICAL	git[[:space:]]+reset[[:space:]]+--hard	discards all uncommitted work
CRITICAL	DROP[[:space:]]+(TABLE|DATABASE|SCHEMA)	drops a database object
CRITICAL	TRUNCATE[[:space:]]+TABLE	wipes every row in a table
CRITICAL	DELETE[[:space:]]+FROM[[:space:]]+[a-zA-Z0-9_."`]+[[:space:]]*("|;|\\|$)	DELETE with no WHERE clause
HIGH	git[[:space:]]+clean[[:space:]]+-[a-z]*f	deletes untracked files for good
HIGH	chmod[[:space:]]+-R[[:space:]]+777	world-writable, recursive
HIGH	mkfs\.	formats a filesystem
HIGH	dd[[:space:]]+if=.*of=/dev/	raw write to a device
HIGH	>[[:space:]]*/dev/sd	raw write to a disk
HIGH	curl[[:space:]].*\|[[:space:]]*(sudo[[:space:]]+)?(bash|sh)	pipes remote script straight into a shell
HIGH	wget[[:space:]].*\|[[:space:]]*(sudo[[:space:]]+)?(bash|sh)	pipes remote script straight into a shell
MED	npm[[:space:]]+publish	publishes a package to the registry
MED	docker[[:space:]]+system[[:space:]]+prune[[:space:]]+.*-a	removes all unused images/containers
RULES
}

match_rules() {
  if [ -f "$RULES_FILE" ]; then
    grep -v '^[[:space:]]*#' "$RULES_FILE" | grep -v '^[[:space:]]*$'
  else
    default_rules
  fi
}

hit_sev=""; hit_why=""
while IFS=$'\t' read -r sev regex why; do
  [ -n "${regex:-}" ] || continue
  if printf '%s' "$cmd" | grep -Eiq -- "$regex"; then
    hit_sev="$sev"; hit_why="$why"
    break
  fi
done < <(match_rules)

[ -n "$hit_sev" ] || exit 0

# Allowlist escape hatch: a leading "# tripwire:ok" comment lets it through.
if printf '%s' "$cmd" | grep -q '# *tripwire:ok'; then
  exit 0
fi

{
  echo "──────────────────────────────────────────────"
  echo " 🧨 TRIPWIRE [$hit_sev] blocked a destructive command"
  echo "──────────────────────────────────────────────"
  echo " command : $cmd"
  echo " why     : $hit_why"
  echo ""
  echo " This is irreversible or outward-facing. tripwire stopped it."
  echo " If you truly mean it, re-run with a trailing:  # tripwire:ok"
  echo "──────────────────────────────────────────────"
} >&2

exit 2
