# CLAUDE.md

## Project Overview

Mr Blobber is a 3D third-person puzzle platformer about a kid and their blob friend.
The kid feeds the blob candy, and each candy turns the blob into a different object
(ladder, hole, parachute, with more to come) that helps the pair get through a level.
The project is developed using Godot 4.8 and GDScript.

## Game Design

- Movement is free platforming with forgiving jumps. Difficulty comes from thinking, not dexterity.
- The camera is third person so Blob's transformations stay visible. Aiming moves it over the shoulder and shows where the candy will land.
- First person (toggle_view) exists only as a test option for comparison.
- Always tell the player what each candy does. The puzzle is how to use it.
- The ladder tips over in the direction the candy was thrown, then leans, bridges, hangs or falls flat. The same throw must always give the same result, so keep its motion scripted, not simulated.
- The aiming ghost and the real ladder share LadderPlacement, so they cannot disagree.
- Each level gives a limited amount of each candy.
- The blob holds one form at a time and must be called back before eating again.
- The blob climbs walls to reach the kid on a ledge above him. He never climbs to reach candy. Gates, wide gaps and ceilings can still separate them.
- The blob is a character: he follows the kid, walks to candy to eat it, and can be separated from the kid.
- Restarting is instant, and candy the blob could not use is returned.
- The idea is inspired by A Boy and His Blob. Keep names, characters, art and levels original.

## General Development Rules

- Use GDScript.
- Prefer Godot's built-in nodes and physics systems.
- Keep scripts modular and responsibilities separated.
- Avoid unnecessary abstractions and overengineering.
- Use typed GDScript wherever practical.
- Use descriptive variable and function names.
- Expose gameplay tuning parameters using @export.
- Avoid modifying unrelated files when implementing features.

## Architecture

- Keep player movement separate from camera behavior.
- Keep the kid, the blob and the candy supply separate. The level script connects them.
- Keep gameplay systems independent where practical.
- Prefer reusable scenes for gameplay objects.
- Keep level-specific logic separate from global game logic.

## AI Development Guidelines

- For any game-development task, load the `router` skill first and follow the skill it points to.
- Inspect existing code before modifying it.
- For substantial features, propose a plan before implementation.
- Implement one feature at a time.
- Do not rewrite working systems unnecessarily.
- Explain significant architectural decisions.
- Run available checks after making changes.
- Never claim something was tested in-game unless it actually was.

## Testing

- Test gameplay changes inside the Godot editor.
- Check for script errors and runtime errors.
- Preserve existing functionality when modifying systems.
- Run a room's tests with `godot --headless --fixed-fps 60 --path . --script res://tests/test_room_01.gd` (and `test_room_02.gd`).
- After `--`, `test=<name>` runs a single test. Run independent tests in parallel.
