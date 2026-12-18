# Syncing with Upstream

This fork carries a custom popup theme on top of [jens-duttke/usage-monitor-for-claude](https://github.com/jens-duttke/usage-monitor-for-claude). This page is the routine for pulling in upstream releases. All commands are PowerShell, run from the repository root.

## 1. Remotes

| Remote | URL |
|---|---|
| `origin` | `git@github.com:nikitao13/usage-monitor-for-claude.git` (this fork) |
| `upstream` | `git@github.com:jens-duttke/usage-monitor-for-claude.git` |

Check:

```powershell
git remote -v
```

On a fresh clone only `origin` exists. Add `upstream`:

```powershell
git remote add upstream git@github.com:jens-duttke/usage-monitor-for-claude.git
```

Make `main` track upstream:

```powershell
git branch --set-upstream-to=upstream/main main
```

## 2. Branches

- `main` mirrors `upstream/main` exactly. Never commit fork work to it. It only ever moves by fast-forward.
- `claude-themed-ui` holds the custom UI and the other intentional fork changes. Build and publish from this branch.
- Keep upstream changes and fork changes in separate steps: update `main` first, review it, then merge it into `claude-themed-ui`.
- Use `git merge`, not `git rebase`, on `claude-themed-ui`. The branch is published, and a rebase rewrites its history.

## 3. Fetch and inspect upstream

```powershell
git fetch upstream --tags
```

Count the new commits:

```powershell
git rev-list --count main..upstream/main
```

List them:

```powershell
git log --oneline main..upstream/main
```

Diff stats:

```powershell
git diff --stat main upstream/main
```

List upstream releases:

```powershell
gh release list -R jens-duttke/usage-monitor-for-claude
```

Read what changed in the changelog:

```powershell
git diff main upstream/main -- CHANGELOG.md
```

## 4. Security review before merging

This app handles Claude credentials. Read every upstream change in these areas before it reaches `main`:

- `usage_monitor_for_claude/api.py` - the only module that handles credentials and network calls
- `usage_monitor_for_claude/cache.py` - token handling and refresh logic
- `usage_monitor_for_claude/claude_cli.py` - the token refresh via the Claude CLI
- `usage_monitor_for_claude/instance_id.py` - config directory resolution
- anything that reads or writes credentials
- `requirements.txt` - new or changed dependencies
- `usage_monitor_for_claude.spec` and `build.py` - what goes into the EXE
- `.github/workflows/` - CI and publishing

Look for: new network destinations (the app should only talk to `api.anthropic.com`), credentials logged or sent anywhere new, new dependencies, `eval`/`exec`/dynamic imports, obfuscated strings, and new files the app writes.

List changed files in those paths:

```powershell
git diff --stat main upstream/main -- usage_monitor_for_claude/api.py usage_monitor_for_claude/cache.py usage_monitor_for_claude/claude_cli.py usage_monitor_for_claude/instance_id.py requirements.txt usage_monitor_for_claude.spec build.py .github/workflows
```

Read the actual changes:

```powershell
git log -p main..upstream/main -- usage_monitor_for_claude/api.py usage_monitor_for_claude/cache.py usage_monitor_for_claude/claude_cli.py usage_monitor_for_claude/instance_id.py requirements.txt usage_monitor_for_claude.spec build.py .github/workflows
```

If anything looks wrong, stop and do not update `main`.

## 5. Update main

```powershell
git switch main
```

```powershell
git merge --ff-only upstream/main
```

```powershell
git push origin main
```

If the fast-forward is refused, `main` has a local commit. Move that work to `claude-themed-ui` before continuing.

## 6. Merge into claude-themed-ui

```powershell
git switch claude-themed-ui
```

```powershell
git merge main
```

If git reports conflicts, list the conflicted files:

```powershell
git diff --name-only --diff-filter=U
```

Check progress:

```powershell
git status
```

To give up and return to the state before the merge:

```powershell
git merge --abort
```

Files this fork changes, and how to resolve each:

| File | Resolution |
|---|---|
| `usage_monitor_for_claude/popup/theme.css` | Fork-only file. It does not conflict. |
| `usage_monitor_for_claude/popup/popup.html` | Keep upstream's logic and markup, then re-apply the fork's additions. |
| `usage_monitor_for_claude/popup/popup.js` | Keep upstream's logic, then re-apply the fork's additions. |
| `usage_monitor_for_claude/popup/dev.html` | Keep upstream's version, then re-apply the fork's additions. |
| `usage_monitor_for_claude/popup.py` | Keep upstream's changes, then re-apply the fork's additions. |
| `usage_monitor_for_claude/settings.py` | Keep upstream's changes, then re-apply the 10 default colours. Only the default colours differ. |
| `locale/*.json` | Keep both sides' keys. The fork adds 3 keys after `popup_title`. |
| `usage_monitor_for_claude.spec` | Keep upstream's changes and keep `theme.css` in `datas`. |
| `tests/test_popup.py`, `tests/test_popup_js.py` | Keep upstream's tests, then re-apply the fork's test changes. |
| `README.md` | Keep upstream's version, then re-add the fork note (the `[!NOTE]` block under the title). |
| `screenshot.png` | Keep the fork's version (`git checkout --ours screenshot.png`, then `git add` it). |
| `UPSTREAM_SYNC.md`, `FORK.md` | Fork-only files. They do not conflict. |

`usage_monitor_for_claude/popup/popup.css` is deliberately untouched. Take upstream's version if it ever conflicts.

After resolving a file, stage it:

```powershell
git add <file>
```

When no conflicts remain, finish the merge:

```powershell
git commit
```

## 7. Test and rebuild

Activate the virtual environment:

```powershell
.\.venv\Scripts\Activate.ps1
```

Install dependencies (picks up any upstream change):

```powershell
pip install -r requirements.txt
```

The JS tests need node on PATH. Make sure it is, for example:

```powershell
$env:PATH = "C:\code\node.js;$env:PATH"
```

Run the tests:

```powershell
python -m unittest discover -s tests
```

A `test_verbose` symlink error can appear in this environment. If it appears, check that it also happens on `main` before treating it as a regression.

Preview the popup in a browser:

```powershell
python -m http.server 8080 --bind 127.0.0.1
```

Then open <http://127.0.0.1:8080/usage_monitor_for_claude/popup/dev.html>.

Build the EXE:

```powershell
python build.py
```

The result is `dist\UsageMonitorForClaude.exe`. It is unsigned unless a `signing.env` exists beside `build.py`. Run it and check the popup:

```powershell
.\dist\UsageMonitorForClaude.exe
```

Publish the result (the first push adds `-u` so later pushes need no arguments):

```powershell
git push -u origin claude-themed-ui
```

## 8. Dependencies

Turn on Dependabot alerts and Dependabot security updates for the fork (GitHub > Settings > Code security). Review these separately from upstream source changes.

`requirements.txt` is unpinned, so every rebuild installs the newest versions. Before building:

```powershell
pip list --outdated
```

## 9. GitHub Actions

GitHub disables Actions on new forks. Leave upstream's workflows (`stale`, `winget`, `winget-watch`) disabled. They publish to WinGet and watch upstream's package, and are not meant for this fork.

The one workflow that runs here is `upstream-sync.yml` (script: `.github/scripts/upstream-sync.sh`). Every Monday 06:00 UTC, and on demand from the Actions tab, it fetches upstream and:

- does nothing if `claude-themed-ui` already contains upstream's tip;
- otherwise merges `upstream/main` into a new `sync/upstream-<sha>` branch and opens a PR into `claude-themed-ui`. The PR title starts with `[security review]` when the merge touches the files listed in section 4;
- if the merge conflicts, files an issue listing the conflicted files instead. Resolve it by hand with section 6;
- once `claude-themed-ui` contains upstream's tip, fast-forwards `main` to it on the next run. So `main` trails upstream until you have merged the sync PR, which keeps section 4's "review before `main` moves" rule.

The workflow lives on `claude-themed-ui`, which is the fork's default branch, because scheduled workflows only run from the default branch. A merge that changes `.github/workflows/` cannot be pushed with the workflow token, so the job files an issue and you merge it by hand. The sync PR is never merged automatically.

Setup, once: Actions tab > enable Actions, then disable `stale`, `winget` and `winget-watch`; Settings > Actions > General > tick "Allow GitHub Actions to create and approve pull requests". GitHub pauses scheduled workflows after 60 days without repository activity, so check the Actions tab now and then.

## 10. Licence

The project is MIT licensed. Keep the `LICENSE` file and the copyright notice in the fork and in anything you distribute.
