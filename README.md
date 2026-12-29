<p align="center"><img src="assets/40all-logo.png" alt="40ALL: Four players. One score." width="420"></p>

# 40ALL · Padel Scorekeeper

A single-page padel scorekeeper that works offline in any modern browser. No install, no account, no build step.

## Features

- **Scoring:** points, games and sets, with advantage or golden point at deuce
- **Formats:** best of 3 (full third set, no third-set tie-break, super tie-break to 10, or tie-break to 7), one set, mini sets to 4 games, or a custom format (games per set, sets to win, deciding-set rule)
- **Tie-breaks:** 7-point tie-break at games-all, win by 2
- **Serve tracking:** shows who is serving, following padel's rotation through games, tie-breaks and sets; the serving team or player can be corrected at the start of any game
- **Team and player names**, set-by-set scores, copyable results and a match summary
- **Undo** for any point, **End match** for when court time runs out, and resume after a reload
- **Layouts:** Standard, realistic Court, or Flat court with seven-segment scores
- **Colour themes:** Classic and Electric Pop
- Light animations that respect the device's *Reduce motion* setting

Everything is saved in the browser on the device (`localStorage`); nothing is sent anywhere.

## Run it

Open `index.html` in a browser. That's it.

On a phone, open the live site and use **Add to Home Screen** to get the 40ALL icon.

## Deploy

The repository is ready for Netlify: `netlify.toml` publishes the repository root with no build command. Every push to the main branch redeploys the site.

## Files

| File | Purpose |
| --- | --- |
| `index.html` | The whole app (HTML, CSS and JavaScript in one file) |
| `manifest.webmanifest` | Lets phones install the app to the home screen as **40ALL** |
| `apple-touch-icon.png`, `icon-*.png` | Home-screen and app icons |
| `assets/` | Logo and ball artwork |
| `netlify.toml` | Netlify settings |
