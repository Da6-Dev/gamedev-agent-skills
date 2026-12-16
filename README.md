# gamedev-agent-skills

Coleção enxuta de **155 skills** focadas em desenvolvimento de jogos 3D com **Godot 4 (GDScript)** e **Blender** (modelagem 3D, rigging, animação, shaders, direção de arte, gameplay, testes e engenharia de prompts) junto de um protocolo genérico [`AGENTS.md`](AGENTS.md).

Sem configurações, temas, assets ou regras acopladas a nenhum jogo específico — pronto para ser usado como base em qualquer novo projeto.

## Estrutura

```text
.
├── AGENTS.md                 # Protocolo genérico de 8 fases (planejamento, skills, inspeção visual e testes)
├── README.md
└── .agents/
    └── skills/               # 155 skills organizadas por domínio (Godot 3D, GDScript, Blender, Direção de Arte)
        ├── melhorar-prompt/  # Skill para transformar pedidos curtos em prompts estruturados
        ├── player-controller/
        ├── rigging/
        ├── animation/
        └── ...
```

## Como usar em um novo projeto

1. Clone ou copie a pasta `.agents/` e o arquivo `AGENTS.md` para a raiz do seu novo projeto:
   ```bash
   git clone https://github.com/Da6-Dev/gamedev-agent-skills.git
   ```
2. Opcionalmente, adicione um documento próprio de visão do seu novo jogo e comece a desenvolver invocando as skills (ex.: `/player-controller`, `/rigging`, `/melhorar-prompt`).
