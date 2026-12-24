<p align="center">
  <img src="cover.png" alt="gamedev-agent-skills cover" width="100%" />
</p>

<div align="center">

# 🎮 gamedev-agent-skills

**Reusable AI-agent game development setup (Godot 4 + Blender).**

[![Godot](https://img.shields.io/badge/Godot-4.8%20(Forward%2B)-478CBF?style=for-the-badge&logo=godotengine&logoColor=white)](https://godotengine.org/)
[![Blender](https://img.shields.io/badge/Blender-3D%20Pipeline-F5792A?style=for-the-badge&logo=blender&logoColor=white)](https://www.blender.org/)
[![Skills](https://img.shields.io/badge/Skills-87%20Curated-7C3AED?style=for-the-badge)](#repository-structure)
[![License](https://img.shields.io/badge/License-MIT-green?style=for-the-badge)](LICENSE)
[![Godot Tests](https://github.com/Da6-Dev/gamedev-agent-skills/actions/workflows/godot-tests.yml/badge.svg)](https://github.com/Da6-Dev/gamedev-agent-skills/actions/workflows/godot-tests.yml)

[🇧🇷 Ler em Português](README.pt-BR.md)

</div>

---

## ✨ What's inside

This repository combines two things in a ready-to-code setup:

1. **Reusable AI kit (`.agents/` + `AGENTS.md`):** **87 curated skills** for Godot 4 3D, GDScript, Blender (modeling, rigging, animation, shaders, art direction, testing, and prompt engineering) plus a mandatory 8-phase workflow protocol in [`AGENTS.md`](AGENTS.md).
2. **3D reference prototype (`project.godot`, `scenes/`, `scripts/`, `assets/`):** a Godot 4.8 (Forward+) sandbox featuring locomotion, combat, animations, and a GLB import pipeline used to validate the skills in practice.

---

## 📂 Repository Structure

```text
.
├── AGENTS.md                 # Mandatory 8-phase protocol (planning, skills, visual review & tests)
├── README.md                 # English documentation
├── README.pt-BR.md           # Portuguese documentation
├── project.godot             # Godot 4.8 (Forward+) project config
├── .agents/
│   └── skills/               # 87 curated skills (Godot 3D, GDScript, Blender, Art Direction)
│       ├── melhorar-prompt/  # Turns short requests into structured prompts
│       ├── player-controller/
│       ├── rigging/
│       ├── animation/
│       └── ...
├── assets/                   # .glb models, .tres materials, .png textures, .blend sources
├── docs/                     # Architecture and pipeline notes
├── resources/                # Godot resources (.tres)
├── scenes/                   # .tscn scenes organized by domain
├── scripts/                  # GDScript (.gd) organized by domain
├── tests/                    # Headless test suite
└── tools/                    # Pipeline helper scripts
```

---

## 🚀 Getting Started

### Use only the skills in another project
```bash
git clone https://github.com/Da6-Dev/gamedev-agent-skills.git
```
Copy `.agents/` and [`AGENTS.md`](AGENTS.md) into the root of your project and invoke skills during your agent workflow (e.g., `/player-controller`, `/rigging`, `/melhorar-prompt`).

### Open the full 3D reference setup
Open [`project.godot`](project.godot) in **Godot 4.8+** and follow the phases defined in [`AGENTS.md`](AGENTS.md).

---

## 🔒 Security & Hygiene
- `.env*`, keys, certificates, and keystores are excluded via `.gitignore`.
- Temporary test artifacts are not tracked.

---

## 📄 License

This project is licensed under the [MIT](LICENSE) License.
