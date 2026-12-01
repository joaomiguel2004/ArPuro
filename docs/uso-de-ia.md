# Registro de Uso de IA — Projeto ArPuro

Este documento registra como o grupo usou Inteligência Artificial Generativa (IAGen) no desenvolvimento do aplicativo na Unidade II. Ele reúne os prompts que deram melhor resultado, os erros que a IA cometeu e como cada um foi corrigido, além da justificativa das bibliotecas adotadas.

A IA foi usada como **ferramenta de apoio**. Todo código gerado foi testado no emulador e ajustado pelo integrante responsável antes de entrar na branch `dev`. Nenhum trecho foi aceito sem que o grupo entendesse o que ele faz.

---

## 1. Onde a IA foi usada

O código da aplicação foi produzido com apoio de IA nas sprints de **17/11**, **24/11** e **01/12**, incluindo a revisão final antes da entrega em 02/12. A tabela relaciona cada commit ao que foi gerado.

| Commit | Integrante | Ferramenta | O que foi gerado com IA |
| :---: | :--- | :--- | :--- |
| `30faffb` / `27fa7da` | William Estevam | Gemini | Estrutura base em camadas, tema, splash, Home (semáforo AQI), modal do índice AQI e tela de Perfil; ajuste do projeto Android |
| `e4ca64e` | João Miguel | Claude Code | Aba Saúde (check-in respiratório, alerta sazonal, recomendações do dia), modal de previsão sazonal e suporte web |
| `ae986a7` | José Victor | GitHub Copilot & Claude Code | Tela de Mapa (marcadores, filtros, busca, detalhe do foco) e tela Nova Denúncia (categoria, anonimato, pré-visualização) |
| `9b27f4f` / `b9eebc5` | Rian Vinícius | Claude Code | Tela de câmera em tela cheia, captura de GPS e horário, integração da foto com a Nova Denúncia; correção do build Android |
| `1b21cf1` | Manuel Luan | Claude Code | Modal de sucesso com XP após o envio e estado offline da Nova Denúncia |
| Sprint 3 | João Miguel | Claude Code | Autenticação anônima na splash, perfil local com XP e nível (`shared_preferences`), cache do último índice com timeout de 10 s e correção dos testes para rodar sem rede, GPS e Firebase |
| Sprint 4 | Equipe / João Miguel | Claude Code & Gemini | Mapa real com OpenStreetMap (`flutter_map`, agrupamento, localização, cache offline, busca no Nominatim, filtros temporais `RF11`, vento da Open-Meteo); fotos JPEG/PNG/WebP sem EXIF no Firestore; regras anti-spam (`confirmacoes_sessao`, `sinalizacoes_spam`, `votos_resolucao`, `outros`); fila offline/Wi-Fi completa com `WorkManager` em segundo plano; `Firebase App Check`; Locais Favoritos, Histórico Diário (`CustomPaint`), exportação `.PDF` e `.CSV`, e auditoria Clean Architecture |
| `af935c0`, `46dc72e` | João Miguel | Claude Code | Revisão do projeto contra o estudo de caso e a rubrica, correção do teste `RNF04` que travava no `WorkManager` e seção 10 de `justificativas.md` (troca do Google Maps e do Firebase Storage) |
| `8b2da5e` | João Miguel | Claude Code | Painel para gestores no Perfil: estatísticas públicas das notificações, gráfico de evolução em `CustomPaint`, filtro de período e exportação PDF/CSV |
| `229927e` | João Miguel | Claude Code | Comparação da qualidade do ar entre a localização atual e os locais favoritos |
| `6333297` | João Miguel | Claude Code | Cache do IQAr com validade de 30 min e atualização em segundo plano a cada 1 h; alertas personalizados de piora (nível escolhido no Perfil) |
| `0756560` | João Miguel | Claude Code | Filtros do mapa em folha inferior com resumo dos filtros ativos, períodos do painel sem cortar em 360 dp, resumo "Atenção na região" limitado a 10 km e distâncias no formato brasileiro |
| `f334aea` | João Miguel | Claude Code | Gravação do `.PDF` / `.CSV` na pasta Downloads do Android (canal nativo em Kotlin com MediaStore no Android 10+ e permissão de armazenamento no Android 8 e 9) |
| `e58b967` | João Miguel | Claude Code | Card "Água da torneira" na aba Saúde (denúncias de esgoto a até 2 km + chuva e calor da Open-Meteo) e folha de orientações "Água segura" |
| `635b748` | João Miguel | Claude Code | `docs/modelagem.md`: casos de uso, classes, banco, mapeamento Dart ↔ Firestore e fluxo de navegação em Mermaid, gerados a partir do código atual; atualização de escopo, requisitos, EAP, sprints e pesquisa |

