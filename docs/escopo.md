# Escopo do Projeto — ArPuro

## 1. Visão geral

O ArPuro é um aplicativo móvel em **Flutter/Dart com Firebase** que conecta a saúde respiratória da população à qualidade do ar. Ele funciona como um "boletim meteorológico da saúde": informa em linguagem simples o risco de respirar o ar local, sugere medidas de proteção e permite que o cidadão notifique focos de poluição com foto e GPS.

## 2. Objetivo

Entregar até **01/12/2026** um aplicativo funcional que:

1. Mostre o risco do ar da região em formato de semáforo, a partir de uma API pública.
2. Permita notificar focos de poluição em até 3 toques, com foto, GPS e opção de anonimato.
3. Exiba os focos notificados em um mapa colaborativo.
4. Oriente o usuário com dicas de proteção de acordo com o risco do dia.

## 3. Personas atendidas

| Persona | Perfil | Uso principal | O que o escopo entrega para ela |
| :--- | :--- | :--- | :--- |
| **Mariana Costa** (prioritária) | Engenheira ambiental e articuladora comunitária, com Android de entrada e plano pré-pago | Esporádico, para notificar focos durante o trabalho de campo | Notificação rápida com câmera e GPS, anonimato, mapa de focos, fotos comprimidas, funcionamento offline e exportação de dados |
| **Lucas Silveira** | Designer com asma moderada que corre ao ar livre | Diário, para checar o ar antes de sair | Semáforo do dia, risco em linguagem simples, guia de saúde, previsão sazonal e alertas de piora |

Os demais públicos do estudo de caso (professores, gestores públicos e pesquisadores) são atendidos pelo mapa público, pelas estatísticas e pela exportação de dados.

## 4. Dentro do escopo

### 4.1 Funcionalidades

| Módulo | Funcionalidades | Requisitos |
| :--- | :--- | :--- |
| **Acesso anônimo** | Autenticação anônima e automática pelo Firebase Auth ao abrir o app, sem tela de login, cadastro ou dado pessoal (ver seção 5.1) | Avaliação a) ii, RF06 |
| **Semáforo do ar** | Índice AQI via API pública (HTTP + JSON); tradução do MP10 em linguagem simples; classificação de risco (baixo, moderado, alto, crítico); cache com aviso "Desatualizado" se a API cair ou passar de 10 s; atualização automática | RF01, RF02 |
| **Notificação de focos** | Câmera e galeria; GPS e horário automáticos; categoria; envio anônimo; compressão da imagem e remoção do EXIF; foto guardada no Cloud Firestore (coleção `fotos_denuncias`) e enviada em segundo plano só com Wi-Fi; fila offline-first; moderação das fotos (seção 5.3) | RF03, RF04, RF05, RF06, RNF02, RNF04 |
| **Mapa colaborativo** | Focos em mapa real do OpenStreetMap (`flutter_map`) nas coordenadas do GPS, com marcadores coloridos por categoria e agrupamento de focos próximos; posição do usuário com margem de erro; filtro por categoria; busca por bairro ou cidade (Nominatim); vento atual (Open-Meteo); confirmação "Eu também vi isso" e votação "Foi resolvido" (o foco sai do mapa com 3 votos de pessoas diferentes) | RF07, RF08, RF09, RF11, RF13, RNF03 |
| **Saúde e proteção** | Guia de saúde por nível de risco; check-in de sintomas respiratórios; previsão sazonal | RF10 |
| **Perfil local e gamificação** | Perfil guardado só no aparelho, com nome padrão "Usuário" que pode ser trocado por um apelido; XP e nível ganhos por denúncia, por validação feita e por confirmação recebida; contadores de denúncias, validações feitas e validações recebidas; avisos no sino do Perfil (denúncia confirmada, denúncia resolvida e subida de nível); perfil de saúde e notificações de risco (ver seção 5.1) | Aditivo Unidade II |
| **Dados ambientais** | Favoritos de locais monitorados; histórico diário e gráficos; exportação em PDF | Aditivo Unidade II |
| **Alertas** | Alertas personalizados de piora da qualidade do ar | RF12 |

### 4.2 Requisitos técnicos

