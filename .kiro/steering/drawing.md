---
inclusion: always
---

# Drawing rules (every object drawn in code)

These rules apply to every new code-drawn object: cauldron, vial, spoon,
elixir glass, telescope view, warmth gauge, gold seal. The shared helpers live
in `lib/widgets/finale/draw_kit.dart`.

1. **One light source.** The whole game is lit from the top-left, warm in tone.
   The lit side of an object is lighter than its base colour, the opposite
   side is darker.
2. **Gradients, never flat.** A body uses a gradient with at least 2 colour
   stops across its form: linear for flat sides, radial for round bodies.
3. **One specular highlight** on the lit side. Stronger on glass and metal
   (opacity 0.5 to 0.8), weaker on wood and cloth (0.15 to 0.3).
4. **A thin rim.** A thin rim darker than the base colour on the shadow side.
   Glass also gets a thin rim lighter than the base colour on the lit side.
5. **Contact shadow.** An object standing on a surface has a soft dark ellipse
   beneath it and a darker strip where it touches the surface.
6. **Liquids and glows.** A liquid is lighter at its top surface than in its
   body, with a thin bright meniscus line at the top. Glows are additive soft
   radial gradients that fade to fully transparent at the edge, never
   hard-edged circles.
7. **Picture slot.** Every code-drawn object has a slot in
   `assets/data/finale_slots.json` and is wrapped in `SlotArt`, so a picture
   can replace the drawing without code changes.
8. **Check at the largest size.** View each object at its largest displayed
   size on a wide screen (at least 1280 px) and check it against rules 1 to 6
   before its task is marked done.
