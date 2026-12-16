# gamedev-agent-skills

Projeto **Godot 4.8 (GDScript, Forward+)** com protótipo 3D de locomoção e combate, integrado a uma coleção enxuta de **87 skills** focadas em **Godot 4 3D** e **Blender** (modelagem, rigging, animação, shaders, direção de arte, gameplay, testes e engenharia de prompts) junto do protocolo [`AGENTS.md`](AGENTS.md).

## Estrutura do Repositório

```text
.
├── AGENTS.md                 # Protocolo obrigatório de 8 fases (planejamento, skills, inspeção visual e testes)
├── README.md
├── project.godot             # Configuração do projeto Godot 4.8 (Forward+)
├── .agents/
│   └── skills/               # 87 skills curadas (Godot 3D, GDScript, Blender, Direção de Arte)
│       ├── melhorar-prompt/  # Skill para transformar pedidos curtos em prompts estruturados
│       ├── player-controller/
│       ├── rigging/
│       ├── animation/
│       └── ...
├── assets/                   # Modelos .glb, materiais .tres, texturas .png e fontes .blend (em source/)
│   ├── characters/knight/
│   ├── textures/env/
│   └── weapons/mace/
├── scenes/                   # Cenas .tscn organizadas por domínio (characters/, test/)
└── scripts/                  # Scripts GDScript (.gd) organizados por domínio (camera/, characters/, ui/)
```

## Como usar as skills em outro projeto

1. Clone o repositório e copie apenas `.agents/` e [`AGENTS.md`](AGENTS.md) para a raiz do seu novo projeto:
   ```bash
   git clone https://github.com/Da6-Dev/gamedev-agent-skills.git
   ```
2. Caso esteja desenvolvendo diretamente neste repositório, abra `project.godot` no **Godot 4.8+** e invoque as skills conforme o fluxo do [`AGENTS.md`](AGENTS.md) (ex.: `/player-controller`, `/rigging`, `/melhorar-prompt`).
