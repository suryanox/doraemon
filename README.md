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

**Reaching it from anywhere.** iOS doesn't allow floating overlays, so Doraemon comes to you instead:
- **Polish with Doraemon**: select text in any app, tap Share, then *Polish with Doraemon* in the Actions list
  below the row of apps (if it's missing, scroll to the bottom, tap *Edit Actions*, and add it). A sheet polishes
  the text with the changes highlighted. *Replace* hands the result back to the app (some apps swap it in; Safari
  doesn't), and it is always copied too, so you can paste it over your selection.
- **Open in Doraemon**: shown when sharing a web page or link. It opens the app and summarizes the page.
- The Action Button, Back Tap, Control Center controls, or an AssistiveTouch custom action that runs a
  Doraemon Shortcut (Settings > Accessibility > Touch > AssistiveTouch > Custom Actions).

## Layout

| Folder | What it holds |
|---|---|
| `DoraemonApp` | The app: one screen (`WorkbenchView`), its view model, App Intents |
| `DoraemonControls` | Control Center buttons |
| `DoraemonShare` | Share sheet extension that opens links in the app |
| `DoraemonPolish` | Action extension: polish selected text in any app |
| `DoraemonCore` | Swift package: prompts and result parsing (`Domain`), Apple Intelligence + offline demo (`AI`), speech (`Speech`), App Group handoff (`Persistence`) |

Personal project. Not published.

```
make run    # build and launch in the simulator
make test   # run DoraemonCore unit tests
```
