---
name: melhorar-prompt
description: >-
  Transforma pedidos curtos ou vagos do usuário (ex.: "Melhore esse prompt: ...")
  em um prompt completo, estruturado e pronto para copiar e colar, com objetivo,
  skills relevantes (/skill), arquivos/cenas do projeto a consultar ou editar,
  slash commands recomendados (/goal, /plan, /grill-me, /boost) e critérios de aceitação.
---

# Melhorar Prompt (Engenheiro de Prompts)

Ative esta skill sempre que o usuário pedir para **melhorar, refinar, estruturar ou otimizar um prompt** (por exemplo: *"Melhore esse prompt: ..."*, *"Transforme isso em um prompt perfeito..."*).

## Regra Principal
**Não execute a tarefa descrita no prompt original** — o seu papel nesta skill é **gerar o prompt estruturado** dentro de um bloco de código (` ```markdown ` ou ` ```text `) para o usuário copiar, colar e enviar para você executar em seguida.

## Passo a Passo Obrigatório

1. **Inspecione rapidamente o contexto atual do projeto** (sem fazer alterações):
   - Leia `AGENTS.md` e a estrutura de pastas existente do projeto para citar **caminhos reais** (e sugerir novos caminhos coerentes com o projeto).
2. **Selecione as Skills exatas que devem ser usadas:**
   - Escolha apenas as skills aplicáveis ao domínio do pedido (ex.: `/player-controller`, `/state-machine`, `/component-system`, `/physics-system`, `/animation-system`, `/godot-testing`, `/blender-modeler`, `/rigging`, `/animation`, `/godot-export`, `/qa-review`).
   - Sempre cite no formato `/nome-da-skill` para ficar explícito.
3. **Escolha o Slash Command de execução mais adequado (quando fizer sentido):**
   - `/plan` — quando a tarefa envolve múltiplos sistemas, arquitetura ou várias cenas antes de codar.
   - `/grill-me` — quando há decisões de design/gameplay em aberto que vale alinhar em perguntas rápidas antes de implementar.
   - `/goal` — quando for uma entrega longa/complexa que exige persistência até 100% concluída e verificada.
   - `/boost` — quando exigir raciocínio profundo, pesquisa ampla e verificação rigorosa.
   - `/teamwork` — apenas se for um pacote grande divisível em frentes paralelas independentes.
   - `/compact` — se a conversa atual já estiver longa antes de iniciar uma tarefa grande.
4. **Estruture o Prompt** com as seções abaixo, claro, objetivo e pronto para copiar e colar:

---

## Modelo de Saída Obrigatória

Responda de forma direta com:
1. Uma linha curta indicando o slash command recomendado para colar antes/junto (se aplicável).
2. Um **único bloco de código copiável** contendo o prompt estruturado:

```markdown
[Slash command opcional se aplicável, ex.: /plan]

## Objetivo
<Descrição precisa do que deve ser criado/alterado, respeitando o estilo, perspectiva e requisitos definidos pelo usuário.>

## Skills Obrigatórias (ler antes de planejar/executar)
- /<skill-1>
- /<skill-2>
- /<skill-3>

## Contexto e Arquivos do Projeto
- **Ler como referência:** `AGENTS.md`, <arquivos/cenas/scripts existentes relevantes>
- **Arquivos/pastas a criar ou modificar:**
  - `<caminho/real_ou_proposto>` — <papel do arquivo>

## Requisitos Técnicos & Padrões
- Seguir as fases do `AGENTS.md` (consultar skills, documentação oficial e soluções open-source antes de criar do zero).
- <Regras específicas do pedido: tipagem estática, composição, física, animações, testes, etc.>

## Critérios de Aceitação (Definition of Done)
1. Inspeção visual por prints (múltiplos ângulos/frames se houver 3D/animação + editor e runtime).
2. Zero erros de compilação, console e debugger limpos.
3. Playtest funcional em runtime validando os requisitos e casos extremos.
4. Commit limpo seguindo Conventional Commits e `git push` após aprovação.
```

## Restrições
- Nunca invente nomes de arquivos que não existem dizendo que já existem; deixe claro o que é **existente** e o que é **a criar**.
- Não coloque texto genérico vazio — adapte cada linha ao pedido real do usuário.
