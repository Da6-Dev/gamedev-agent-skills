# ARCHITECTURE.md — Convenções Fixas do Projeto

Referência única de regras técnicas do projeto para manter consistência entre Blender, Godot 4.8 e novos scripts. Consultar junto ao [`AGENTS.md`](../AGENTS.md).

---

## 1. Engine, Escala e Coordenadas
- **Engine:** Godot **4.8** (`GDScript` com tipagem estática estrita + warnings de declaração/cast configurados como erro, `Jolt Physics`, `Physics Interpolation` ativa, renderer `Forward Plus`).
- **Display Padrão:** `1920x1080`, `stretch/mode = canvas_items`, `stretch/aspect = expand`.
- **Escala:** `1 unidade = 1 metro` (tanto no Blender quanto no Godot).
- **Eixos (Godot 3D):** Right-handed Y-up (`-Z` frente, `+X` direita, `+Y` cima).
- **Dimensões de Referência do Knight:**
  - Cápsula de colisão: `radius = 0.34 m`, altura em pé `1.84 m`, agachado `1.30 m`.
  - Altura do pivô da câmera: `1.48 m` em pé, `1.08 m` agachado.

---

## 2. Estrutura de Diretórios
```text
res://
├── assets/         # .glb, texturas (.png), materiais (.tres), fontes .blend em source/
├── docs/           # Documentação técnica e convenções (ARCHITECTURE.md)
├── resources/      # Custom Resources (.tres) editáveis no Inspector (ex.: knight_default_stats.tres)
├── scenes/         # Cenas (.tscn) separadas por domínio: characters/, test/
├── scripts/
│   ├── autoloads/  # Singletons globais (EventBus)
│   ├── camera/     # Câmera orbital (ThirdPersonCamera)
│   ├── characters/ # Coordenadores de personagem (KnightPlayer)
│   ├── components/ # Nós reutilizáveis de responsabilidade única
│   ├── resources/  # Classes Resource customizadas (KnightStatsConfig, KnightAttackStepData)
│   └── ui/         # HUD e interfaces desacopladas via EventBus
├── tests/          # Suíte headless automatizada (unit/, integration/, test_runner.gd)
└── tools/          # Scripts de editor/importação (EditorScenePostImport)
```

---

## 3. Pipeline Blender → Godot (`.glb`)
- **Formato padrão:** `.glb` com fontes `.blend` em `assets/<categoria>/<asset>/source/` (protegidas por `.gdignore`).
- **Importador Automático:** usar [`tools/importers/gamedev_glb_post_import.gd`](../tools/importers/gamedev_glb_post_import.gd) (`EditorScenePostImport`) em todos os `.glb` de personagens e armas com `gltf/embedded_image_handling=0` (*Discard All Textures*) para não extrair texturas duplicadas.
- **Nomenclatura padrão do Rig/Malhas (Knight & Armas):**
  - Armature / Esqueleto: `ARM_Knight` → `Skeleton3D`
  - Malhas: `SM_Knight`, `SM_Mace`, `SM_BeltChain`
  - Socket da mão direita: osso `WeaponSocket_R` → `BoneAttachment3D` `RightHandSocket` (offset padrão de empunhadura `y = -0.17 m`)
  - Cadeia física (SpringBone): `Mace_Chain_01` → `Mace_Tip` (`SpringBoneSimulator3D` `MaceSpring`)
  - Materiais externos compartilhados:
    - `SM_Knight` → `res://assets/characters/knight/materials/knight_material.tres`
    - `SM_Mace`, `SM_BeltChain` → `res://assets/weapons/mace/materials/mace_material.tres`
- **Sufixos de colisão do Godot no Blender:** `-col` (`StaticBody3D`), `-convcol` (`ConvexPolygonShape3D`), `-rigid` (`RigidBody3D`), `-navmesh` (`NavigationRegion3D`), `-occ` (`OccluderInstance3D`).

---

