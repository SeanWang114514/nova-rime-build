# nova-rime-build

Builds `rime.dll` (librime 1.16.0 + librime-lua + librime-octagram + **nova-lm** GPT-2 filter + ggml CPU)
for the Nova / 小狼毫 GPT-2 输入法 on Windows, unattended, on a GitHub-hosted `windows-2022` runner.

Why this repo exists: Windows librime cannot load plugin DLLs, so `nova-lm` has to be compiled *into*
`rime.dll`. `nova-ime/nova-windows` ships `nova\win-setup\setup.bat` + `build.bat` for a local box,
but no CI job that produces `rime.dll`, and the weasel CI fetches a prebuilt librime instead.

## Local change relative to upstream nova-lm

`nova-lm/nova_lm.cc` is `nova-ime/nova-macos@nova` `nova-lm/nova_lm.cc` plus two switches:

* `nova_lm/merge_pronouns` (bool, default `true`).
  `norm()` folds 她/它 into 他 before scoring, so GPT-2 can never vote between 他们/她们/它们.
  Set `false` in the schema to keep the three pronouns distinct (的/地/得 still share a class).
  Debug env override: `NOVA_KEEP_PRONOUNS=1`.
* `nova_lm/learn` + `nova_lm/user_freq` (bool, default `true`).
  Committed Han words are counted in `<user data dir>/nova_lm/user_freq.txt` (`word\tcount`).
  `score()` adds `nova_lm/user_freq_weight` (default `0.25`) × `ln(1+count)` nats, divided by
  `sqrt(word length)`, capped at `nova_lm/user_freq_max` (default `200`) commits per word.
  This lets a word the user keeps choosing win a GPT-2 repick. Digits, emoji and orange blocks
  the user did not pick are excluded. Set `nova_lm/learn: false` to stop recording, or
  `nova_lm/user_freq: false` to keep recording but ignore the bias. Override the file with
  `nova_lm/user_freq_file` (relative to the user data dir, or absolute).

## Usage

1. Actions -> *build-rime-dll* -> Run workflow. First run ~35 min (boost.regex + ggml are cached after).
2. Download artefact `rime-dll-nova-lm`, take `rime.dll`.
3. Stop `WeaselServer.exe`, replace `rime.dll` next to it, start `WeaselServer.exe`, then run `WeaselDeployer.exe /deploy`.
4. `nova_lm/debug` log line `rime_plugins_modules: lua;nova_lm;octagram` in `build-librime.log` is the build success signal.

## Files

| file | role |
| --- | --- |
| `build-rime.bat setup` | 7zr, boost 1.84 (regex only), ggml, librime/lua/octagram/rime-deps, ggml build |
| `build-rime.bat rime` | copies `nova-lm/` into `librime/plugins/nova-lm` and builds/installs `rime.dll` |
| `nova-lm/` | patched plugin sources (`nova_lm.cc`, `tree_lm.h`, `build-win.cmake`) |

Pinned dependency versions are in the `:pins` block of `build-rime.bat` (same SHAs as
`nova-ime/nova-windows` `nova/win-setup/versions.bat`).

`nova-lm` and `nova-ui` are GPL-3.0, (c) the Nova authors; this repo only adds the build wrapper and the
`merge_pronouns` switch.
