# Notes for the Tacit Kit pull request

The date and time fields are built here, apart from the mail code, so they can move to `tacit-kit` as they are.

## What moves

| File | Becomes | Notes |
|---|---|---|
| `segments.js` | `qml/Tacit/Kit/segments.js` | The rules as pure functions; tested by `frontend/tests/segments.test.cjs` |
| `SegmentedField.qml` | `qml/Tacit/Kit/SegmentedField.qml` | The view, in Field's look; its first comment is the spec |
| `DateField.qml` | `qml/Tacit/Kit/DateField.qml` | Parts and mark from the locale's short date format |
| `TimeField.qml` | `qml/Tacit/Kit/TimeField.qml` | `hh:mm` on the 24-hour clock |

To move them, drop the `import Tacit.Kit` line from each file and add the three types to `qmldir`. Then move the tests:
`frontend/tests/segments.test.cjs` and `frontend/tests/tst_date_time_field.qml`. The chooser that uses them,
`frontend/TimeChooser.qml`, stays in the mail app.

## What the fields do

- Typing fills a part and moves on by itself, when the part is full or no further digit could fit (a day of 4 is
  `04`). A mark (`.`, `/`, `:`) finishes a part early.
- Each part keeps the width of its digits in tabular figures, so nothing moves while typing. An empty part shows its
  letters (`dd`). The part the keys go to has a bar under it; a part begun shows its digits and, in the faint ink,
  the letters still to come (`1d`).
- `missing` names the first part not yet whole, so a form can say what is still to type. `order` names the parts
  in words, in the order they are typed ("Day, month and year"); the mail app's chooser shows it under the fields
  while one is being typed in. Its words are English for now and need the kit's translations.
- `error` puts the ring and the bar in the risk ink; the digits stay in the main ink, to be read and put right. On
  some palettes the risk and accent rings look alike, so the form also says what is wrong in words, with the warning
  symbol (the mail app's chooser does).
- `filled` lets a form move on to the next field, and `accepted` is sent on Enter.

## Open points for the kit (from the design council, rounds 0 to 11)

These came up in review of the mail app's Later and Send later surfaces (since taken out of the app; the day-and-time
chooser stays). They belong to kit parts, not to the app.

1. **Menu gutter.** `MenuSurface` indents every line by its check column, even in a menu with no checks and a
   heading. The heading and the lines then have two left edges. Option: no check column when no item has
   `checked`.
2. **Slab next to fields.** A `Slab` is taller (the forward ring's height) and rounder (a pill) than a `Field`
   (36 px, `radius.slab`). In a row of fields with a Slab at the end, the heights and centres differ by a few
   pixels. Option: a Slab size for a field row, at `height.field`.
3. **Notice position.** `Notice` centres itself on the window. In a window with a side list, it sits off the reading
   column, and its width changes with the text. Option: an anchor item to centre on. The mail app puts it in an
   item as wide as the column last used (by pointer, touch or keyboard), so it stands under the list or the
   reader, whichever the action was taken in.
4. **Figures in fields.** The `numbers` cut is Tacit Sans with tabular figures, but reviewers read it as a second
   typeface next to menu times in the main cut: a tabular 1 stands in a wide slot (`1 2.26`). The fields need
   tabular figures so nothing moves while typing; proportional figures in fixed-width parts left the marks uneven.
   Option: a narrower tabular 1 in Tacit Sans, if the face can carry one.
5. **Disabled Slab.** `waiting` is told from an enabled quiet Slab by little more than ink. Reviewers read it as a
   secondary button. Option: the label in the faint ink while waiting.
6. **Popup surface over content.** Menus and the chooser read as part of the text behind them where they cover it.
   Option: a lift (shadow or a surface step) for the overlay colour.
7. **Where a menu opens beside a WordAction.** A WordAction's wash reaches `space.m` past its words, but its item
   ends with the words, so a menu placed at its right edge stands 12 px short of the wash. The mail app works it out
   (`GrammaAction.reach`). Option: a `reach` (or wash geometry) on WordAction for what it opens to line up with.
8. **A menu as wide as what replaces it.** `MenuSurface` draws its lines `lineWidth` wide, whatever the menu's
   width, so a menu cannot be widened to the width of the chooser that takes its place ("Choose a day and time"); the
   left edges then differ (they did by 30 px under Send later). Option: lines that fill the surface's width.
9. **A MenuButton that opens upwards.** `MenuButton` always opens its menu under it, with `expand_more`. An action
   at the foot of a window (as Send later was, beside Send) needs its menu above it, with `expand_less`. A MenuButton
   also has the search field's measures (36 high, 12 before the words, the slab corner on its wash), so beside the
   WordActions of a docked panel (40 high, no space before the words, the row corner) its words stand 12 px off.
   The mail app worked around it with a WordAction and a chevron of its own, and positioned the menu itself. Option:
   an `upward` on MenuButton (chevron and menu above, aligned to its right edge), and its menu's width readable, so a
   form that takes the menu's place (the chooser) can match it.
10. **Filled symbols.** `TacitSymbolsFill.ttf` has no filled `star` (nor `favorite`), so `Symbol { filled: true }`
   draws the outline. The mail list marks a starred mail with it; an outline star reads as a button, not a state.
   Option: the filled forms of the symbols that mark a state (`star`, `favorite`, `flag`) in the fill font.
11. **The focus ring on Tabs.** The ring stands 4 px outside the 32 px tab, so under a row of tabs it crosses the rule
   the marker rests on, and it boxes the marker in with it. Option: the ring inset on the tab (or ending above the
   marker), so ring and rule stay apart.
12. **An ink for the agent.** What an agent made (a drafted reply, its reason) needs to be told from the person's own
   mail under every wallpaper. The mail app draws it in one fixed blue (`agentInk` in `WorkspaceSession.qml`).
   Option: an `agent` ink, that blue moved until Lc 75 on the ground, as the other inks are.
13. **A paperclip.** `attach_file` is drawn as a chain link, which beside a number in a mail list reads as "2 links".
   Option: a paperclip for `attach_file` (and `attachment`), as Material draws it.
14. **A Symbol's height in a layout.** `Symbol` sets `height` to its size, but its `implicitHeight` stays the font's
   line height, so in a RowLayout it makes the row taller than the text beside it. Option: `implicitHeight: size`.

## Translations

The fields' words (`Date`, `Time`, the letters `dd`, `mm`, `yy`, `hh`, the part names and their list in `order`) are
marked with `qsTr`. The mail app's catalogues (`frontend/i18n/gramma_*.ts`, contexts `SegmentedField`, `DateField`,
`TimeField`) carry German, Hindi and Indonesian for now; they move to the kit's catalogues with the fields.
