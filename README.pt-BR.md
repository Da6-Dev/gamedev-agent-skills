<div align="center">

# 🎮 gamedev-agent-skills

**Setup reutilizável de desenvolvimento de jogos assistido por agentes de IA (Godot 4 + Blender).**

[![Godot](https://img.shields.io/badge/Godot-4.8%20(Forward%2B)-478CBF?style=for-the-badge&logo=godotengine&logoColor=white)](https://godotengine.org/)
[![Blender](https://img.shields.io/badge/Blender-3D%20Pipeline-F5792A?style=for-the-badge&logo=blender&logoColor=white)](https://www.blender.org/)
[![Skills](https://img.shields.io/badge/Skills-87%20Curated-7C3AED?style=for-the-badge)](#estrutura-do-repositório)

[🇺🇸 Read in English](README.md)

</div>

---

## ✨ O que este repositório contém

Este repositório combina duas coisas em um setup pronto para codar:

1. **Kit reutilizável de IA (`.agents/` + `AGENTS.md`):** **87 skills curadas** para Godot 4 3D, GDScript, Blender (modelagem, rigging, animação, shaders, direção de arte, testes e engenharia de prompts) + protocolo obrigatório de 8 fases em [`AGENTS.md`](AGENTS.md).
2. **Protótipo 3D de referência (`project.godot`, `scenes/`, `scripts/`, `assets/`):** ambiente Godot 4.8 (Forward+) com locomoção, combate, animações e pipeline GLB para validar as skills na prática.

---

## 📂 Estrutura do Repositório

```text
.
├── AGENTS.md                 # Protocolo obrigatório de 8 fases (planejamento, skills, inspeção visual e testes)
├── README.md                 # Documentação em inglês
├── README.pt-BR.md           # Documentação em português
├── project.godot             # Configuração do projeto Godot 4.8 (Forward+)
├── .agents/
│   └── skills/               # 87 skills curadas (Godot 3D, GDScript, Blender, Direção de Arte)
│       ├── melhorar-prompt/  # Transforma pedidos curtos em prompts estruturados
│       ├── player-controller/
│       ├── rigging/
│       ├── animation/
│       └── ...
├── assets/                   # Modelos .glb, materiais .tres, texturas .png e fontes .blend (em source/)
├── docs/                     # Documentação de arquitetura e pipeline
├── resources/                # Recursos (.tres)
├── scenes/                   # Cenas .tscn organizadas por domínio (characters/, test/)
├── scripts/                  # Scripts GDScript (.gd) organizados por domínio
├── tests/                    # Suíte de testes headless
└── tools/                    # Scripts auxiliares de pipeline
```

---

## 🚀 Como usar

### Em um novo projeto (somente as skills)
```bash
git clone https://github.com/Da6-Dev/gamedev-agent-skills.git
```
Copie apenas `.agents/` e [`AGENTS.md`](AGENTS.md) para a raiz do seu projeto e invoque as skills no fluxo do agente (ex.: `/player-controller`, `/rigging`, `/melhorar-prompt`).

### Direto neste repositório (setup completo)
Abra [`project.godot`](project.godot) no **Godot 4.8+** e trabalhe seguindo as fases descritas em [`AGENTS.md`](AGENTS.md).

---

## 🔒 Higiene e Segurança
- Arquivos `.env*`, chaves, certificados e keystores estão bloqueados no `.gitignore`.
- Binários e arquivos de teste temporários não são versionados.

---

## 📄 Licença

Este projeto está sob a licença [MIT](LICENSE).
