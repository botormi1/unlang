# Lessons 17–20

## What we wanted

Make Unlang pleasant to type, add a terminal REPL, and put the project under version control before its first GitHub release.

## How the plan evolved

1. **Lesson 17** changed `->` to `|` and renamed the active example to `script.unlang`. The working syntax kept the value-first reading order, and the older lessons retained their own syntax. At the time, the snapshot folder became `archive/`.
2. **Lesson 18** first buffered input until a blank line. Trying that interaction led to one Enter to submit and bare `unlang` to open the prompt. We chose ASCII prompts `>` and `.`. Shift+Enter can add a line where the terminal distinguishes it, and Control-J is the fallback. The REPL echoes bare expressions, while script mode prints on request. Ctrl-C became an in-place line clear, with a second press clearing the entry. The startup line and `.quit` make the exit command discoverable.
3. **Lesson 19** started local Git with one signed baseline containing the snapshots. We chose automatic OpenPGP signing on the Mac and a separate SSH authentication key for GitHub. We used the GitHub no-reply identity in commits.
4. **Lesson 20** revisited the baseline. Browsing the individual changes mattered more than having a single imported history, so we reconstructed the lesson commits and kept the original baseline locally. We chose to keep both intermediate stages and wrote these summaries to record why the project changed direction. The release plan pairs the pipe and REPL in `v0.2.0` and uses a private repository.

Based on *Unlang lessons 17–20* and *Unlang Lesson 20 · History and private release*. The reconstructed lesson commits record the saved snapshots and use the dates on which the commits were made.
