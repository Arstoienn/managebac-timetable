# Changelog

## 2.1 — Glow (fork: Arstoienn/managebac-timetable)

The Glassmorphism look, redone and renamed **Glow**. The stored setting is
still `glassmorphism`, so a phone that had it picked keeps it.

### Main page layout
- The day comes first: Next, then the day picker, then the day's classes.
  The holiday countdown and homework moved below the day (the default box
  order is now Now, Days, Day, Holiday, Homework; a saved order is kept).
- The header is the day's name as a left-aligned title, with the date and
  the weather in a line under it and the gear on the right.
- The day picker is one week at a time: Mon–Fri, with an Odd/Even switch
  that turns the row to the same weekday in the other week.
- The day's classes sit on the page instead of in a box. Times run down
  the left; short breaks are a small "5 min" with a rule, and lunch (or
  any longer gap) is a bar of its own.
- The Next box says how long until the next class when it is not today
  ("in 14 h 50 min").
- The holiday box is smaller: a smaller figure and sentence, and dates
  beside the names (under them when a name is long).

### Look
- One key colour per page, with glow ramps that stay in that colour's
  family (lilac no longer glows green and gold).
- Boxes are solid panels; Liquid Glass is only on the floating controls.
- The Now/Next box is filled in the key; it is the loudest thing on the page.
- The art behind the page holds still. The falling school icons and the
  count-up of the holiday figure are gone; Reduce Motion is respected.
- Setup fills the screen to its edges, and its Next button is in the key.

### Fixes
- Changing the day no longer flickers: class names used to be drawn to one
  shared width, so each row kept the last day's width for a frame.
- Class names keep their size when a room line is under them, and a long
  name no longer pushes the time off the screen.
- Long holiday names wrap instead of being cut off.
