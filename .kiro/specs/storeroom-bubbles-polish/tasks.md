# Tasks: storeroom-bubbles-polish

- [x] 1. Data: `storeroom.json`, `image_anchors.json` (+ `tool/measure_wick.py`), `pauses_ms` and speaker rims/face in JSON (req 1.8, 3.1, 4.1, 2.1)
- [x] 2. `StoreroomState` (pure) (req 1.4–1.9)
- [x] 3. Storeroom window, satchel card badge and hint, remove the big satchel and loose items (req 1.1–1.7)
- [x] 4. Academy and book: Continue follows the storeroom check live; returning visit (req 1.7, 1.9)
- [x] 5. `bubble_layout.dart`: reading time and layout engine (req 2.4, 2.5)
- [x] 6. Frosted `BubbleStage`, player bubble with book emblem, no strip (req 2.1–2.6)
- [x] 7. Pauses in the intro (req 3)
- [x] 8. Wick mapping, `CandleTimer` and hands candle fix, lighting spark + growing flame (req 4)
- [x] 9. Plaques collapse; scroll panel placement (req 5)
- [x] 10. Baba Yaga flight step with cackle (req 6)
- [x] 11. Points overlay (req 7)
- [x] 12. Tests (req 8)
- [x] 13. `flutter analyze`, `flutter test`, `flutter build web --release --base-href /hex-and-herb/` (req 8.3)
- [x] 14. Manual playthrough in Chrome (laptop and phone portrait) by the author
  - Done by the author in her test plays (recorded); issues found there went into later specs and the build log.
- [x] 15. Second playthrough fixes: flame and picture in one `AspectRatio` box (`WickFlame`, `ImageWithFlame`), wick placed by fraction; hands candle and timer candle use it; widget test (flame within 3 px of the wick on several screen sizes)
- [x] 16. Spell plaques as frosted glass (silver rim, gold glow and fly-up when right, red flash and shake when wrong)
- [x] 17. Winnable spell: candle 60 s, wrong tap costs 3 s; reminder is a thin glass strip at the top; phone portrait puts the candle and scroll button above the plaque area
- [x] 18. Storeroom: whole card is the tap target, 400 ms same-item guard (`StoreroomState.tap`), check or cross on every satchel item
- [x] 19. Tests: storeroom guard property test, window test, updated spell game and strip tests; `flutter analyze` and `flutter test` green

