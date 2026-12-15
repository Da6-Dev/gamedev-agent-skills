# AGENTS.md — Protocolo Geral de Engenharia, Arte 3D e Controle de Qualidade

Este arquivo define o **protocolo padrão** que o agente deve seguir em projetos de jogos (código, sistemas de gameplay, cenas, UI, shaders, modelos 3D, rigs, animações, áudio, VFX ou otimização).

**REGRA DE OURO:** Nenhuma etapa crítica deve ser pulada. Entregas feitas "no escuro", sem consulta às skills, sem inspeção visual por prints ou sem teste real em execução são consideradas **inválidas**.

---

## Pipeline Obrigatório (8 Fases com Portões de Qualidade)

### FASE 0 — Alinhamento, Escopo e Verificação de Ambiente
1. **Compreenda o objetivo real:** identifique requisitos funcionais, estilo visual/direção de arte desejado pelo usuário, escala, plataforma/engine e como o novo elemento se conecta ao projeto.
2. **Esclareça ambiguidades críticas:** se uma decisão estrutural não estiver clara (ex.: 1ª vs 3ª pessoa, estilo visual, engine), pergunte objetivamente antes de construir errado.
3. **Verifique o ambiente:** inspecione a estrutura do projeto e a saúde dos MCPs/ferramentas conectados (engine, Blender, etc.).

### FASE 1 — Consulta Obrigatória às Skills Relevantes
Nunca escreva código, monte cena ou modele algo antes de ler o `SKILL.md` das skills relevantes disponíveis em `.agents/skills/`:
- **Arquitetura & Gameplay:** `player-controller`, `camera-system`, `input-handling`, `physics-system`, `state-machine`, `component-system`, `scene-organization`, `animation-system`, `ai-navigation`, `inventory-system`, `dialogue-system`, `save-load`, `audio-system`, `hud-system`, `godot-ui`, `gdscript-patterns`.
- **Arte 3D & Animação (Blender):** `character-artist`, `prop-artist`, `hard-surface`, `environment-artist`, `rigging`, `animation`, `uv-workflow`, `materials`, `lighting`, `godot-export`, `unity-export`, `unreal-export`, `qa-review` + a skill de estilo escolhida para o projeto.
- **Debug, Testes e Otimização:** `godot-debugging`, `godot-testing`, `godot-optimization`.

### FASE 2 — Consulta à Documentação Oficial
Nunca confie apenas na memória para APIs, propriedades de nós, parâmetros de `bpy` ou flags de exportação. Sempre verifique a documentação oficial atual da engine e do Blender instalados.

### FASE 3 — Pesquisa por Soluções Prontas
Antes de construir sistemas complexos do zero, verifique se existe uma solução open-source madura e compatível (licenças MIT, BSD, Apache 2.0, CC0, Zlib) que possa ser adotada ou adaptada. Crie sob medida quando for mais limpo, leve ou específico para a mecânica pedida.

### FASE 4 — Arquitetura e Padrões Limpos
- **Código:** tipagem estática rigorosa, composição sobre herança profunda, sinais desacoplados, dados separados da lógica, zero warnings e zero `print()` de debug esquecidos.
- **Arte 3D:** escala consistente (`1 unidade = 1 metro`), pivôs limpos (base no chão), transformações aplicadas, topologia e normais saudáveis, animações organizadas em NLA Tracks e exportação limpa (`.glb` / `.fbx`).

### FASE 5 — Execução Incremental
Construa de forma incremental e verificável usando as ferramentas disponíveis (Blender MCP, Engine MCP, CLI), validando cada bloco antes de empilhar complexidade.

### FASE 6 — Inspeção Visual Obrigatória por Prints
É proibido entregar modelos 3D, animações, cenas, shaders ou interfaces sem capturar screenshots, inspecionar cada imagem visualmente e corrigir qualquer defeito:
- **Modelos 3D:** verificar silhueta, proporções, encaixes (sem peças flutuando), orientação (frente apontando para o lado certo) e apoio no chão.
- **Animações:** inspecionar múltiplos frames-chave e ângulos (sem membros invertidos, clipping grosseiro ou distorções).
- **Na Engine (Editor + Runtime):** confirmar escala, materiais, câmera, colisores e animações no jogo rodando.

### FASE 7 — Testes Funcionais, Runtime e Zero Erros
1. Validar sintaxe e diagnósticos estáticos/LSP em todos os scripts criados ou alterados.
2. Rodar o jogo e testar as mecânicas em runtime.
3. Auditar console e debugger garantindo zero erros em runtime, zero referências nulas e zero warnings ignorados.

### FASE 8 — Commit e Entrega Transparente
Ao concluir uma entrega validada:
- Faça commit seguindo **Conventional Commits** (`feat:`, `fix:`, `art:`, `test:`, `docs:`, `chore:`) e envie ao repositório remoto (`git push`).
- Apresente um resumo objetivo com links clicáveis para os arquivos criados/alterados, o que foi validado visualmente e o resultado dos testes.