## 4. Convenção de Nomes de Animações & Loops
- **Desarmado:** `Idle`, `Walk_*` (8 direções/6 pontos), `Run_Forward*`, `Turn_Left`/`Turn_Right`, `Crouch_Down`/`Crouch_Idle`/`Crouch_Up`/`Crouch_Walk_*`/`Crouch_Turn_*`, `Dodge_*` (8 direções), `Jump_Start`, `Fall`, `Land_Light`, `Land_Heavy`, `Hit_React`.
- **Armado (Clava):** `Idle_Mace_Combat`, prefixo `Mace_` para equivalentes armados (`Mace_Walk_*`, `Mace_Run_*`, `Mace_Turn_*`, `Mace_Crouch_*`, `Mace_Dodge_*`, `Mace_Jump_Start`, `Mace_Fall`, `Mace_Land_*`, `Mace_Hit_React`) + ataques `Mace_Attack_1`, `Mace_Attack_2`, `Mace_Attack_3`, `Mace_Heavy_Attack`, `Mace_Run_Attack`, `Mace_Roll_Attack`.
- **Upper-Body OneShots (`AnimationTree`):** `Draw_Mace` (grab em `0.30s`), `Sheathe_Mace` (release em `0.48s`).
- **Regra de Loop (`EditorScenePostImport`):**
  - **Cíclicas (`LOOP_LINEAR`):** `Idle*`, `*Walk*`, `*Run*` (exceto `*Attack*`), `*Turn*`, `*Fall*`, `*Crouch_Idle*`.
  - **One-shot (`LOOP_NONE`):** `*Attack*`, `*Dodge*`, `*Jump*`, `*Land*`, `*Hit_React*`, `Draw_*`, `Sheathe_*`, `*Crouch_Down*`, `*Crouch_Up*`.

---

## 5. Input Map & Câmera
- **Actions em `project.godot`:** `move_forward`, `move_backward`, `move_left`, `move_right`, `sprint`, `crouch`, `dodge`, `toggle_weapon`, `attack`, `heavy_attack`, `take_damage`, `jump`, `lock_on`, `camera_left`, `camera_right`, `camera_up`, `camera_down`.
- **Câmera (`ThirdPersonCamera`):** `SpringArm3D` com `top_level = true`, `physics_interpolation_mode = OFF`, `spring_length = 3.35`, `margin = 0.25`, `fov = 56.0`, `default_pitch_deg = -16.0` (limites `-55°` a `+35°`). Suporta órbita por mouse e analógico direito do gamepad, **Lock-on** no grupo `lock_on_targets` (retículo em `LocomotionHUD`) e **Camera Shake** por trauma ouvindo `EventBus.hit_stop_requested`. O corpo do personagem acompanha exclusivamente `camera_pivot.yaw`.

---

## 6. Camadas de Colisão (`collision_layer` / `collision_mask`)
Configuradas explicitamente em `project.godot` (`[layer_names]`):
- **Layer 1 (`World`):** piso, paredes, rampas e obstáculos estáticos.
- **Layer 2 (`Player`):** corpo físico (`CharacterBody3D`) do jogador (`KnightPlayer`: layer `2`, mask `1+3`).
- **Layer 3 (`Enemy`):** corpo físico de inimigos/NPCs (`TrainingDummy`: layer `3`, mask `1+2`).
- **Layer 4 (`PlayerHitbox`):** `HitboxComponent` (`Area3D`) de arco frontal no jogador (`MeleeHitbox`: layer `4`, mask `7`).
- **Layer 5 (`PlayerHurtbox`):** `HurtboxComponent` (`Area3D`) do jogador (layer `5`, mask `6`, i-frames automáticos durante esquiva).
- **Layer 6 (`EnemyHitbox`):** `HitboxComponent` (`Area3D`) de ataques inimigos (layer `6`, mask `5`).
- **Layer 7 (`EnemyHurtbox`):** `HurtboxComponent` (`Area3D`) de inimigos (layer `7`, mask `4`).

---

## 7. Arquitetura de Gameplay & Comunicação
- **Composição de Entidades:**
  - `KnightPlayer` coordena componentes de responsabilidade única (`KnightLocomotionComponent`, `KnightDodgeComponent`, `KnightCombatComponent`, `WeaponEquipmentComponent`, `KnightAnimationController`, `HealthComponent`, `StaminaComponent`, `HurtboxComponent` + `MeleeHitbox`) e lê parâmetros de `KnightStatsConfig` (`.tres`).
  - `TrainingDummy` (`scenes/enemies/training_dummy.tscn`, grupo `lock_on_targets`) reutiliza `HealthComponent`, `HurtboxComponent` e `HitboxComponent`.
  - `EventBus` (`scripts/autoloads/event_bus.gd`) centraliza sinais globais e o controle único de **Hit-Stop** (`Engine.time_scale`).
- **Comunicação Interna vs Global:**
  - Pai ↔ Componentes: chamadas diretas de API e sinais locais do nó.
  - Sistemas independentes (HUD, áudio, VFX, hit-stop, lock-on): via autoload **`EventBus`** (`scripts/autoloads/event_bus.gd`). A UI nunca deve manter referência direta a `KnightPlayer`.
- **Portão de Qualidade:** rodar `powershell -NoProfile -ExecutionPolicy Bypass -File tests\run_tests.ps1` antes de todo commit.
