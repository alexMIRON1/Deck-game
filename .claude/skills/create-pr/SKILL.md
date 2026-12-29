---
name: create-pr
description: Use whenever a pull request is about to be opened in the deck-game repository, or an open one needs its description or test video redone. Tests the change in the real game, records a video, and writes the description with the Goal / Technical implementation / AI testing / Manual testing template.
---

# Create a pull request

The reader is Oleksandr. He wants to know why the change matters for the game, how it was
built, to see it working, and how to try it himself.

## 1. Check the branch

- Read the whole branch diff against `main`, not only the last commit. The description covers all of it.
- Run `tools/check_rules.sh` and the review that `CLAUDE.md` asks for ("Code review"). Fix real findings first.
- `CLAUDE.md` says to ask before pushing or opening a PR. If he already asked for this PR, that is the yes.

## 2. Record the game

Needed when the PR changes what happens in the game. For docs or tooling only, skip to step 4
and write in "AI testing" what was checked instead.

1. Get Godot as `CLAUDE.md` describes ("Feedback loop") and set `GODOT`.
2. Write a demo for this PR **outside the repository**, for example `/tmp/demo.gd`. Start from
   `tools/demo_fight.gd`; the helpers (`tap_cell`, `tap_button`, `caption`, `check`, `ui`,
   `autoload`,
   `wait_for_roll` after an attack) are in `tools/demo_player.gd`.
   - Show the new behaviour, not a general tour. Around 10 to 40 seconds.
   - Before each part, `caption()` what the viewer will see.
   - After each part, `check()` the result, so the video is also a real test.
   - Play through taps. If a state must be set up directly to keep it short, say so in the PR.
3. Record: `tools/record_video.sh /tmp/demo.gd /tmp/pr-video/<short-name>.mp4`.
   It writes the mp4 and a GIF with the same name, and fails if a check or the game fails.
   If Godot stops with "Illegal instruction" in a cloud session, run it again with
   `GALLIUM_OVERRIDE_CPU_CAPS=sse4.1` in front (the software screen driver, not the game).
4. **Look at the result** before using it. Make a sheet of frames and open the picture:
   `ffmpeg -y -i VIDEO.mp4 -vf "fps=1/2,scale=426:-1,tile=3x7" -frames:v 1 sheet.png`
   If the change cannot be seen, fix the demo and record again.

If the game misbehaves, fix the game, not the demo. If recording is impossible, open the PR
without a video and say why in "AI testing". Never describe a test that was not run.

## 3. Put the recording where he can see it

GitHub's own video upload does not work from a Claude cloud session: the session's GitHub
connection refuses files (checked 29 Dec 2026). So the PR shows the GIF, and the mp4 goes to
the project thread.

1. Commit the GIF on the PR branch as `docs/pr-media/<short-name>.gif` and note that commit's
   full hash. Keep it under 5 MB, because it stays in the
   git history; if it is bigger, make the demo shorter.
2. Remove it again in the next commit, so the merged game does not carry it.
   Do not squash or rewrite these two commits: the link needs the first one.
3. Push. The link by hash keeps working after the file is removed:
   `![What the video shows](https://raw.githubusercontent.com/alexMIRON1/deck-game/<full-hash>/docs/pr-media/<short-name>.gif)`
4. In a project thread, copy the mp4 to `/mnt/project-files/pr-videos/` and attach it to the
   reply with the PR link. Say in "AI testing" that the full video is in the thread.

On a computer where `gh` 2.99 or newer is signed in, skip the two commits and upload the real
video: `gh pr create ... --attach ./video.mp4`, with `![](./video.mp4)` alone on its line in
"AI testing".

## 4. Write the description

Fill in [template.md](template.md). Keep the four headings and their order, and delete the
comments. Lines that the session must add (requested-by, "Generated with") go above and below it.

- **Goal**: what the game or the player gets, in plain words. No file or class names.
- **Technical implementation in detail**: how it works and why this way, by part of the game.
  Name the main scripts, and any new setting, data or rule. Not a list of files.
- **AI testing**: the GIF, then what the demo checked, the `tools/check_rules.sh` result, and
  what was not tested.
- **Manual testing**: a checklist of 3 to 5 steps. Each says exactly what to click and what he
  should see. Start from F5, or F6 and the scene. End with "the Output panel shows no red text".

The title says what the PR does, as an instruction: "Add armor to units".

## 5. Open it and check it

1. Open the PR against `main`. In a cloud session use
   `gh api repos/alexmiron1/deck-game/pulls -f title=... -f head=... -f base=main -F body=@body.md`;
   `gh pr create` is refused there.
2. Check that the GIF link opens: `curl -sSI <link>` answers 200 and `image/gif`.
3. Reply with the PR link first, the mp4 attached, and the one thing he should try.

When later commits change what the video shows, record again and update the description.
