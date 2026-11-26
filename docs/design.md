# Design direction

Product: a journey planner for people travelling on Maharashtra state buses.
Character: calm, familiar, considerate.
World: bus routes, green hills and daylight through a bus window.
Moments: one original bus-and-road vignette; soft green booking guidance.
Signature: the route line and its departure/destination markers.

The workspace initially contained no interface to audit. No visual claims about the original APK screens are made from static analysis. The first implementation avoids gradient surfaces, decorative badges, emoji icons, unverified prices and fake seat availability.

Spacing uses a 4 px scale; page edges are 24 px and card padding is 20 px. Most content is neutral; deep orange identifies the primary action and light green marks a selection or guidance. White on #AD3F16 has approximately 6:1 contrast. Text uses a small hierarchy with weights 400–600 and native platform typography for offline rendering. Rounded Material outline icons form a consistent system. Layout is scrollable and field values wrap, including at enlarged text sizes.

Route changes use a short fade with a small horizontal translation on cubic-bezier(.22, 1, .36, 1); tab changes fade. There are no looping decorations, bounces, animated backgrounds or mandatory intro. Device reduced-motion preferences and the in-app setting suppress transitions. The external browser and official site control their own animations and accessibility.

The requested bang-motion skill primarily targets browser motion-graphic videos. Its principles of purposeful continuity and controlled easing are adapted here to native Flutter page transitions. Its HTML/video deliverables and cinematic camera effects do not apply to this booking app.

Design craft reference: unslop by Damir Sokolovsky, https://heydamir.design/unslop, CC BY 4.0. Motion reference: Bang Motion by Bang Tutorial, https://github.com/bangtutorial/bang-motion, MIT.