- Stack obrigatória: Dart, Flutter, Firebase Authentication (modo anônimo) e Cloud Firestore.
- Gerenciamento de estado com Riverpod.
- Arquitetura em camadas (Presentation, Domain e Data), organizada por feature.
- Modo claro e alto contraste para leitura sob o sol.
- No mínimo três testes automatizados.
- Execução em Android, inclusive em aparelhos básicos com GPS.

### 4.3 Entregáveis

- Código-fonte no repositório GitHub da equipe.
- Documentação técnica em `/docs`: casos de uso, diagrama de classes, modelagem do banco, mapeamento Dart ↔ Firestore, fluxo de navegação, registro de uso de IA, escopo, EAP e sprints.
- `README.md` com as responsabilidades reais de cada integrante e `CHANGELOG.md` atualizado.
- Apresentação e defesa do projeto em 02/12 e 09/12.

## 5. Fora do escopo

### 5.1 Decisão de projeto: aplicativo anônimo

O estudo de caso determina que o usuário deve poder notificar anonimamente, e o RF06 e o RNF02 proíbem exigir login ou guardar dados que identifiquem quem denunciou. Por isso o ArPuro **não tem login, cadastro nem identidade de usuário**.

Para cumprir a exigência de usar o Firebase Authentication sem ferir o anonimato, o app usa a **autenticação anônima** do Firebase:

- Ao abrir o app, a splash chama `signInAnonymously()` sem nenhuma ação do usuário.
- O Firebase gera um UID aleatório que não está ligado a nome, e-mail, telefone ou conta.
- O UID serve apenas para as regras de segurança do Firestore (só usuários autenticados pelo app podem gravar).
- O UID **não é gravado nas denúncias**, para que não seja possível ligar uma denúncia a quem a fez.

Assim, a "tela de login" pedida no item e) i é substituída pela splash com entrada anônima automática.

#### Perfil local e gamificação

Para engajar o usuário sem identificá-lo, o app tem um perfil com XP que existe **somente no aparelho**:

- Todo usuário começa como **"Usuário"**. Se quiser, pode trocar por um nome ou apelido na tela de Perfil.
- Cada denúncia enviada soma 50 XP, cada "Eu também vi isso" em denúncia de outra pessoa soma 10 XP e cada pessoa que confirma uma denúncia sua soma 5 XP. O modal "Alerta Registrado!" mostra o XP ganho.
- Para contar as confirmações recebidas, o aparelho guarda **só localmente** os IDs das denúncias que enviou e consulta o Firestore por esses IDs. O banco continua sem saber quem criou cada denúncia.
- Mudanças nas suas denúncias (confirmações e resolução) e subidas de nível geram avisos no sino do Perfil, também guardados só no aparelho.
- Nome, XP, nível, contadores e preferências ficam guardados localmente (`shared_preferences`) e **nunca são enviados ao Firebase**. As denúncias continuam anônimas mesmo para quem colocou o próprio nome.
- Não há backup: se o usuário trocar de celular, formatar ou apagar os dados do app, o perfil e o progresso são perdidos.

### 5.2 Decisão de projeto: custo zero

O projeto não terá nenhum gasto (restrição da seção 6). O plano pago do Firebase (Blaze) exige cartão de crédito mesmo dentro da cota gratuita, por isso o ArPuro usa só o plano gratuito (Spark) e serviços abertos. Isso mudou três itens planejados no início:

| Planejado | Adotado | Motivo |
| :--- | :--- | :--- |
| Google Maps (`google_maps_flutter`) | OpenStreetMap com `flutter_map` e agrupamento com `flutter_map_marker_cluster` | Sem chave de API nem conta de faturamento no Google Cloud. Funciona igual no Android, no iOS e na web. Exige o crédito "© OpenStreetMap" na tela. |
| Fotos no Firebase Storage | Fotos no Cloud Firestore, coleção `fotos_denuncias/{id da denúncia}`, até 700 KB | O Storage só funciona no plano Blaze. A foto fica fora do documento da denúncia para o mapa não baixar fotos ao listar os focos. |
| Backend `airQuality` em Cloud Functions | Consultas diretas à Open-Meteo (qualidade do ar e vento) | Cloud Functions também exigem o plano Blaze. |

