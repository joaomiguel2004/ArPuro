# Planejamento do Desenvolvimento em Sprints — ArPuro

O desenvolvimento da Unidade II foi dividido em **sprints semanais**. As aulas são às quartas-feiras e cada sprint termina na **terça-feira anterior à aula, até 23h59**, quando ocorre o checkpoint com a professora. A entrega final é em 02/12, então a última sprint termina em 01/12.

O código é desenvolvido em branches de cada integrante, integrado na branch `dev` por pull request e depois levado para a `main`.

## Visão geral

| Sprint | Prazo | Foco | Status |
| :---: | :---: | :--- | :---: |
| 1 | Até 10/11 | Modelagem técnica do aplicativo | Concluída |
| 2 | Até 17/11 | Estrutura do projeto e telas principais | Concluída |
| 3 | Até 24/11 | Firebase com acesso anônimo, API de qualidade do ar e documentação de planejamento | Concluída |
| 4 | Até 01/12 | Funcionalidades do aditivo, testes e entrega final | Concluída |

---

## Sprint 1 — Até 10/11 · Concluída

**Objetivo:** modelar o aplicativo antes de começar o código, já considerando as novas regras do aditivo.

| Entrega | Responsável | Commit |
| :--- | :--- | :---: |
| Diagrama de casos de uso atualizado | William Estevam | `43518af` |
| Mapeamento do domínio Dart | Rian Vinícius | `6e598bc` |
| Diagrama de classes | João Miguel | `b8993ec` |
| Modelagem do banco de dados (Firestore) | Manuel Luan | `3f4a9af` |
| Fluxograma de telas | José Victor | `d236ef7`, `a8c011c`, `6570840` |

**Resultado:** todos os artefatos de modelagem do item b) da avaliação foram entregues na pasta `/docs`.

---

## Sprint 2 — Até 17/11 · Concluída

**Objetivo:** criar o projeto Flutter e implementar as telas principais fiéis ao protótipo de alta fidelidade.

| Entrega | Responsável | Commit |
| :--- | :--- | :---: |
| Estrutura base em camadas, tema, splash, Home (semáforo AQI), modal do índice e Perfil | William Estevam | `30faffb` |
| Correção do projeto Android (embedding v2) e do `.gitignore` | William Estevam | `27fa7da` |
| Aba Saúde, modal de previsão sazonal e suporte web | João Miguel | `e4ca64e` |
| Mapa de focos (marcadores, filtros, busca, detalhe) e tela Nova Denúncia | José Victor | `ae986a7` |
| Câmera em tela cheia com GPS e integração com a Nova Denúncia | Rian Vinícius | `9b27f4f` |
| Correção do build Android da câmera | Rian Vinícius | `b9eebc5` |
| Modal de sucesso com XP e estado offline da Nova Denúncia | Manuel Luan | `1b21cf1` |
| Atualização do README e do CHANGELOG | João Miguel | `c04ccd8`, `fa53339`, `59fe77c` |

**Resultado:** o fluxo principal já pode ser navegado no app: Home → Câmera → Nova Denúncia → Enviar → Mapa. Foram criados testes automatizados de navegação, câmera e denúncia. Os dados ainda são fixos no código.

**Pendências levadas para as próximas sprints:** Firebase ainda não configurado, mapa simulado em vez do Google Maps e estado offline apenas visual (ver `docs/uso-de-ia.md`).

---

## Sprint 3 — Até 24/11 · Concluída

**Objetivo:** conectar o app ao Firebase com acesso anônimo, consumir a API de qualidade do ar e documentar o planejamento.

