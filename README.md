# 🧨 tripwire

<p align="center"><img src="assets/hero.svg?v=3" alt="tripwire blocking rm -rf /" width="680"></p>

[![ci](https://github.com/Ashish-CodeJourney/tripwire/actions/workflows/ci.yml/badge.svg)](https://github.com/Ashish-CodeJourney/tripwire/actions/workflows/ci.yml)
![license](https://img.shields.io/badge/license-MIT-black)
![deps](https://img.shields.io/badge/dependencies-0-black)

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

## Install

### As a Claude Code plugin (recommended)

One step (Claude Code 2.1.275+):

```
/plugin install tripwire --marketplace Ashish-CodeJourney/tripwire
```

Or two steps:

```
/plugin marketplace add Ashish-CodeJourney/tripwire
/plugin install tripwire@tripwire
```

Start a new session (or `/reload-plugins`). Done — every agent in every project now has the seatbelt.

### Manual (copy into one project)

```bash
git clone https://github.com/Ashish-CodeJourney/tripwire
cp -r tripwire/plugins/tripwire/hooks your-project/
cp    tripwire/.claude/settings.json  your-project/.claude/
chmod +x your-project/hooks/tripwire.sh
# edit settings.json to point at hooks/tripwire.sh
```

Next time your agent reaches for something destructive, tripwire catches it.

## How it works

- Hooks into `PreToolUse` on the `Bash` tool.
- Reads the command, matches it against a rules list (regex + severity + reason).
- No match → silent, exit 0, agent proceeds.
- Match → prints blast radius to stderr, exit 2, command blocked.
- **Escape hatch:** append `# tripwire:ok` to a command you genuinely mean. Explicit, auditable, no config edit.

Zero dependencies. Pure bash. Uses `python3` or `jq` to parse the hook payload if present, falls back to grep.

## Customize

Edit `plugins/tripwire/rules/tripwire.rules` (or drop a `.claude/tripwire.rules` in your project, or set `TRIPWIRE_RULES=/path`) — one rule per line, TAB-separated:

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

## Develop / test

```bash
./test.sh   # 26 behavior tests: blocks the dangerous, allows the ordinary
./demo.sh   # pretty walkthrough — record this for a launch GIF
```

CI runs the suite + validates every manifest on each push.

## Layout

```
.claude-plugin/marketplace.json    # so /plugin marketplace add works
plugins/tripwire/
  ├── .claude-plugin/plugin.json
  └── hooks/
      ├── hooks.json               # registers the PreToolUse hook
      └── tripwire.sh              # the guard
  └── rules/tripwire.rules         # editable default rules
```

## License

MIT. Do whatever. Stars appreciated. 🧨
