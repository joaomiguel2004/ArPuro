# Estrutura Analítica do Projeto (EAP) — ArPuro

A EAP divide o projeto em entregas menores até o nível de pacote de trabalho. A versão é simplificada: três níveis, organizados por entrega.

## Diagrama

```mermaid
flowchart TD
    A[ArPuro - Aplicativo de Qualidade do Ar]

    A --> B[1. Gerenciamento]
    A --> C[2. Modelagem e Documentação]
    A --> D[3. Infraestrutura]
    A --> E[4. Interface]
    A --> F[5. Funcionalidades]
    A --> G[6. Qualidade]
    A --> H[7. Entrega Final]

    B --> B1[1.1 Escopo]
    B --> B2[1.2 EAP]
    B --> B3[1.3 Planejamento de sprints]
    B --> B4[1.4 README e CHANGELOG]

    C --> C1[2.1 Diagrama de casos de uso]
    C --> C2[2.2 Diagrama de classes]
    C --> C3[2.3 Modelagem do banco]
    C --> C4[2.4 Mapeamento Dart - Firestore]
    C --> C5[2.5 Fluxo de navegação]
    C --> C6[2.6 Registro de uso de IA]

    D --> D1[3.1 Projeto Flutter em camadas]
    D --> D2[3.2 Tema e identidade visual]
    D --> D3[3.3 Configuração do Firebase]
    D --> D4[3.4 Gerenciamento de estado]

    E --> E1[4.1 Splash com entrada anônima]
    E --> E2[4.2 Home - Semáforo]
    E --> E3[4.3 Mapa de focos]
    E --> E4[4.4 Câmera e Nova Denúncia]
    E --> E5[4.5 Saúde]
    E --> E6[4.6 Perfil local]
    E --> E7[4.7 Painel para gestores]
    E --> E8[4.8 Comparar regiões]

    F --> F1[5.1 Autenticação anônima]
    F --> F2[5.2 API de qualidade do ar e cache]
    F --> F3[5.3 CRUD de denúncias]
    F --> F4[5.4 Upload de fotos]
    F --> F5[5.5 Sincronização offline]
    F --> F6[5.6 Mapa OpenStreetMap]
    F --> F7[5.7 Alertas, histórico e PDF]
    F --> F8[5.8 Perfil local e XP]
    F --> F9[5.9 Cache com validade e alertas personalizados]
    F --> F10[5.10 Atenção com a água]
    F --> F11[5.11 Estatísticas e exportação para Downloads]

    G --> G1[6.1 Testes automatizados]
    G --> G2[6.2 Testes no emulador]
    G --> G3[6.3 Correção de bugs]

    H --> H1[7.1 Revisão da documentação]
    H --> H2[7.2 Apresentação]
    H --> H3[7.3 Entrega do repositório]
```

## Dicionário da EAP

