# Tasks: rules-and-first-guest
- [x] 1. Wording: "student" -> "apprentice" everywhere (req 0)
- [x] 2. `voices` in `dialogue.json`, `VoiceService`, `AudioService.playOnce(volume:)`, bubbles play the voice (req 1)
- [x] 3. Texts in `crossroads_story.json`, journal entry, speaker anchors (req 2, 3.7)
- [x] 4. Placement data in `crossroads.json` and `GuestLayout` (req 4)
- [x] 5. Code-drawn effects: mist, whirlpool, droplets, path glow (req 2.2, 3.2, 3.4)
- [x] 6. Vodyanoy window with the 360 degree turn and the waiting guest (req 3.4 to 3.6)
- [x] 7. Story flow in `CrossroadsScreen` (req 2, 3)
- [x] 8. Journal "+" for the new entry, once only (req 3.7)
- [x] 9. Debug shortcut to Scene 4 (req 5)
- [x] 10. Tests (req 6)
- [x] 11. `flutter analyze`, `flutter test`, README/steering note (req 6.4)

## After the author's playthrough
- [x] 12. Speech bubbles as one comic-style outline: `bubble_shape.dart` (single Path, tail grows out of the edge, tip on the speaker's face), `bubble_text.dart` (real-font measuring, pages at sentence/word boundaries), bubble height grows with the text; widget test over every `crossroads_story.json` line in English, +30% and +40% length, on landscape and phone portrait
- [x] 13. Vodyanoy waits at the end of the centre road: `guest_wait` x 0.515, y 0.50, size 0.15 in every layout; `faces` for the Dragon and the Keeper; overlap test uses the faces
- [x] 14. Baba Yaga's flight plays `yaga_fly.mp3` (7 s) and fades out with her fade-out; `laugh_witch_cackle` stays her bubble voice
- [x] 15. Storeroom: the satchel card fills the 100 px cell and the check / cross mark is a tap target that takes the item out; widget test
