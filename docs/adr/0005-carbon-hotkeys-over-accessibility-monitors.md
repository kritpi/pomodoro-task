# Register global hotkeys with RegisterEventHotKey instead of Accessibility event monitors

Phase 1 shipped only an in-panel `.keyboardShortcut(.space)`, which does nothing while the app is unfocused — a real gap for a menu bar utility whose whole point is system-wide control. Phase 2 closes it with four hardcoded global hotkeys:

| Combo | Action |
|---|---|
| `⌥⇧P` | Start/Pause toggle |
| `⌥⇧S` | Skip |
| `⌥⇧R` | Reset |
| `⌥⇧Space` | Toggle the Floating Panel |

There are two ways to claim a system-wide combo on macOS. `NSEvent.addGlobalMonitorForEvents` observes every keystroke in every app and requires the process to be Accessibility-trusted; the app must therefore detect untrusted state (`AXIsProcessTrustedWithOptions`) and walk the user through System Settings. Carbon's `RegisterEventHotKey` instead asks the window server to reserve one specific combo and call back only on that combo — no keystroke observation, and so no permission of any kind.

We chose `RegisterEventHotKey`. The deciding constraint is that this target builds with `ENABLE_APP_SANDBOX = YES`, and a sandboxed process cannot become Accessibility-trusted — there is no entitlement that grants it. The monitor approach would not merely prompt, it would register successfully and then silently never fire, which is the exact failure the permission check was meant to prevent. `RegisterEventHotKey` works unchanged inside the sandbox.

Consequences:

- No Accessibility/Input Monitoring permission prompt exists in the app, because there is nothing to request. Registration failure is instead surfaced from `RegisterEventHotKey`'s own `OSStatus`.
- Carbon Event Manager is an old C API, but it is not deprecated and remains the supported route for global hotkeys; it is what most menu bar apps use. It is quarantined behind a single `HotKeyManager` type so no other file touches Carbon.
- A combo already claimed by macOS or another app fails to register rather than being stolen. Hotkeys are hardcoded in this phase, so the fallback is a logged failure, not a remapping UI.
