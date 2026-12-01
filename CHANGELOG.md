# Histórico de Alterações (CHANGELOG)

| Data | Alteração | 
| :---: | :--- | 
| **02/09** | Criação dos fundamentos iniciais da documentação do projeto, além da análise aprofundada do estudo de caso. |
| **09/09** | Criação da pesquisa.md, do benchmark.md, das personas.md e do PDF de apresentação, trazendo informações ainda mais relevantes sobre o projeto. |
| **16/09** | Criação do requisitos.md, em que constam os requisitos funcionais, não funcionais e as funcionalidades da aplicação. Juntamente, foi criado o apresentacaoRequisitos.pdf para apresentar o levantamento feito por nós. |
| **28/09** | Criação do prototipoBaixaFidelidade.pdf, prototipoAltaFidelidade.pdf e justificativas.md. Nesses arquivos trouxemos toda a prototipação e explicação das escolhas. |
| **29/09** | Criação do arquivo apresentacaoFinalUnidadeI.pdf, que traz tudo que foi desenvolvido durante a unidade. |
| **10/11** | Criação dos diagramas do projeto, do fluxograma e da modelagem do banco de dados. |
| **17/11** | Criação das telas da aplicação e implementação de funcionalidades básicas. |
| **20/11** | Criação da eap.md (EAP simplificada) e da uso-de-ia.md (registro de uso de IA, com os prompts mais eficientes, os erros da IA e a justificativa das bibliotecas). |
| **23/11** | Criação da sprints.md, com o planejamento do desenvolvimento em sprints, e da escopo.md, com o escopo do projeto. |
| **24/11** | Integração inicial da qualidade do ar e configuração do Firebase (Authentication anônimo + perfil local com XP e nível, cache do último índice com aviso "Desatualizado" e correção dos testes automatizados). |
| **29/11** | Substituição da coleta simulada por consulta direta ao Open-Meteo (custo zero sem Cloud Functions), cálculo local do IQAr CONAMA, CRUD de denúncias no Cloud Firestore (`denuncias_focos`), fotos comprimidas sem EXIF na coleção `fotos_denuncias`, fila Wi-Fi (`RNF04`) e moderação comunitária de fotos e resolução por 3 votos (`docs/moderacao.md`). |
| **30/11** | Mapa real com OpenStreetMap (`flutter_map` e agrupamento), busca de localidades via Nominatim, leitura de vento em tempo real, previsão sazonal real na aba Saúde e alertas locais críticos (`RF12`). |
| **01/12** | Fila completa (texto + foto) aguardando Wi-Fi sem perda em abertura offline (`WorkManager` em segundo plano no Android + sincronização sequencial sem condição de corrida), trava de confirmações por sessão (`confirmacoes_sessao`) e sinalização anti-spam (`sinalizacoes_spam`), bloqueio de validação acima de 5 km (`RF08`), categoria `Outros` (`RF05`), expiração de 30 dias no mapa, filtros temporais (`RF11`), remoção de EXIF/XMP em WebP e reamostragem na Web, garantia fixa de anonimato, `Firebase App Check`, arredondamento GPS no Open-Meteo, permissão automática Android 13+, Locais Favoritos, Histórico Diário com gráfico nativo, exportação `.CSV` e `.PDF`, e alinhamento estrito à Clean Architecture. |
