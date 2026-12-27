# Keyboard and accessibility

## Keyboard

| Keys | Action |
|---|---|
| <kbd>/</kbd> or <kbd>Ctrl</kbd>+<kbd>F</kbd> (<kbd>⌘</kbd>+<kbd>F</kbd>) | Jump to the search of the Dex |
| <kbd>Tab</kbd>, <kbd>Shift</kbd>+<kbd>Tab</kbd> | Next or previous control |
| <kbd>Enter</kbd> or <kbd>Space</kbd> | Open or switch |
| <kbd>Esc</kbd> | Close a dialog or sheet |

In wide windows the list stays next to the page, so you can move through the Pokédex without
going back.

## Screen readers

Buttons, marks and stat bars have spoken labels, and colours are never the only signal: types
carry their name, marks a symbol. Automated tests check labels, contrast and the size of tap
targets in light and dark mode.

Long-pressing a Pokémon in the list is only a shortcut; the heart button on its page does the same.

## Read aloud

The speaker on the Pokémon page uses the speech output of your system; nothing is downloaded.

| System | Speech output |
|---|---|
| Windows, macOS, iOS | Built in |
| Android | The engine set in the system; without Google services for example RHVoice or eSpeak NG |
| Linux | Speech Dispatcher or eSpeak NG |

If the button is disabled, no engine was found.

## Text size, motion and colour

- The app follows the text size of your system.
- With “reduce motion” switched on in the system, animations are left out; the app has its own switch for it under More.
- Light and dark mode follow the system or your choice under More.