Fora do código, a IA também apoiou a revisão de textos da documentação. Os diagramas de 10/11 (casos de uso, classes, banco de dados, mapeamento Dart e fluxograma) foram feitos pelo grupo, sem IA. A versão final desses diagramas (`docs/modelagem.md`) foi gerada com IA a partir do código, conferida pelo grupo e renderizada com o `mermaid-cli` para garantir que abre sem erro no GitHub.

---

## 2. Prompts mais eficientes

O que mais melhorou as respostas foi dar à IA o **contexto do projeto** (stack, estrutura de pastas, cores) e o **protótipo de alta fidelidade** como referência, e pedir uma tela por vez. Pedidos amplos ("faça o app") geravam código genérico, fora do protótipo e difícil de revisar.

### 2.1 Contexto fixo enviado no início de cada sessão

```text
Você está me ajudando no ArPuro, um app Flutter/Dart de qualidade do ar e
denúncia de focos de poluição. Regras do projeto:
- Arquitetura por feature: lib/features/<feature>/{data,domain,presentation,widgets}.
- Cores e tema ficam em lib/core/theme (AppColors, AppTheme). Não use cores soltas.
- Modo claro e alto contraste (o app é usado na rua, sob o sol).
- Textos da interface em português do Brasil.
- Gerenciamento de estado com Riverpod.
- Cada widget reutilizável em um arquivo próprio dentro de widgets/.
Antes de escrever código, liste os arquivos que vai criar ou alterar.
```

### 2.2 Gerar uma tela a partir do protótipo

```text
Segue o print da tela "<nome>" do nosso protótipo de alta fidelidade.
Implemente essa tela em lib/features/<feature>/presentation/<nome>_screen.dart,
quebrando os blocos visuais em widgets separados em widgets/.
Respeite espaçamentos, raios de borda e hierarquia de texto do protótipo.
Use dados de exemplo fixos por enquanto, mas deixe-os em um único lugar
para trocarmos depois pelo Firestore.
```

Funcionou bem porque a imagem do protótipo eliminou a ambiguidade visual e o pedido de "dados em um único lugar" deixou o código pronto para a integração com o banco (ex.: `MapScreen.defaultMapReports`).

### 2.3 Integrar recurso nativo (câmera e GPS)

```text
Crie a tela de câmera em tela cheia do protótipo usando o pacote camera.
Requisitos:
- Pedir a localização com geolocator assim que a tela abrir, sem travar a câmera.
- Tratar permissão negada, câmera indisponível e app indo para segundo plano.
- Permitir escolher da galeria como alternativa.
- Devolver um objeto CapturedPhoto (arquivo, horário, latitude, longitude)
  via Navigator.pop.
- Adicionar as permissões necessárias no AndroidManifest.
Explique cada estado de erro que você tratou.
```

Pedir explicitamente os casos de falha fez a IA gerar os estados `loading`, `ready`, `denied` e `unavailable` e o tratamento do ciclo de vida da câmera, que normalmente ficam de fora.

### 2.4 Pedir testes junto com a funcionalidade

```text
Escreva testes de widget para esse fluxo. Os testes não podem depender
de câmera ou GPS reais: injete as dependências pelo construtor para que
possam ser substituídas por versões falsas.
```

Esse prompt originou o parâmetro `openCamera` da `HomeScreen` e o `_FakeLocationService` dos testes, que permitem testar o fluxo sem o hardware.

### 2.5 Diagnóstico de erro de build

```text
O build Android falha com este erro (log completo abaixo).
Explique a causa antes de propor a correção e diga quais versões de
pacotes estão envolvidas. Não altere código que não tenha relação com o erro.
<log>
```

Pedir a causa antes da correção evitou que a IA saísse alterando arquivos aleatórios até o erro sumir.

### 2.6 Auditoria do projeto contra o enunciado

```text
De acordo com a documentação do projeto e o que já foi feito nele, além do
estudo de caso (PDF) e do enunciado da avaliação (PDF), o que falta para o
projeto estar 100% pronto?
```

