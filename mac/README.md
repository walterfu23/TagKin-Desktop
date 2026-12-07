# Mac routine scripts (`tagkin-desktop`)

Thin wrappers for common Flutter operations on macOS. Each script ensures the Flutter SDK is on `PATH` and `cd`s to the desktop repo root via `_env.sh`. A parallel PowerShell set for Windows lives in [`../win/`](../win/) at identical numbers.

**Prefer running from this directory** (`TagKin-Desktop/mac/`) so tab-completion finds scripts quickly:

```bash
cd /path/to/TagKin-Desktop/mac
./101_setup.sh
```

Do **not** run `_env.sh` — it is sourced by the numbered scripts.

## Numbering bands

| Band | Purpose |
|------|---------|
| **11-49** | All-inclusive **ops** (run the app, multi-step helpers) |
| **51-99** | All-inclusive **tests** |
| **101+** | Regular single-purpose scripts (setup, codegen, analyze, per-subsystem bars) |

## Naming: subsystem test scripts

Subsystem regression entry points use **`NNN_test_dN.sh`** (`d0`, `d1`, … `d13`) in the **101+** band, matching the desktop subsystems in [`../../TagKin/Docs/Desktop_Subsystems_v1.md`](../../TagKin/Docs/Desktop_Subsystems_v1.md). Keep the `mac/*.sh` and `win/*.ps1` sets at identical numbers. Examples: `106_test_d0.sh`, `107_test_d1.sh`, `117_test_d12.sh`, `121_test_d11.sh`, `123_test_d13.sh`.

