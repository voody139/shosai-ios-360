# ShosAI 3.6.0 for iOS

A full iOS build of **ShosAI 3.6.0** — the same interface and the same feature
set as the `com.shos.ai` Android app (versionName `3.6.0`, versionCode `26`),
written in SwiftUI.

The Android APK was taken apart with apktool and jadx to read the real thing
rather than guess: the settings enum, the tool registry, the provider list,
the thinking levels, the settings keys, the prompt and the screen labels.

## Interface

Three tabs, as on Android:

- **Chat** — top bar with status dot, elapsed timer and session title; the
  empty state with the sparkles mark and four hints; transcript with user
  bubbles, assistant blocks, a Thinking block, and collapsible tool blocks
  that show `+` green / `−` red diff lines and Working / Done / Failed.
- **Sessions** — favorites, all sessions, swipe to delete.
- **Settings** — the sections in the APK order: Model provider, Conversation
  length, AI rules, Voice, Screen control, Skills, APK builder, plus
  Environment, Plugins, Prompt and Appearance.

Labels match the 3.6.0 strings: `Ask ShosAI`, `Type a message`,
`New session`, `More models`, `Search models`, `Thinking`, `Working`,
`Done`, `Not chosen`, `Not set`.

## Tools — the 3.6.0 registry, 36 definitions

`Read`, `ReadFiles`, `Write`, `Edit`, `Glob`, `Grep`, `LS`, `Bash`,
`run_command`, the file aliases (`read_file`, `write_file`, `edit_file`,
`glob`, `grep`, `list_dir`, `make_dir`, `delete_path`, `rename_path`,
`move_path`, `copy_path`, `stat`), `TodoWrite`, `WebFetch`, `WebSearch`,
`AskUserQuestion`, `Skill`, `SkillList`, `SkillInstall`, `SkillRemove`,
`VoiceListening`, `ImageStatus`, `GenerateImage`, `EditImage`, `SendImage`,
and `plugin_<id>_call` for every connected MCP server.

`Bash` is a POSIX-subset interpreter over the app sandbox. iOS has no process
spawn, so `pwd`, `ls`, `cat`, `echo`, `mkdir`, `touch`, `rm`, `cp`, `mv`,
`wc`, `head`, `tail`, `grep`, `find` and `date` run in-process, and anything
else reports why it cannot.

## Providers and models

- Providers: `opencode`, `custom`.
- Thinking levels: Low, Medium, High, Extra High — sent as `reasoning_effort`
  on custom endpoints.
- `/models` fetch, grouped by the 13 families from `ModelCatalog` (Claude,
  GPT, Gemini, Grok, GLM, Kimi, Qwen, DeepSeek, MiniMax, MiMo, Muse, Mistral,
  Llama), with search.

## Plugins

MCP over JSON-RPC 2.0: `initialize` + `notifications/initialized`,
`tools/list` with cursor pagination, `tools/call`, the `Mcp-Session-Id`
header, `MCP-Protocol-Version: 2025-06-18`, 401 access-key entry, and both
JSON and SSE responses.

## Voice and appearance

- System ru-RU speech, six languages, speed slider, reaction toggle.
- Theme system / light / dark, six accent colors, Liquid Glass cards with a
  material fallback below iOS 26.

## What iOS cannot carry

Stated in the UI rather than hidden:

| Section | On Android | On iOS |
|---|---|---|
| Screen control | AccessibilityService reads and taps the screen | iOS grants no such access to third-party apps; the section exists for parity and says so |
| APK builder | Java, Gradle and Android SDK run in the app's own prefix | iOS cannot run that toolchain; the section keeps the build service URL and the version readout |
| Images | ONNX models on disk | `ImageStatus` reports that no image model is configured |
| Bash | real shell in a Linux prefix | in-process interpreter over the app sandbox |

## Build

```
xcodegen generate --spec project.yml
xcodebuild -project ShosAI.xcodeproj -scheme ShosAI -configuration Release \
  -sdk iphoneos -destination 'generic/platform=iOS' \
  CODE_SIGNING_ALLOWED=NO build
```

GitHub Actions: `.github/workflows/ios-ipa.yml` on `macos-26` with Xcode 26 —
generates the project with XcodeGen, builds Release, packages
`ShosAI-3.6.0-unsigned.ipa`, uploads it as an artifact and publishes it to the
v3.6.0 release.

The IPA is **not signed**. Sign it with your own Apple Developer certificate
before installing.

Bundle id `com.shos.ai`, version `3.6.0`, build `26`, minimum iOS 17.0.