| Entrega | Item da avaliação | Responsável | Commit |
| :--- | :---: | :--- | :---: |
| Registro de uso de IA (`docs/uso-de-ia.md`) | b) vi | Manuel Luan | `93c7ae2` |
| Escopo do projeto (`docs/escopo.md`) | d) i | José Victor | `f819166` |
| EAP simplificada (`docs/eap.md`) | d) ii | Manuel Luan | `93c7ae2` |
| Planejamento em sprints (este documento) | d) iii | José Victor | `47df365`, `efba02d` |
| Configuração do Firebase (`flutterfire configure`) e inicialização no `main.dart` | a) ii | Rian Vinícius | `3f96c74` |
| Autenticação anônima automática na splash (`signInAnonymously()`), sem tela de login | a) ii, e) i | João Miguel | — |
| Perfil local: nome padrão "Usuário" editável, XP e nível ganhos por denúncia, salvos só no aparelho (`shared_preferences`) | RF06, RNF02 | João Miguel | — |
| Consumo da API de qualidade do ar (HTTP + JSON) no semáforo da Home | Aditivo | William Estevam | `9f810b2` |
| Cache do último índice com timeout de 10 s e aviso "Desatualizado" | Aditivo | William Estevam (backend) e João Miguel (app) | `9f810b2` |
| Classificação automática de risco (baixo, moderado, alto, crítico) | Aditivo | William Estevam | `9f810b2` |
| Providers do Riverpod para os dados da Home | Aditivo | William Estevam | `9f810b2` |
| Atualização do README e do CHANGELOG | c) ii | João Miguel | `a834c1c` |

**Resultado:** o app entra sozinho com uma sessão anônima do Firebase durante a splash (se não houver internet, segue sem sessão e tenta de novo na próxima abertura). O semáforo da Home consome o backend `airQuality` (Cloud Functions), que calcula o IQAr brasileiro e o risco respiratório a partir do Open-Meteo. O app guarda o último índice recebido e, se o backend falhar ou demorar mais de 10 s, mostra esse índice com o aviso "Desatualizado". O perfil passou a ser real: começa como "Usuário", o nome pode ser editado e cada denúncia enviada soma 50 XP, tudo salvo só no aparelho. Os testes automatizados foram corrigidos para rodar sem rede, GPS e Firebase (19 testes passando).

**Pendências levadas para a Sprint 4:** as denúncias ainda não são gravadas no Firestore, o mapa continua simulado e o estado offline da Nova Denúncia continua apenas visual. A autenticação anônima precisa estar ativada no console do Firebase (Authentication → Método de login → Anônimo).

---

## Sprint 4 — Até 01/12 · Concluída

**Objetivo:** concluir as funcionalidades do aditivo, garantir a qualidade e preparar a entrega final.

