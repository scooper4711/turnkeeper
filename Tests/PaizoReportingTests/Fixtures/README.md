# Saved pages of paizo.com

Tests fill these in with a real web view, off the network.

- `form-new.html`, `form-type.html` and `form-scenario.html` are paizo.com's reporting form as it opens, with its
  session type chosen, and with its scenario chosen. They come from the samples in Stephen's browser extension,
  pfs-session-reporter. Only the form is kept. The event's name and the session IDs are replaced, and the list of
  scenarios is cut to a few of each shape paizo.com uses.
- `form-saved.html` is `form-scenario.html` with the heading a saved session has, "Session # 8". What paizo.com shows
  right after a save hasn't been captured yet: here its first three rows have no message, as the rows of a saved
  session don't.
- `sign-in.html` is Chronicle Keeper's fixture of the sign-in page, without its scripts.
- `coordinator.html` is written by hand after the layout of My Organized Play's Coordinator tab, read on 2026-12-04,
  with made-up events.

Each page starts with a small script that stands in for paizo.com's own: it knows two players and a GM, answers a
lookup a moment later, and counts it in `jQuery.active`, as the real page does.
