---
name: feature
description: Take a feature or fix for the Calorie Tracker app from a request to a built and independently reviewed change. Plan, implement, build for the simulator, review, report.
argument-hint: <what to build or fix>
disable-model-invocation: true
---

The user wants this done in the Calorie Tracker app:

$ARGUMENTS

Carry it through these steps. Talk to the user in Ukrainian, in product terms; keep technical detail out of the report unless they ask.

1. **Understand.** Read the code this touches and the matching rules in `CLAUDE.md`. If the request leaves a product decision open that you cannot settle from the code or from earlier decisions in `CLAUDE.md`, ask one question and wait. Otherwise go on.
2. **Plan.** For a small change, say in two or three lines what you will do and start. For a large one (a new screen, a data model change, anything that changes what is free and what is paid), show the plan as business requirements and wait for approval.
3. **Implement.** Write the code yourself so the plan and the code stay together. Use parallel subagents only for parts that do not depend on each other, such as translations into 35 languages. New screens must look like the rest of the app: same cards, background, type and colors, light and dark, right-to-left, iPhone and iPad.
4. **Build.** Build for the simulator with the command in the "Збірка" section of `CLAUDE.md`. Fix every error and every new warning in the files you changed. Run the app on the "CT Agent" simulator and look at what you built. Never use the user's own simulators.
5. **Review.** Start the `reviewer` agent on your diff. Give it the range and nothing about your reasoning. Fix what it finds that is real, then build again.
6. **Record.** If the user made a product decision, add it to `CLAUDE.md` in the style used there, with the date. Add new strings to all 35 languages. Add test steps to `TESTPLAN.md` when the change adds behavior a person should check.
7. **Report.** Say what changed for the user of the app, what you checked yourself and how, and what you could not check. List anything the user has to do in their own accounts or on their phone. Do not commit or push unless the user asks.
