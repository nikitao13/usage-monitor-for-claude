# About this fork

This is an unofficial fork of [Usage Monitor for Claude](https://github.com/jens-duttke/usage-monitor-for-claude) by Jens Duttke. All credit for the app goes to the original author and its contributors. Use the [upstream repository](https://github.com/jens-duttke/usage-monitor-for-claude) for the official releases, support and bug reports. This fork is not affiliated with or endorsed by upstream.

![Claude-themed detail popup](screenshot.png)

## What this fork changes

- A Claude-themed detail popup: a warm dark palette and restyled layout, in `usage_monitor_for_claude/popup/theme.css` and the popup HTML/JS.
- New default colours for the popup in `settings.py` (the ten colour settings; your own settings still override them).
- Three new locale keys, with tests for the changed popup code.
- A weekly workflow that opens a pull request with new upstream changes. See [UPSTREAM_SYNC.md](UPSTREAM_SYNC.md).

The code is otherwise upstream's. The fork's work lives on the `claude-themed-ui` branch, and `main` follows upstream.

## Licence

MIT, the same as upstream. The original copyright notice (Copyright (c) 2026 Jens Duttke) stays in [LICENSE](LICENSE).
