# Medication Reminder — Design System

This is the visual source of truth for the Flutter application. The interface
is designed for patients and older adults: calm, readable, predictable, and
easy to operate with limited dexterity or vision.

## Experience principles

1. One clear task per section; important actions use written labels and icons.
2. Touch targets are at least 48 dp, with at least 8 dp between actions.
3. Body text starts at 16 dp with comfortable line height and supports the
   app's four text-size settings.
4. Meaning never depends on color alone. Status always combines color, icon,
   and a written label.
5. Forms use visible labels, inline errors, full-width controls, and dates on
   separate rows to avoid crowding.
6. Motion is subtle and optional. No decorative animation or layout shifts.
7. The same hierarchy and component shapes are used in Arabic (RTL) and
   English (LTR).

## Visual direction

- Style: calm clinical minimalism
- Variance: 2/10
- Motion: 2/10
- Density: 2/10 (spacious)
- Corners: 16–18 dp for controls and cards
- Shadows: none; use a visible border to separate surfaces
- Icons: Material outlined icons only; never emoji

## Light palette

| Role | Color |
| --- | --- |
| Primary | #315F5B |
| Primary container | #D8EAE7 |
| Page background | #F4F7F6 |
| Surface/card | #FAFCFB |
| Main text | #17211F |
| Muted text | #485653 |
| Border | #CAD5D2 |
| Error | #9B3A38 |

## Dark palette

The dark theme uses dark green-grey rather than pure black to reduce glare.

| Role | Color |
| --- | --- |
| Primary | #A9D2CC |
| Primary container | #244E4A |
| Page background | #101514 |
| Surface/card | #151B1A |
| Main text | #E7EEEC |
| Muted text | #C2CECB |
| Border | #3D4A47 |
| Error | #F1B8B5 |

## Semantic status colors

Upcoming uses blue-grey, due uses amber-brown, taken uses green, and missed uses
muted red. Every semantic color has a separate light and dark container and
foreground pair with readable contrast.

## Typography

Use the native Flutter platform font so Arabic and English remain reliable
offline. Body text is 16–17 dp. Titles use 18–28 dp and weights 700–800.
Paragraph line height is 1.45–1.55. Avoid all-caps and thin font weights.

## Component rules

- Primary and secondary buttons: 56 dp minimum height, full width when the
  action completes a task.
- Icon buttons: 48×48 dp minimum and always include a tooltip/semantic label.
- Cards: 18 dp radius, 1 dp outline, no elevation.
- Inputs: filled surface, 16 dp radius, visible label, 18 dp vertical padding.
- Banners: icon + readable text + semantic container color.
- Navigation: predictable back behavior; no more than one unlabeled app-bar
  action.
- Empty and error states: icon, plain-language explanation, and one next action.

## Pre-delivery checks

- Test Arabic and English at 320 px width with the extra-large app font.
- Test light, dark, and phone-controlled theme modes.
- Verify no hard-coded white backgrounds or light-only warning colors remain.
- Verify all interactive controls are reachable and at least 48 dp.
- Verify content is not hidden behind the keyboard, app bar, or safe area.
- Verify contrast and status meaning without relying on color alone.