| Entrega | Item da avaliação | Responsável | Commit | Status |
| :--- | :---: | :--- | :---: | :---: |
| CRUD de denúncias no Firestore (criar, listar, confirmar e marcar como resolvida), com regras de segurança e suporte offline | a) iv | Rian Vinícius | `8796bc6` | Concluída |
| Correção da câmera ao conceder a permissão no primeiro uso | Aditivo | Rian Vinícius | `f7a2ef9` | Concluída |
| Guias de saúde (RF10), alerta de ar crítico (RF12), remoção do EXIF (RNF02), fila offline com envio só no Wi-Fi (RNF04) e previsão sazonal com dados reais | Aditivo | William Estevam | `fbb5b83`, `0c338ed`, `298d270` | Concluída |
| Compressão da foto, remoção de EXIF (JPEG/PNG/WebP), envio sequencial texto → foto e sincronização em segundo plano no Wi-Fi (`WorkManager`) | Aditivo / RNF02 / RNF04 | João Miguel / Rian Vinícius | `0c338ed`, `fb2e46a`, `8a1783d`, `af935c0` | Concluída |
| Mapa real com OpenStreetMap (`flutter_map`) no lugar do Google Maps: marcadores coloridos, agrupamento de focos, cache offline, localização do usuário, busca de bairros (`Nominatim`) e vento atual | Aditivo | João Miguel | `fb2e46a` | Concluída |
| Otimização do mapa para aparelhos de entrada (RNF03: marcadores em até 3 s) | Aditivo | João Miguel | `de669b0` | Concluída (validação em aparelho físico durante testes de campo) |
| Moderação e integridade no servidor: fotos embaçadas, 3 votos de resolução, trava de confirmações (`confirmacoes_sessao`), sinalização de spam (`sinalizacoes_spam`), bloqueio > 5 km (`RF08`), categoria `Outros` (`RF05`) e expiração em 30 dias | RF05, RF08, RF09, CRUD D | João Miguel / equipe | `fb2e46a`, `5798d54`, `8a1783d` | Concluída |
| Perfil integrado: XP por denúncia e validação, avisos no sino, garantia fixa de anonimato e `Firebase App Check` | Aditivo / RNF02 | João Miguel | `fb2e46a`, `8a1783d` | Concluída |
| Favoritos de locais monitorados (Mapa/Perfil), histórico diário e gráfico nativo em `CustomPaint` | Aditivo | Equipe | `8a1783d` | Concluída |
| Filtro do mapa por intervalo de tempo (`RF11`: 24h, 7d, 30d) | RF11 | Equipe | `8a1783d` | Concluída |
| Exportação dos dados regionais em `.PDF` e `.CSV` | Aditivo | Equipe | `8a1783d` | Concluída |
| Painel consolidado para gestores públicos no Perfil (estatísticas por período, categorias e gráfico) | Aditivo / RF16 | João Miguel | `8b2da5e` | Concluída |
| Comparação da qualidade do ar entre a localização atual e os favoritos | Aditivo / RF15 | João Miguel | `229927e` | Concluída |
| Cache do IQAr com validade de 30 min, atualização de hora em hora em 2º plano e alertas a partir do nível escolhido | Aditivo / RF12 | João Miguel | `6333297` | Concluída |
| Filtros do mapa em folha inferior e períodos do painel sem cortar em telas de 360 dp (Android 8) | RNF05 | João Miguel | `0756560` | Concluída |
| Exportação `.PDF` / `.CSV` salva na pasta Downloads do Android | Aditivo / RF16 | João Miguel | `f334aea` | Concluída |
| Card "Água da torneira" na aba Saúde com orientações de água segura | Estudo de caso / RF14 | João Miguel | `e58b967` | Concluída |
| Revisão de Clean Architecture e ampliação da suíte de testes automatizados | Aditivo | Todos | `8a1783d` e commits seguintes | Concluída (95 testes passando) |
| Modelagem técnica final (casos de uso, classes, banco, mapeamento Dart ↔ Firestore e fluxo de navegação) em `docs/modelagem.md` | b) i a v | João Miguel | `635b748` | Concluída |
| Revisão final da documentação, README e CHANGELOG | b), c) ii | João Miguel / equipe | `46dc72e`, `22e54a7`, `635b748` | Concluída |
| Apresentação para a defesa em 02/12 | Observação 2 | Todos | — | Pronta para apresentação |

**Resultado final:** o aplicativo entrega o ciclo completo de monitoramento (Open-Meteo direto com arredondamento de coordenadas e IQAr CONAMA local), histórico diário com gráfico e sintomas, locais favoritos com comparação entre regiões, atenção com a água da torneira, alertas a partir do nível escolhido, notificação anônima (JPEG/PNG/WebP sem EXIF, fila completa offline/4G → Wi-Fi inclusive em 2º plano via WorkManager no Android), mapa colaborativo real (filtros por categoria e período, validação comunitária <= 5 km, anti-spam e expiração em 30 dias), painel para gestores e exportação em `.PDF` e `.CSV` para a pasta Downloads, mantendo custo zero no plano Spark (`docs/firebase-setup.md`).

**Mudanças de planejamento:** para manter o custo zero (plano gratuito Spark), o Google Maps foi trocado pelo OpenStreetMap e o Firebase Storage pelo Cloud Firestore. As regras de segurança do Firestore foram ampliadas para as fotos e para a moderação e testadas no emulador do Firebase.

---

## Rotina das sprints

1. **Quarta-feira (aula):** checkpoint com a professora e divisão das tarefas da semana.
2. **Durante a semana:** cada integrante desenvolve na própria branch e abre pull request para a `dev`.
3. **Até terça-feira, 23h59:** revisão dos pull requests, teste no emulador, merge na `main` e atualização do CHANGELOG.
