# Working on this plugin

This is a Claude Code plugin (`retros@claude-code-retros`). It's installed locally via a directory-source marketplace, which means Claude Code copies the plugin into `~/.claude/plugins/cache/claude-code-retros/retros/<version>/` at install time and reads from the cache — **not** from the source directory.

**After modifying any file under `retros/` (commands, hooks, plugin.json, etc.), reinstall the plugin so Claude Code picks up the change:**

```bash
claude plugin uninstall retros@claude-code-retros && \
claude plugin install retros@claude-code-retros
```

Otherwise edits sit in the source dir but don't affect any Claude Code session — `marketplace update` does not refresh plugin contents, and `plugin update` only triggers when the `version` field bumps.

For a clean release-style change, bump `version` in both `.claude-plugin/marketplace.json` and `retros/.claude-plugin/plugin.json`, then `claude plugin update retros@claude-code-retros`.