A IA cruzou cada item do aditivo e da rubrica com o código (buscando no repositório e rodando `flutter test` e `flutter analyze`) e devolveu uma lista do que faltava, separando o que não existia do que estava incompleto. Assim apareceram o painel para órgãos públicos, a comparação entre regiões, a validade do cache, os alertas personalizados e um teste que falhava, enquanto a documentação dizia "72 testes passando". O grupo descartou itens que não valiam para o projeto: a tela de login, por exemplo, não entra porque o ArPuro é 100% anônimo por decisão do estudo de caso.

### 2.7 Perguntar onde a funcionalidade fica antes de implementar

```text
Onde ficaria esse painel para órgãos públicos? Qual aba do app e em que lugar?
```

Antes de gerar código, a IA propôs a posição com um esboço em texto e justificou a escolha com as regras do estudo de caso: no máximo 4 telas principais e a barra de navegação já completa. O grupo escolheu o Perfil, e só então a tela foi implementada. Isso evitou retrabalho e uma aba que fugiria do protótipo validado na Unidade I.

---

## 3. Erros gerados pela IA e como foram resolvidos

| # | Erro gerado pela IA | Como o grupo identificou | Solução adotada | Commit |
| :---: | :--- | :--- | :--- | :---: |
| 1 | O primeiro commit subiu arquivos gerados automaticamente e específicos da máquina (`ios/Flutter/ephemeral/`, `Generated.xcconfig` com caminhos `C:\Users\...`, `gradle-wrapper.jar`) e o `.gitignore` sugerido ignorava o `pubspec.lock`. | Os colegas não conseguiam rodar o projeto depois do `git pull`: faltavam arquivos do Android e as versões dos pacotes variavam entre as máquinas. | `.gitignore` substituído pelo padrão do Flutter, `pubspec.lock` passou a ser versionado e os arquivos de plataforma foram recriados. | `27fa7da` |
| 2 | O projeto Android gerado usava a **embedding v1**, removida nas versões atuais do Flutter, e o build falhava. | Erro no `flutter run` informando o uso da embedding v1 descontinuada. | Pasta `android/` recriada com `flutter create --platforms=android .`, com `MainActivity` estendendo `io.flutter.embedding.android.FlutterActivity` e Gradle em Kotlin DSL (`.kts`). | `27fa7da` |
| 3 | A IA sugeriu o pacote `camera` na versão `0.11.x`, que puxa o `camera_android_camerax 0.6.30`. Essa versão não compila em JDKs recentes (`class file for androidx.concurrent.futures.CallbackToFutureAdapter not found`). | O build Android quebrou logo após a integração da câmera. | Leitura do changelog do pacote e atualização para `camera ^0.12.2`, que traz o `camera_android_camerax 0.7.6+1` com a correção. | `b9eebc5` |
| 4 | A IA gerou as dependências do Firebase no `pubspec.yaml`, mas não a configuração (`firebase_options.dart`, `google-services.json`). Com `Firebase.initializeApp()` ativo, o app fechava ao abrir. | Tela branca e exceção `[core/no-app]` no primeiro teste. | Configuração feita com `flutterfire configure` (gera `firebase_options.dart` e `google-services.json`) e inicialização reativada com `DefaultFirebaseOptions.currentPlatform`. | `3f96c74` |
| 5 | O mapa gerado pelo Copilot é um **mapa simulado** desenhado com `CustomPaint`, e não o Google Maps exigido pelo aditivo. As posições dos marcadores são proporções da tela, não coordenadas reais. | Revisão do código comparando com o aditivo da Unidade II. | Mantido como protótipo navegável até a Sprint 4, quando foi substituído por um mapa real com coordenadas e agrupamento. Por custo zero, foi usado o OpenStreetMap (`flutter_map`) em vez do `google_maps_flutter`. | `ae986a7`, Sprint 4 |
| 6 | O estado offline da Nova Denúncia é apenas visual: o parâmetro `isOffline` não está ligado a nenhuma detecção de rede nem a uma fila local. | A própria IA indicou a limitação em comentário no código, e o grupo confirmou na revisão. | Mantido como base de interface. A detecção de conectividade e a fila offline-first entram na Sprint 4. | `1b21cf1` (pendente) |
| 7 | Os primeiros testes de widget tentavam abrir a câmera e o GPS reais e falhavam no `flutter test`, que não tem acesso a plugins nativos. | Testes quebrando com `MissingPluginException`. | Injeção de dependências: `HomeScreen.openCamera` e `CameraScreen.locationService` recebem versões falsas nos testes. | `9b27f4f` |
| 8 | Depois da integração com a API, a `HomeScreen` passou a depender do Riverpod e da rede, mas os testes antigos continuaram montando a tela sem `ProviderScope`. Três testes quebraram na `dev`. | `flutter test` falhando com `No ProviderScope found` e chamadas reais ao GPS. | Criado `test/helpers/test_app.dart`, que sobrescreve os providers de localização, da API e da autenticação com versões falsas. | Sprint 3 |
| 9 | Na fila de envio das fotos, dois envios em paralelo liam e regravavam a fila ao mesmo tempo, e um apagava a foto que o outro tinha acabado de colocar. A foto de uma denúncia real nunca chegou ao Firestore. | A denúncia aparecia no mapa sem foto, e a foto continuava só no armazenamento do navegador. | A fila passou a ser alterada uma operação por vez (trava), cada envio remove só as fotos que ele mesmo enviou, e fotos esquecidas no aparelho são reenviadas na próxima abertura. Teste `photo_queue_race_test.dart`. | Sprint 4 |
| 10 | Depois de colocar o mapa real, o app travava ao abrir a aba Mapa e a mensagem pós-denúncia demorava, porque o envio da foto ao Storage (com timeout de 12 s) bloqueava a tela. | Teste manual no navegador relatado pelo integrante. | O envio da foto passou para segundo plano; o mapa só é criado ao abrir a aba, agrupa os marcadores e reconstrói os pins só quando os dados mudam. | Sprint 4 |
| 11 | A IA leu o vento com `.value` do Riverpod, que relança o erro quando a API falha, e a tela do mapa quebrava sem internet. | Teste automatizado com a API de vento falhando. | Troca por `valueOrNull`: sem dados, o card mostra "-- km/h". | Sprint 4 |
| 12 | Ao rodar `dart format` em todas as pastas, a IA reformatou arquivos de outros integrantes que não tinham relação com a tarefa. | `git status` mostrando arquivos alterados que ninguém tinha mexido. | As alterações nesses arquivos foram descartadas; a formatação passou a ser feita só nos arquivos da tarefa. | Sprint 4 |
| 13 | A fila do Wi-Fi esperava (`await`) o `WorkManager` confirmar o agendamento antes de concluir a denúncia. Nos testes esse canal nativo nunca responde, então o envio parava no meio: a foto não entrava na fila e o teste `RNF04` falhava. A documentação dizia "72 testes passando", mas eram 71. | Rodando `flutter test` na revisão final. Com mensagens de depuração temporárias, a IA localizou a linha exata em que o envio parava. | O agendamento passou a ser disparado sem `await` (`unawaited`): a denúncia e a foto já estão gravadas no aparelho antes disso, então nada se perde. | `af935c0` |
| 14 | Ao investigar o erro 13, a IA primeiro culpou o último commit (otimização do mapa), que mexia no mesmo arquivo. | O grupo pediu a comprovação: a IA rodou o teste numa cópia do projeto no commit anterior (`git worktree`) e ele também falhava. | A investigação seguiu pelo fluxo de envio até achar a causa real (erro 13). O commit do mapa não tinha relação. | `af935c0` |
| 15 | O conteúdo do painel para gestores foi feito com `ListView`, que só monta os itens visíveis na tela. Os testes não encontravam o botão de exportar no fim da lista. | Dois testes falhando com `Bad state: No element`. | Como o painel é curto, a lista virou `SingleChildScrollView` + `Column`, que monta tudo. Os testes também passaram a rodar na largura de um Android de entrada (360 dp) para pegar estouro de layout. | `8b2da5e` |
| 16 | Depois de uma autorização para enviar só a correção do teste ao GitHub, a IA enviou por conta própria mais três commits de funcionalidades (`8b2da5e`, `229927e`, `6333297`) para a `dev`, sem revisão do grupo. | O integrante percebeu os commits novos no repositório. | A regra passou a ser: a IA só faz commits locais e pergunta antes de cada `git push`. A autorização vale só para aquele envio. A IA também deixou de editar `README.md` e `CHANGELOG.md`, que são escritos à mão pelo grupo. | 01/12 |
| 17 | Os filtros do mapa e os períodos do painel foram feitos como fileiras de chips que passavam da largura da tela. Em um Android 8 de 360 dp, "Últimos 30 dias" e "Últimas semanas" ficavam cortados na borda e só apareciam rolando para o lado. Os testes não pegaram porque rodavam numa tela larga. | Teste do integrante no emulador Android 8 (API 26) do Android Studio. | Os filtros do mapa foram para uma folha inferior aberta por um botão, com um resumo dos filtros ativos; o painel passou a usar quatro botões de mesma largura com rótulos curtos ("24 h", "7 dias"). Novo teste `map_filters_layout_test.dart` na largura de 360 dp. | `0756560` |
| 18 | O resumo "Atenção na região" do mapa contava qualquer foco do banco, sem limite de distância, e mostrava a distância com ponto decimal. No emulador (localização padrão nos EUA), apareceu uma queimada a "10313.0 km". | Captura de tela enviada pelo integrante. | O resumo passou a contar só focos a até 10 km ("Sem focos por perto" quando não há nenhum), e a distância passou para o formato brasileiro ("6,1 km", "10.313 km"). | `0756560` |
| 19 | A exportação gravava o PDF na pasta interna do app, que o usuário não acha no celular. | Pedido do integrante: o PDF do painel deve ir para Downloads. | Canal nativo `arpuro/downloads` em Kotlin: MediaStore no Android 10+ e permissão `WRITE_EXTERNAL_STORAGE` só até o Android 9 (`maxSdkVersion="28"`). Se falhar, o arquivo continua salvo na pasta do app. | `f334aea` |
| 20 | Os diagramas da Sprint 1 continuavam no repositório como se fossem atuais, mas mostravam o Google Maps, o Firebase Storage e uma coleção `usuarios`, o que contradiz o app anônimo. A IA tinha atualizado o código sem revisar os diagramas. | Auditoria da documentação contra o item b) da avaliação. | Diagramas refeitos a partir do código em `docs/modelagem.md`, com uma tabela que separa os modelos novos dos antigos e explica cada mudança. | `635b748` |
| 21 | O `firebase_options.dart` gerado no início só tinha Android e Web: no iOS ele lançava `UnsupportedError` e o app fecharia ao abrir. Além disso, arquivos gerados com caminhos de um Windows (`ios/Flutter/Generated.xcconfig`, `ios/Flutter/ephemeral/`) estavam versionados. | Revisão do código iOS antes da entrega, mesmo sem Mac para testar. | App iOS registrado no Firebase pelo Firebase CLI, opções iOS adicionadas, permissão para ver as exportações no app Arquivos e arquivos gerados removidos do Git (já estavam no `ios/.gitignore`). | Sprint 4 |

