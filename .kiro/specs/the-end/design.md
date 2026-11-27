# Design: the-end
- `lib/widgets/finale/download_service*.dart`: `DownloadService.save(fileName, dataUrl)`. Web: the data URL becomes a Blob, a hidden `<a download>` is clicked and removed (no pop-up, no network), a 250 ms pause keeps several files apart. Stub: false.
- `lib/widgets/academy/print_save_row.dart`: `GoldButton` (min 44 x 44, label shrinks to fit) and `PrintSaveRow`. `CardTable` places the rows (`_actionRow`: under the label, clamped inside the screen) and has `onSave`, `onSheetPrint`, `onSheetSave`.
- `lib/widgets/academy/treasures_plate.dart`: the plate is laid out at a design width (380 one column, 820 two columns on a wide low screen) and scaled as a whole with `FittedBox`, so nothing is cut at 390 x 844, 844 x 390 or 1280 x 800. The frame is the public `GoldFrame` of `recipe_card_view.dart`.
- `AcademyReturnScreen`: `saver` (like `printer`), `_farewell` (once, then a 2 s `PausableTimer` after the bubble closes), `_imDone`, `_saveRecipe/_saveCards/_saveAll/_printAll`, `_guarded` (one capture at a time), `_messageKey` (print and save notes).
- `lib/screens/the_end_screen.dart`, `lib/data/the_end_config.dart`, `assets/data/the_end.json`: phases video, scroll, collapse, point, ending. The manuscript box uses `CoverMapper`, intersected with the screen, in a `FittedBox(scaleDown)`. Each line is revealed by a moving `ShaderMask`. The collapse is `Transform.scale` + `Transform.rotate` + `ColorFiltered`. The point is a `CustomPainter` (additive radial glow).
- Route `Routes.theEnd`. New asset folder `assets/images/the_end/` in `pubspec.yaml`.
## Changes of 27 November
- `TheEndConfig.wordEnds(line)`: the index after each word (`\S+`), so a typed prefix is always the start of the line itself. `lineEndMs(shown, i)` and `writingFor(shown)` time the typing from the lines actually shown (translated), not the English ones.
- `the_end_screen.dart`: the typewriter replaces the `ShaderMask` reveal; the quill loop uses `AudioService.loopLayer` / `stopLayerLoop`.
- `title_screen.dart`: a `FrameAnimation` of the cover frames over the cover; the buttons sit in an `AnimatedOpacity` that keeps their layout.