A busca de bairros usa o Nominatim (geocodificador gratuito do OpenStreetMap), que permite no máximo uma busca por segundo; por isso o app só busca quando o usuário confirma a pesquisa.

### 5.3 Moderação das fotos

Sem detecção automática no servidor, a moderação combina três camadas gratuitas (detalhes e passo a passo da equipe em `docs/moderacao.md`):

1. **Denúncia pela comunidade:** botão "Denunciar foto imprópria". Com 3 denúncias, as regras do Firestore passam a recusar a leitura da foto, que some para todos.
2. **Foto embaçada:** a foto abre desfocada e só aparece quando o usuário toca.
3. **Revisão da equipe:** no Console do Firebase, a equipe marca a foto como `aprovada` ou `removida` no campo `fotoModeracao`.

### 5.4 Itens fora do escopo

| Item | Motivo |
| :--- | :--- |
| Login, cadastro, recuperação de senha e login social | O app é anônimo por definição do estudo de caso (seção 5.1). |
| Envio de nome, e-mail, foto ou qualquer dado pessoal ao servidor | Contraria o RNF02 (LGPD) e o compromisso de anonimato. O apelido opcional fica só no aparelho. |
| Backup ou sincronização do perfil entre aparelhos | Sem conta, não há como ligar dois aparelhos ao mesmo usuário. O perfil e o XP são perdidos ao trocar de celular ou formatar. |
| Ranking entre usuários | Exigiria enviar nome e XP ao servidor, o que quebraria o anonimato. |
| Versão iOS publicada | O grupo não tem Mac para compilar e assinar. O código é multiplataforma, mas os testes serão feitos só no Android. |
| Publicação nas lojas (Play Store / App Store) | Não é exigida pela disciplina. |
| Monitoramento da qualidade da água | Faz parte da missão, mas as APIs públicas não oferecem dados por bairro. Fica para uma versão futura. |
| Moderação manual de todas as denúncias antes da publicação | Substituída pela validação comunitária (confirmar ou votar que foi resolvido; são necessários 3 votos para resolver). Apenas as fotos passam por moderação (seção 5.3). |
| Detecção automática de imagens impróprias no servidor | Exige Cloud Functions, disponíveis só no plano pago do Firebase (seção 5.2). |
| Exclusão de denúncias pelo usuário | Decisão do CRUD da Unidade I: preservar o histórico e impedir que infratores apaguem registros. |
| Sensores próprios de medição | O app usa dados públicos e notificações dos cidadãos. |

## 6. Restrições

- **Prazo:** entregas semanais até terça-feira 23h59; entrega final até 01/12/2026.
- **Equipe:** 5 integrantes, em paralelo com outras disciplinas.
- **Custo zero:** apenas planos e serviços gratuitos (Firebase Spark, OpenStreetMap, Nominatim e Open-Meteo). Ver seção 5.2.
- **Dados móveis:** fotos comprimidas antes do envio e enviadas apenas com Wi-Fi.
- **Desempenho:** marcadores do mapa em até 3 segundos (RNF03), inclusive em aparelhos de entrada.
- **Uso de IA:** permitido, desde que registrado em `docs/uso-de-ia.md` e compreendido por todo o grupo.

## 7. Critérios de aceite

- O app compila e roda no emulador Android sem erros.
- A notificação de um foco é concluída em até 3 toques: abrir → câmera → enviar.
- Se a API de qualidade do ar falhar, o app mostra o último dado salvo com o aviso "Desatualizado".
- Uma denúncia feita sem internet é enviada automaticamente quando a conexão volta.
- O app abre e funciona sem pedir login ou dado pessoal; o perfil começa como "Usuário".
- Nome, XP e nível ficam só no aparelho e não aparecem em nenhum documento do Firestore.
- Nenhum documento de denúncia no Firestore guarda o UID ou outro dado que identifique o usuário.
- Uma foto com 3 denúncias da comunidade deixa de ser exibida para todos até a revisão da equipe.
- Pelo menos três testes automatizados passam no `flutter test`.
