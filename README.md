<p align="center"><img src="assets/40all-logo.png" alt="40ALL: Four players. One score." width="420"></p>

# 40ALL · Padel Scorekeeper

A single-page padel scorekeeper that works offline in any modern browser. No install, no account, no build step.

## Features

- **Scoring:** points, games and sets, with advantage or golden point at deuce
- **Formats:** best of 3 (full third set, no third-set tie-break, super tie-break to 10, or tie-break to 7), one set, mini sets to 4 games, or a custom format (games per set, sets to win, deciding-set rule)
- **Tie-breaks:** 7-point tie-break at games-all, win by 2
- **Serve tracking:** shows who is serving, following padel's rotation through games, tie-breaks and sets; the serving team or player can be corrected at the start of any game
- **Team and player names**, set-by-set scores, copyable results and a match summary
- **Play together:** share a match with a 5-character code or link, and everyone can keep score live from their own phone
- **Display mode:** a full-screen, view-only scoreboard for a phone or tablet courtside, with three views (scores, scores with players, full scoreboard). It keeps the screen awake.
- **Undo** for any point, **End match** for when court time runs out, and resume after a reload
- **Layouts:** Standard, realistic Court, or Flat court with seven-segment scores
- **Colour themes:** Classic and Electric Pop
- Light animations that respect the device's *Reduce motion* setting

Solo matches are saved only in the browser on the device (`localStorage`) and never leave it. A shared match is stored in your own Supabase project (see below) and deleted automatically after 3 days without use.

## Run it

Open `index.html` in a browser. That's it.

On a phone, open the live site and use **Add to Home Screen** to get the 40ALL icon.

## Play together (shared matches)

Tap the **people icon** in the header, then **Start shared match**. Others join by entering the code, or by opening the link you send them. Every phone shows the same live score, and anyone can add points, undo, rename teams or change the match. Colour theme and layout stay personal to each phone.

- If two phones tap at almost the same moment, the second one is asked whether it was the same point, so a point is never counted twice by accident.
- A phone that loses signal keeps working and catches up when it reconnects.
- **Who's on this phone?** After starting or joining, each phone picks a player, a team or **Scorer**. Player and team phones see the match from their own side (their team at the bottom, or on the left), with unnamed teams shown as US and THEM from that side. The chosen player's phone says **You're serving** at their turn. Scorer phones get a neutral view (TEAM 1 / TEAM 2). Change it any time under **Play together → Change**.
- **Leave shared match** stops syncing that phone and keeps its score.

### One-time setup (about 10 minutes)

Sharing needs a free [Supabase](https://supabase.com) project, which stores the shared matches.

1. **Create the project.** Sign in at supabase.com, create a new project (the free plan is fine) and pick the region closest to where you play.
2. **Create the database.** In the project, open **SQL Editor**, start a new query, paste everything from [`supabase/setup.sql`](supabase/setup.sql) and click **Run**. It's safe to run again later.
3. **Copy two values.** Open the project's **Connect** dialog (or **Settings → API Keys**) and copy the **Project URL** and the **publishable key** (it starts with `sb_publishable_`).
4. **Paste them into [`sync-config.js`](sync-config.js).** Edit the file on GitHub (pencil icon), put the URL and key between the quotes, and commit. Netlify redeploys within a minute.
5. **Keep the free project awake.** Supabase pauses free projects after a week without use. The included job [`keep-supabase-awake.yml`](.github/workflows/keep-supabase-awake.yml) runs a tiny query every 3 days to prevent that. In the GitHub repository, go to **Settings → Secrets and variables → Actions** and add two repository secrets: `SUPABASE_URL` (the Project URL) and `SUPABASE_KEY` (the publishable key). Then open the **Actions** tab, choose **Keep Supabase awake** and click **Run workflow** once to check it works.

> **Public repository?** GitHub switches off scheduled jobs in public repositories after 60 days with no commits. If that happens, GitHub emails you; open the **Actions** tab and re-enable the job. A private repository avoids this.

The publishable key is designed to be public. Players can only read a match (they need its code) and change it through the two functions in `setup.sql`; they can't edit or delete the table directly.

## Deploy

The repository is ready for Netlify: `netlify.toml` publishes the repository root with no build command. Every push to the main branch redeploys the site.

### Dev site

The `dev` branch is published as a separate test site at `dev--<site-name>.netlify.app`, with an orange **DEV** label next to the logo so nobody scores a real match there by mistake. It keeps its own scores on each phone, separate from the live site.

1. **Make changes on `dev`.** Upload or edit files with the branch selector set to `dev`.
2. **Check them** on the dev site, which redeploys automatically after each commit.
3. **Publish to the live site.** Open a pull request from `dev` into `main` and merge it.

By default the dev site uses the same Supabase project for Play together. To give it its own database, create a second Supabase project, run `supabase/setup.sql` in it, and fill in the `FORTYALL_SYNC_DEV` block in `sync-config.js`. While both sites share one project, a match code from either site works on both; with separate projects, a code only works on the site where it was made.

## Files

| File | Purpose |
| --- | --- |
| `index.html` | The whole app (HTML, CSS and JavaScript in one file) |
| `manifest.webmanifest` | Lets phones install the app to the home screen as **40ALL** |
| `apple-touch-icon.png`, `icon-*.png` | Home-screen and app icons |
| `assets/` | Logo and ball artwork |
| `sync-config.js` | Your Supabase details for Play together |
| `supabase/setup.sql` | One-time database setup for Play together |
| `.github/workflows/keep-supabase-awake.yml` | Keeps the free Supabase project from pausing |
| `netlify.toml` | Netlify settings |