Do **not** reuse the API `sN` ids (those are the `tagkin` repo's `TagKin/mac/`); desktop bars are `dN`.

Unit and widget `flutter test` runs go through `tagkin_flutter_test` in `_env.sh`. That fails the bar when a desktop row in `TagKin/Docs/spec_requirements.json` was part of the run and did not pass. A filtered bar only checks rows under the paths it ran.

## Scripts

| Script | When |
|--------|------|
| [`101_setup.sh`](./101_setup.sh) | First clone (or after a toolchain change): `flutter pub get` + contract codegen + fetch bundled ffmpeg. |
| [`102_codegen.sh`](./102_codegen.sh) | After the shared `@tagkin/contract` OpenAPI changes — regenerate Dart models. |
| [`119_fetch_face_models.sh`](./119_fetch_face_models.sh) | Download InsightFace ONNX weights for cross-photo person linking (optional; large). |
| [`120_branding.sh`](./120_branding.sh) | After changing `branding/branding.yaml` or `branding/icon_*.png` — regenerate the user-facing name and app icons. Then relaunch (`./11_dev.sh`). |
| [`103_clerk-env.sh`](./103_clerk-env.sh) | Interactive Clerk publishable-key + API URL into `.env` (D1; never secret key). |
| [`104_analyze.sh`](./104_analyze.sh) | Static analysis bar (`flutter analyze`). |
| [`105_fetch_ffmpeg.sh`](./105_fetch_ffmpeg.sh) | Download/copy ffmpeg+ffprobe into `third_party/ffmpeg/macos/` for embedding in the `.app` (D4; end users never install ffmpeg). |
| [`118_clear_secure_store.sh`](./118_clear_secure_store.sh) | Delete `session.json` and leftover Keychain items for `tagkin.desktop.secure` (D1; force a clean sign-in). |
| [`122_wipe_Devtime.sh`](./122_wipe_Devtime.sh) | **Devtime only.** Wipe `session.json`, collections, prefs, bookmarks, and leftover Keychain items (`CONFIRM=1`). Pair with `TagKin/mac/122_wipe_Devtime.sh` for Postgres. Does not delete media or face models. |
| [`11_dev.sh`](./11_dev.sh) | Keep the saved session, lsregister the debug app (Safari Allow for `tagkindesktop://`), then run on macOS. A clean sign-in is `./118_clear_secure_store.sh` first. |
| [`12_person_link_loop.sh`](./12_person_link_loop.sh) | Ops: delete suggested persons → re-analyze item ids → who-face link; repeat until Persons consolidate (max 20). Needs `TAGKIN_API_TOKEN` + `TAGKIN_LOOP_ITEM_IDS`. Use photos that have not finished analyze; a tagged photo no longer keeps a readable remote file. |
| [`51_test_all.sh`](./51_test_all.sh) | All completed desktop subsystem bars in order (`106_test_d0`, `107_test_d1`, `108_test_d2`, …). Before a PR. |
| [`106_test_d0.sh`](./106_test_d0.sh) | D0 Foundation regression bar alone. |
| [`107_test_d1.sh`](./107_test_d1.sh) | D1 Auth & Account regression bar alone. |
| [`108_test_d2.sh`](./108_test_d2.sh) | D2 Library & Item Registry regression bar alone. |
| [`109_test_d3.sh`](./109_test_d3.sh) | D3 Local Folder Ingest & Batch regression bar alone. |
| [`110_test_d4.sh`](./110_test_d4.sh) | D4 Client Pre-pass regression bar alone. |
| [`111_test_d6.sh`](./111_test_d6.sh) | D6 Cost & Usage Surface regression bar alone. |
| [`112_test_d5.sh`](./112_test_d5.sh) | D5 Ingest Upload & Grants regression bar alone. |
| [`113_test_d7.sh`](./113_test_d7.sh) | D7 Tagging & Jobs Lifecycle regression bar alone. |
| [`114_test_d8.sh`](./114_test_d8.sh) | D8 Review UI (item detail + key-period scrub) regression bar alone. |
| [`115_test_d9.sh`](./115_test_d9.sh) | D9 Person Linking UI regression bar alone. |
| [`116_test_d10.sh`](./116_test_d10.sh) | D10 Knowledge Corrections & Comments UI regression bar alone. |
| [`117_test_d12.sh`](./117_test_d12.sh) | D12 Per-screen Undo/Redo regression bar alone. |
| [`121_test_d11.sh`](./121_test_d11.sh) | D11 Packaging / client version / Update required regression bar alone. |
| [`123_test_d13.sh`](./123_test_d13.sh) | D13 Item List Export regression bar alone. |

## Expected macOS test messages

The bars that run `integration_test/` on macOS print two notices that are **not** failures; the scripts say so before each run:

- `Failed to foreground app; open returned 1` (red) — Flutter could not bring the test app to the front. The run continues.
- A Swift Package Manager notice listing plugins such as `window_manager` — third-party plugins have not adopted it yet.

Judge a run by `All tests passed!`, the `==> Dn regression complete` line, and the exit code.

## Pick up a code change

After an agent or local edit, load the new code before verifying in the UI:

| What changed | What to do |
|--------------|------------|
| Dart/UI only, and `./11_dev.sh` is already running | In that Flutter terminal, press **`R`** (hot restart). `r` (hot reload) is often enough for small widget tweaks; prefer **`R`** after controller/navigation/label changes. |
| App not running, or native / plugin / asset / `.env` change | `./11_dev.sh` (full relaunch). |
| Shared OpenAPI / `@tagkin/contract` | `./102_codegen.sh`, then hot restart or `./11_dev.sh`. |
| User-facing name or app icons (`branding/`) | `./120_branding.sh`, then **quit and** `./11_dev.sh` (not hot restart). Operator GUI: `TagKin/mac/131_branding-admin.sh` then `./130_admin-tool.sh`. |
| API / DB (in `tagkin`) | Restart the API stack from `TagKin/mac/` (`./11_dev-stack.sh`, which calls `./12` first), then pick up desktop as above. |

## Example flows

**First clone:** `101_setup.sh` → `103_clerk-env.sh` (live sign-in) → `51_test_all.sh` → `11_dev.sh`.

**After a contract change:** `102_codegen.sh` → `106_test_d0.sh` (codegen determinism + parity) → `51_test_all.sh`.

**Auth only:** `107_test_d1.sh` (mocked; no live Clerk required).

**Library only:** `108_test_d2.sh` (mocked items API; no live network required).

## GitHub Actions run history

`prune-runs` (weekly Sunday 06:00 UTC, or **Actions → prune-runs → Run workflow**) keeps the 5 newest runs per workflow and deletes the rest. In-progress runs are left alone. Artifact/log retention is a separate repo setting.
**Person-link consolidation loop** (API up, face models fetched, 3 photo item ids):

```bash
export TAGKIN_API_TOKEN='…'   # Bearer from a signed-in session — do not commit
export TAGKIN_LOOP_ITEM_IDS='uuid1,uuid2,uuid3'
./12_person_link_loop.sh
```
