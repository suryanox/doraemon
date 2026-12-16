# Doraemon

A personal writing assistant for my iPhone. Paste or dictate some text, tick what you want done
(fix grammar, make it professional, shorter, friendlier, and so on), press the button, and Doraemon
rewrites it with Apple's free on-device model. Nothing leaves the phone.

**Modes**
- **Polish**: fix and reshape text with checkboxes
- **Write email**: turn rough notes into a ready-to-send email
- **Reply**: paste a message you received and get a draft reply

**Options**: fix grammar, clean up dictation, tone, shorter / expand / bullets / TL;DR, action items,
three versions, explain changes, subject ideas, translate, and formats for WhatsApp, LinkedIn, Slack and more.

**Reaching it from anywhere.** iOS doesn't allow floating overlays, so use the Action Button, Back Tap,
Control Center controls, the Share sheet, or an AssistiveTouch custom action that runs a Doraemon Shortcut
(Settings > Accessibility > Touch > AssistiveTouch > Custom Actions).

## Layout

| Folder | What it holds |
|---|---|
| `DoraemonApp` | The app: one screen (`WorkbenchView`), its view model, App Intents |
| `DoraemonControls` | Control Center buttons |
| `DoraemonShare` | Share sheet extension |
| `DoraemonCore` | Swift package: prompts and result parsing (`Domain`), Apple Intelligence + offline demo (`AI`), speech (`Speech`), App Group handoff (`Persistence`) |

Personal project. Not published.

```
make run    # build and launch in the simulator (uses the offline demo, since the simulator has no model)
make test   # run DoraemonCore unit tests
```
