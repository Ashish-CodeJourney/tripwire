# 🧨 tripwire

**A kill switch for your coding agent.** One hook that catches destructive shell commands — `rm -rf /`, `git push --force`, `DROP TABLE`, `git reset --hard`, `curl | bash` — *before* they run, shows you the blast radius, and blocks them.

Built for the age of autonomous agents. You let Claude Code (or any agent that runs shell commands) work on its own branch, PRs only, overnight. tripwire is the seatbelt.

```
──────────────────────────────────────────────
 🧨 TRIPWIRE [CRITICAL] blocked a destructive command
──────────────────────────────────────────────
 command : git push --force origin main
 why     : force push overwrites remote history

 This is irreversible or outward-facing. tripwire stopped it.
 If you truly mean it, re-run with a trailing:  # tripwire:ok
──────────────────────────────────────────────
```

## Why

Agents are confident. Confidence + `rm -rf` + no human in the loop = gone. tripwire adds a deterministic gate that doesn't depend on the model behaving. It runs as a Claude Code **PreToolUse hook**: exit code 2 blocks the command and hands the reason back to the agent, which then picks a safer path.

## Install (30 seconds)

```bash
git clone https://github.com/<you>/tripwire
cp -r tripwire/hooks  your-project/
cp -r tripwire/.claude your-project/   # settings.json + tripwire.rules
chmod +x your-project/hooks/tripwire.sh
```

That's it. Next time your agent reaches for something destructive, tripwire catches it.

## How it works

- Hooks into `PreToolUse` on the `Bash` tool.
- Reads the command, matches it against a rules list (regex + severity + reason).
- No match → silent, exit 0, agent proceeds.
- Match → prints blast radius to stderr, exit 2, command blocked.
- **Escape hatch:** append `# tripwire:ok` to a command you genuinely mean. Explicit, auditable, no config edit.

Zero dependencies. Pure bash. Uses `python3` or `jq` to parse the hook payload if present, falls back to grep.

## Customize

Edit `.claude/tripwire.rules` — one rule per line, TAB-separated:

```
SEVERITY<TAB>EXTENDED_REGEX<TAB>WHY
```

Delete the file to use the built-in defaults. Set `TRIPWIRE_RULES=/path` to point elsewhere.

## What it catches out of the box

| Severity | Pattern |
|----------|---------|
| CRITICAL | `rm -rf` on broad paths, `git push --force`, `git reset --hard`, `DROP TABLE/DATABASE`, `TRUNCATE`, `DELETE` with no `WHERE` |
| HIGH | `git clean -f`, `chmod -R 777`, `mkfs`, `dd of=/dev/…`, `curl\|bash`, `wget\|sh` |
| MED | `npm publish`, `docker system prune -a` |

## License

MIT. Do whatever. Stars appreciated. 🧨