| Código | Pacote de trabalho | Descrição | Status |
| :---: | :--- | :--- | :---: |
| **1** | **Gerenciamento** | | |
| 1.1 | Escopo | Definição do que está dentro e fora do projeto (`docs/escopo.md`) | Concluído |
| 1.2 | EAP | Este documento | Concluído |
| 1.3 | Planejamento de sprints | Divisão semanal das entregas (`docs/sprints.md`) | Concluído |
| 1.4 | README e CHANGELOG | Responsabilidades reais e histórico de mudanças | Contínuo |
| **2** | **Modelagem e Documentação** | | |
| 2.1 | Diagrama de casos de uso | Versão final com as regras do aditivo em `docs/modelagem.md`, seção 1 (modelo antigo da Sprint 1: `docs/caso_uso.jpg`) | Concluído |
| 2.2 | Diagrama de classes | Entidades de domínio, atributos, métodos e relacionamentos em `docs/modelagem.md`, seção 2 (modelo antigo: `docs/diagrama_classes.png`) | Concluído |
| 2.3 | Modelagem do banco | Coleções, subcoleções e dados guardados só no aparelho em `docs/modelagem.md`, seção 3 (modelo antigo: `docs/modelagem_banco_dados.png`) | Concluído |
| 2.4 | Mapeamento Dart - Firestore | Como as classes Dart viram documentos, em `docs/modelagem.md`, seção 4 (modelo antigo: `docs/Mapeamento_Dominio_Dart.jpg`) | Concluído |
| 2.5 | Fluxo de navegação | Conexão real entre as telas em `docs/modelagem.md`, seção 5 (modelo antigo: `docs/fluxograma_telas.jpg`) | Concluído |
| 2.6 | Registro de uso de IA | Prompts, erros e bibliotecas (`docs/uso-de-ia.md`) | Concluído |
| **3** | **Infraestrutura** | | |
| 3.1 | Projeto Flutter em camadas | Estrutura `lib/features/<feature>/{data,domain,presentation,widgets}` | Concluído |
| 3.2 | Tema e identidade visual | `AppColors` e `AppTheme` em modo claro e alto contraste | Concluído |
| 3.3 | Configuração do Firebase | `flutterfire configure`, `firebase_options.dart` e inicialização | Concluído |
| 3.4 | Gerenciamento de estado | Riverpod (`ProviderScope` configurado; providers por feature) | Concluído |
| **4** | **Interface** | | |
| 4.1 | Splash com entrada anônima | Splash que chama a autenticação anônima ao abrir. Não há tela de login, pois o app é anônimo (`docs/escopo.md`, seção 5.1) | Concluído |
| 4.2 | Home - Semáforo | Semáforo AQI, card de saúde e modal do índice | Concluído |
| 4.3 | Mapa de focos | Marcadores, filtros, busca e detalhe do foco | Concluído |
| 4.4 | Câmera e Nova Denúncia | Câmera, GPS, 5 categorias, garantia de anonimato, modal de sucesso e fila offline/Wi-Fi | Concluído |
| 4.5 | Saúde | Check-in respiratório, alerta amigável (+6h), tendência sazonal, gráfico de histórico diário e card "Água da torneira" com orientações | Concluído |
| 4.6 | Perfil local | Cartão com nome, nível e XP; estatísticas; avisos no sino; locais favoritos; perfil de saúde, notificações com nível do alerta e entrada do Painel para gestores | Concluído |
| 4.7 | Painel para gestores | Estatísticas por período, focos por categoria, gráfico ao longo do tempo e exportação `.PDF` / `.CSV` | Concluído |
| 4.8 | Comparar regiões | Ranking do IQAr da localização atual e dos favoritos, com a diferença em pontos | Concluído |
| **5** | **Funcionalidades** | | |
| 5.1 | Autenticação anônima | `signInAnonymously()` do Firebase Auth, sem login nem dado pessoal; UID usado só nas regras de segurança e travas por hash, nunca nas denúncias | Concluído |
| 5.2 | API de qualidade do ar e cache | Open-Meteo direto com arredondamento ~1 km, timeout de 10 s, cache regional e aviso "Desatualizado" | Concluído |
| 5.3 | CRUD de denúncias | Criar, listar, confirmar (com trava `confirmacoes_sessao` e raio <= 5 km), votar resolução (3 votos), sinalizar spam (3 votos) e expiração em 30 dias | Concluído |
| 5.4 | Upload de fotos | Compressão, remoção de EXIF (JPEG/PNG/WebP) e envio sequencial ao Cloud Firestore (`fotos_denuncias`); moderação (`docs/moderacao.md`) | Concluído |
| 5.5 | Sincronização offline | Fila local completa (denúncia + foto) aguardando Wi-Fi e reautenticação, inclusive em 2º plano no Android (`WorkManager`) | Concluído |
| 5.6 | Mapa OpenStreetMap | Mapa real com `flutter_map`, cache offline, marcadores coloridos, agrupamento, filtros por categoria e período (`RF11`), busca Nominatim e vento | Concluído |
| 5.7 | Alertas, histórico e PDF | Alerta de ar crítico/sensível em 1º e 2º plano, favoritos, histórico diário com gráfico `CustomPaint` e exportação `.PDF`/`.CSV` | Concluído |
| 5.8 | Perfil local e XP | Nome padrão "Usuário" editável, XP e nível por denúncia e por validação, contadores e avisos, tudo salvo só no aparelho com `shared_preferences` | Concluído |
| 5.9 | Cache com validade e alertas personalizados | IQAr salvo vale 30 min (a até 1,5 km); atualização de hora em hora em 2º plano; alerta a partir do nível escolhido (Moderado, Alto ou Crítico) | Concluído |
| 5.10 | Atenção com a água | Nível calculado com denúncias de esgoto a até 2 km, chuva de 24 h e calor seguido (Open-Meteo) | Concluído |
| 5.11 | Estatísticas e exportação para Downloads | `PublicDashboardStats` e gravação do `.PDF` / `.CSV` na pasta Downloads do Android (MediaStore no Android 10+, permissão de armazenamento no Android 8 e 9) | Concluído |
| **6** | **Qualidade** | | |
| 6.1 | Testes automatizados | Testes de unidade, widget, arquitetura (Clean Architecture) e layout em tela de 360 dp; 95 testes passando | Concluído |
| 6.2 | Testes no emulador | Execução do app completo no Android, inclusive em emulador Android 8.0 (API 26) | Concluído |
| 6.3 | Correção de bugs | Inclui erros de código gerado por IA | Concluído |
| **7** | **Entrega Final** | | |
| 7.1 | Revisão da documentação | Conferência de todos os itens da avaliação | Concluído |
| 7.2 | Apresentação | Slides e roteiro da defesa oral em 02/12 | Em andamento |
| 7.3 | Entrega do repositório | Link postado no Teams | Concluído |
