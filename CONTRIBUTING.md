# Contributing to `gamedev-agent-skills`

Thanks for helping improve this Godot 4 + Blender AI agent skill kit!

## Ways to contribute
- **Add or improve a skill** inside `.agents/skills/<skill-name>/SKILL.md`
- **Fix documentation** in `README.md`, `README.pt-BR.md`, or `AGENTS.md`
- **Report issues** with the 3D reference prototype or headless tests

## Guidelines
1. Keep skill instructions concise, actionable, and specific to Godot 4 / Blender.
2. Follow the repository structure and naming conventions (`kebab-case` for skill folders).
3. Do not commit `.env*`, credentials, temporary test artifacts, or copyrighted assets.
4. Make sure the headless test suite (`godot-tests.yml`) passes on your pull request.

## Pull Request Flow
1. Fork the repository and create a branch (`feat/add-my-skill` or `fix/readme-typo`).
2. Commit your changes with a clear message.
3. Open a pull request describing what changed and why.