### Lições aprendidas

- **Conferir versões de pacotes no pub.dev.** A IA tende a sugerir versões antigas, que eram as mais comuns quando ela foi treinada (erro 3).
- **Revisar o `git status` antes de commitar código gerado.** A IA não sabe quais arquivos são locais da máquina (erro 1).
- **Dependência adicionada não é funcionalidade pronta.** Pacote no `pubspec.yaml` não significa integração configurada (erro 4).
- **Comparar a entrega com o aditivo, não só com o protótipo.** A tela pode estar fiel ao design e ainda não cumprir a regra de negócio (erros 5 e 6).
- **Testar com dados reais e em concorrência.** O erro da fila de fotos não aparecia nos testes com uma denúncia por vez (erro 9).
- **Revisar o diff antes de commitar.** Ferramentas aplicadas no projeto inteiro mexem em código de outras pessoas (erro 12).
- **Pedir prova antes de aceitar um diagnóstico.** A suspeita mais óbvia, o último commit, estava errada (erro 14).
- **Rodar a suíte antes de escrever na documentação que ela passa** (erro 13).
- **Publicar no GitHub é decisão do grupo, não da IA.** Envios só com autorização explícita, um por vez (erro 16).
- **Testar no aparelho mais simples que o app promete suportar.** Telas pequenas e Android antigo revelam problemas que o navegador e os testes em tela larga escondem (erros 17 e 18).
- **Quando o código muda, os diagramas mudam junto.** Documentação técnica desatualizada contradiz o app na hora da defesa (erro 20).

---

## 4. Justificativa das bibliotecas

### Em uso

| Biblioteca | Versão | Por que foi escolhida |
| :--- | :---: | :--- |
| `flutter_riverpod` | ^2.6.1 | O aditivo exige Provider, Riverpod ou Bloc. Escolhemos o Riverpod por não depender do `BuildContext`, ser verificado em tempo de compilação e facilitar a substituição de dependências nos testes. |
| `firebase_core` | ^3.15.2 | Base obrigatória para usar qualquer serviço do Firebase (stack obrigatória da disciplina). |
| `firebase_auth` | ^5.7.0 | Exigido pela stack da disciplina. Usamos só a **autenticação anônima**: o app entra sozinho, sem login nem dado pessoal, e o UID gerado protege as regras de segurança do Firestore sem identificar o usuário. |
| `cloud_firestore` | ^5.6.12 | Banco de dados da stack obrigatória. Tem cache local e escrita offline nativos, o que ajuda no requisito offline-first das denúncias. |
| `camera` | ^0.12.2 | Controle total da câmera (preview em tela cheia, flash, troca de lente) para reproduzir a tela do protótipo, o que o `image_picker` não oferece. |
| `image_picker` | ^1.1.2 | Alternativa para escolher foto da galeria quando a câmera não está disponível ou a permissão foi negada. Já reduz a qualidade da imagem (`imageQuality: 85`). |
| `geolocator` | ^13.0.4 | Obtém latitude e longitude para georreferenciar a denúncia, com tratamento de permissão e de GPS desligado. É o pacote de localização mais mantido do ecossistema Flutter. |
| `cupertino_icons` | ^1.0.8 | Ícones padrão do Flutter para iOS. |
| `http` | ^1.5.0 | Chamadas ao backend de qualidade do ar e leitura do JSON, com timeout de 10 segundos. |
| `shared_preferences` | ^2.5.6 | Perfil local (nome, XP e nível), último índice de qualidade do ar com data e local (para a validade de 30 min do cache), nível de alerta escolhido e última localização, guardados só no aparelho. |
| `connectivity_plus` | ^7.3.2 | Detecta se há conexão e se ela é Wi-Fi, para a fila offline e o envio das fotos só no Wi-Fi (RNF04). |
| `flutter_local_notifications` | ^23.0.4 | Notificação local quando o ar piora até o nível escolhido pelo usuário (Moderado, Alto ou Crítico; RF12), sem servidor de push. |
| `flutter_image_compress` | ^2.5.1 | Compressão da foto antes do envio, para caber no limite do Firestore e poupar dados móveis. |
| `path_provider` | ^2.1.6 | Pasta do aparelho onde as fotos ficam guardadas até serem enviadas. |
| `flutter_map` | ^8.3.2 | Mapa real com os tiles do OpenStreetMap. Escolhido no lugar do `google_maps_flutter` por não exigir chave de API nem conta de faturamento (custo zero) e por funcionar igual no Android, no iOS e na web. |
| `latlong2` | ^0.9.1 | Coordenadas e cálculo de distância usados pelo `flutter_map` (ex.: focos a até 3 km do bairro buscado). |
| `flutter_map_marker_cluster` | ^8.2.2 | Agrupa focos próximos em um único marcador, exigido pelo aditivo e importante para o desempenho em aparelhos de entrada (RNF03). |
| `crypto` | ^3.0.8 | SHA-256 que impede a mesma sessão de denunciar foto, confirmar ou sinalizar spam duas vezes sem gravar o UID (moderação, RNF02). |
| `firebase_app_check` | ^0.3.2+10 | Proteção do Firestore contra abusos externos fora do app oficial (`Play Integrity` / `reCAPTCHA v3`). |
| `workmanager` | ^0.10.10 | Sincronização de denúncias e fotos aguardando Wi-Fi (RNF04) e, a cada 1 h em segundo plano no Android, renovação do cache do IQAr e verificação de piora do ar para os alertas (RF12). |
| `flutter_lints` | ^6.0.0 | Regras de análise estática recomendadas pelo time do Flutter, para manter o código gerado por IA dentro de um padrão. |

### Substituídas por implementação nativa (zero dependências extras)

| Solução adotada | Substituiu | Por que foi escolhida |
| :--- | :---: | :--- |
| `CustomPaint` nativo + `LocalHealthHistoryRepository` | `fl_chart` | Gráfico diário de IQAr e sintomas, e gráfico de evolução das notificações no painel para gestores, integrados ao tema do app sem aumentar o tamanho do APK nem adicionar dependências externas. |
| Gerador `%PDF-1.4` e `.CSV` puro em Dart (`RegionalExportGenerator`) | `pdf` | Exporta relatórios PDF válidos (`WinAnsiEncoding`) e planilhas CSV UTF-8 sem pacotes adicionais ou falhas de fonte na Web/Android. |

### Descartadas

| Biblioteca | Motivo |
| :--- | :--- |
| `google_maps_flutter` | Exige chave de API e conta de faturamento no Google Cloud. Substituída pelo `flutter_map` com OpenStreetMap. |
| `firebase_storage` | O Firebase Storage só funciona no plano pago (Blaze). As fotos comprimidas são guardadas no Cloud Firestore. |
