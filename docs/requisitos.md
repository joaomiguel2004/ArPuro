### 2.1 Funcionalidades

#### Funcionalidade 1
* **Nome:** Painel de Risco Respiratório (Semáforo do Ar)
* **Descrição:** Exibição imediata na tela inicial do nível de risco respiratório local (Verde = Baixo, Amarelo = Moderado, Vermelho = Crítico) baseado no Índice de Qualidade do Ar (AQI) atualizado via API geolocalizada.
* **Necessidade do usuário que atende:** Permite que pessoas com doenças respiratórias (asma, rinite, bronquite) tomem decisões rápidas no início do dia sobre realizar atividades ao ar livre ou usar medicação preventiva.
* **Justificativa:** É a funcionalidade central de prevenção passiva do aplicativo, oferecendo valor imediato e contínuo ao usuário assim que abre o app.

---

#### Funcionalidade 2
* **Nome:** Mapeamento Colaborativo de Focos de Poluição
* **Descrição:** Interface baseada em mapa interativo onde cidadãos registram e visualizam denúncias ambientais (queimadas, córregos poluídos, descarte de lixo, vazamento de esgoto) georreferenciadas.
* **Necessidade do usuário que atende:** Permite que a comunidade exponha e acompanhe os problemas ambientais do seu próprio bairro que não aparecem nos canais oficiais ou estações governamentais.
* **Justificativa:** Transforma o aplicativo de um mero visualizador de dados em uma plataforma ativa de engajamento cívico em tempo real.

---

#### Funcionalidade 3
* **Nome:** Captura e Registro com Foto e Geolocalização
* **Descrição:** Fluxo prático dentro do app que aciona a câmera para captura instantânea do foco de poluição, vinculando automaticamente as coordenadas de GPS do dispositivo.
* **Necessidade do usuário que atende:** Garante rapidez e veracidade na denúncia, evitando a necessidade de digitar endereços complexos ou preencher formulários extensos.
* **Justificativa:** Reduz o atrito no registro de ocorrências no momento em que o usuário presenciou a infração ambiental.

---

#### Funcionalidade 4
* **Nome:** Envio de Denúncias com Garantia de Anonimato
* **Descrição:** Todos os envios ocorrem de forma estritamente anônima por padrão, sem vincular Dados Pessoais Identificáveis (PII), UID do usuário no documento público ou cadastro obrigatório, com remoção automática de metadados EXIF das fotos.
* **Necessidade do usuário que atende:** Protege o cidadão contra retaliações ao denunciar infrações de empresas, vizinhos ou descartes clandestinos em comunidades.
* **Justificativa:** Remove a principal barreira de medo do usuário, maximizando o volume e a honestidade das denúncias registradas.

---

#### Funcionalidade 5
* **Nome:** Validação Comunitária de Denúncias ("Efeito Waze")
* **Descrição:** Botões de interação no mapa onde usuários em um raio de até 5 km da ocorrência podem confirmar a veracidade do foco ("Eu também vi isso"), indicar que foi resolvido ("Foi resolvido") ou sinalizar spam/trote. Trava por sessão anônima no servidor impede spam de confirmações; com 3 votos de resolução ou 3 sinalizações de spam de pessoas diferentes, o foco sai do mapa.
* **Necessidade do usuário que atende:** Garante que a comunidade consulte um mapa confiável com dados reais e atualizados por vizinhos.
* **Justificativa:** Mecanismo indispensável para filtrar spams e falsas denúncias em plataformas colaborativas anônimas.

---

#### Funcionalidade 6
* *Nome:* Dicas Personalizadas de Saúde e Prevenção
* *Descrição:* Exibição de cards informativos com orientações práticas de saúde condicionadas ao nível do semáforo do dia e ao perfil do usuário (ex: idosos, praticantes de esportes, pais de crianças).
* *Necessidade do usuário que atende:* Orienta o usuário sobre ações concretas para mitigar crises respiratórias (ex: "Umidifique o quarto", "Evite exercícios entre 10h e 16h").
* *Justificativa:* Conecta o indicador ambiental diretamente com o cuidado com a saúde, reforçando a proposta de valor healthtech.

---

#### Funcionalidade 7
* *Nome:* Sistema de Notificações de Alerta de Risco
* *Descrição:* Envio de notificações push configuráveis quando a qualidade do ar na região do usuário atingir níveis críticos (Amarelo ou Vermelho).
* *Necessidade do usuário que atende:* Mantém o usuário protegido sem a necessidade de abrir o aplicativo manualmente todos os dias.
* *Justificativa:* Aumenta a retenção e o engajamento do usuário, agindo como um tutor passivo de saúde.

---

#### Funcionalidade 8
* *Nome:* Histórico e Filtro de Ocorrências Locais
* *Descrição:* Ferramenta de busca e filtragem no mapa para visualizar denúncias por tipo de poluição (Ar, Água, Lixo/Esgoto) ou por período (últimas 24h, última semana).
* *Necessidade do usuário que atende:* Permite que moradores e pesquisadores entendam os problemas recorrentes de uma região específica.
* *Justificativa:* Fornece inteligência de dados locais para embasar cobranças comunitárias ou ações de órgãos ambientais.

---

#### Funcionalidade 9
* **Nome:** Atenção com a Água da Torneira
* **Descrição:** Card na aba Saúde que indica o nível de atenção com a água de beber (Sem alertas, Atenção ou Cuidado redobrado), combinando as denúncias de `Água / Esgoto` a até 2 km, a chuva das últimas 24 horas e os dias seguidos de calor acima de 30 °C. Traz orientações de "Água segura" (filtrar ou ferver, hipoclorito, contato com córregos, cianobactérias e limpeza da caixa d'água).
* **Necessidade do usuário que atende:** O objetivo do estudo de caso é informar o risco de respirar o ar local **ou beber a água da torneira**. Moradores perto de esgoto a céu aberto precisam saber quando redobrar o cuidado.
* **Justificativa:** Não há API pública com análise da água por bairro. O indicador usa dados que o app já tem (denúncias da comunidade e clima) e deixa claro que não substitui a análise oficial.

---

#### Funcionalidade 10
* **Nome:** Comparação entre Regiões
* **Descrição:** Tela que coloca lado a lado o IQAr da localização atual e dos locais favoritos, em ordem do melhor para o pior ar, com a diferença em pontos entre eles.
* **Necessidade do usuário que atende:** Ajuda o paciente com asma a escolher onde correr ou passar o dia, e o pesquisador a comparar bairros.
* **Justificativa:** Item do aditivo da Unidade II ("Permitir comparação entre bairros ou regiões").

---

#### Funcionalidade 11
* **Nome:** Painel para Gestores Públicos
* **Descrição:** Tela pública, aberta pelo Perfil, com as estatísticas consolidadas das notificações por período: total, ativas, resolvidas, expiradas, ocultas como spam, confirmações, taxa de resolução, focos por categoria e gráfico ao longo do tempo, com exportação em `.PDF` e `.CSV`.
* **Necessidade do usuário que atende:** Gestores de saúde e pesquisadores precisam de números prontos para planejar ações e montar relatórios para a prefeitura.
* **Justificativa:** Item do aditivo da Unidade II ("painel consolidado para órgãos públicos") e compromisso do estudo de caso ("dados públicos e exportáveis para prefeituras").

---

### 2.2 Requisitos funcionais

* **RF01 — Obtenção de Localização:** O sistema deve obter a localização via GPS do dispositivo para carregar os dados de qualidade do ar da região atual.
* **RF02 — Exibição do Semáforo:** O sistema deve exibir na tela inicial o painel "Semáforo" com o nível de risco (Verde, Amarelo, Vermelho) e o índice AQI atualizado.
* **RF03 — Captura de Mídia:** O sistema deve permitir que o usuário tire uma foto diretamente pelo aplicativo para anexar ao registro de denúncia.
* **RF04 — Registro de Coordenadas:** O sistema deve registrar automaticamente as coordenadas geográficas (latitude e longitude) no momento da criação da denúncia.
* **RF05 — Categorização de Ocorrências:** O sistema deve disponibilizar um seletor com categorias pré-definidas para a denúncia (`Queimada`, `Água / Esgoto`, `Lixo / Entulho`, `Indústria` e `Outros`).
* **RF06 — Envio Anônimo:** O sistema garante a publicação de todas as denúncias de forma anônima, sem exigir login ou fornecimento de dados pessoais e sem gravar o UID nos documentos públicos.
* **RF07 — Exibição de Mapa Interativo:** O sistema deve renderizar um mapa interativo exibindo marcadores personalizados para cada categoria de poluição reportada.
* **RF08 — Validação por Terceiros:** O sistema deve permitir que usuários próximos (raio de até 5 km) a um marcador confirmem a denúncia existente ("Eu também vi isso"), com proteção anti-duplicação por sessão no Firestore.
* **RF09 — Sinalização de Resolução e Spam:** O sistema deve permitir que usuários próximos sinalizem a resolução ("Foi resolvido") ou inexistência/spam de um ponto de poluição registrado, removendo-o do mapa ao atingir 3 votos/sinalizações distintos.
* **RF10 — Exibição de Guias de Saúde:** O sistema deve exibir cards de recomendações de saúde, check-in diário, tendência sazonal e histórico diário adequados ao risco e ao perfil respiratório.
* **RF11 — Filtragem de Dados:** O sistema deve permitir a filtragem de ocorrências no mapa por categoria e intervalo de tempo (`Últimas 24h`, `Última semana`, `Últimos 30 dias` ou `Todos os períodos`).
* **RF12 — Emissão de Alertas Push/Locais:** O sistema deve disparar notificações locais (em primeiro e segundo plano via `WorkManager`) quando o risco do ar atingir o nível escolhido pelo usuário (Moderado, Alto ou Crítico; padrão Alto), com no máximo um aviso a cada 6 horas para o mesmo nível.
* **RF13 — Busca de Localidades:** O sistema deve permitir que o usuário busque no mapa por endereços ou bairros específicos além de sua localização atual e salve locais favoritos.
* **RF14 — Atenção com a Água:** O sistema deve exibir um nível de atenção com a água da torneira a partir das denúncias de `Água / Esgoto` a até 2 km, da chuva das últimas 24 h e dos dias seguidos de calor, com orientações de proteção. Se o clima não estiver disponível, avalia só com as denúncias e avisa o usuário.
* **RF15 — Comparação de Regiões:** O sistema deve comparar o IQAr da localização atual com o dos locais favoritos, ordenando do melhor para o pior ar.
* **RF16 — Painel Consolidado:** O sistema deve exibir estatísticas públicas das notificações por período (24 h, 7 dias, 30 dias ou todo o histórico) e permitir exportá-las em `.PDF` e `.CSV`, salvas na pasta Downloads do Android.

---

### 2.3 Requisitos não funcionais

* **RNF01 — Usabilidade:** O usuário deve conseguir consultar a qualidade do ar da sua região e o painel de semáforo na tela principal em no máximo 1 (uma) interação após abrir o app (timeout máximo de 10 s com fallback imediato em cache). O último índice vale por 30 minutos: dentro desse prazo e a até 1,5 km do ponto salvo, o app usa o cache sem nova chamada à API.
* **RNF02 — Segurança e privacidade (LGPD):** O aplicativo remove metadados EXIF/XMP das imagens (JPEG, PNG e WebP), protege chamadas com Firebase App Check, arredonda coordenadas (~1 km) na consulta Open-Meteo e não grava UID/dados pessoais nos documentos do Firestore. (*Ressalva de arquitetura custo zero/Spark:* por não utilizar proxy em servidor pago, requisições diretas às APIs públicas Open-Meteo/OSM expõem o IP de origem do dispositivo a esses provedores.)
* **RNF03 — Desempenho:** O carregamento inicial dos marcadores de denúncias no mapa utiliza agrupamento (`flutter_map_marker_cluster`), lazy-mount da aba e cache local para permanecer abaixo de 3 segundos em conexões convencionais.
* **RNF04 — Conectividade:** Denúncias (dados + foto) feitas sem internet ou fora do Wi-Fi são salvas em fila persistente no aparelho e sincronizadas sequencialmente apenas quando houver Wi-Fi, inclusive em segundo plano no Android (`WorkManager`).
* **RNF05 — Compatibilidade e Dispositivos:** O aplicativo roda no Android 8.0 (API 26) ou superior e possui layout responsivo validado em telas compactas de 360 dp e escalas de fonte ampliadas (`1.3x`), sem textos cortados nos filtros do mapa e do painel.
* **RNF06 — Acessibilidade:** As cores do sistema "Semáforo" e dos marcadores do mapa acompanham rotulagem textual, contrastes elevados e ícones distintos para usuários daltônicos.

---

### 2.4 CRUD

Operações de dados referente à entidade principal **Denúncia de Poluição**:

* **C — Criadas:** **Necessário.** O usuário cria novos registros de focos de poluição enviando foto, localização, categoria e descrição opcional.
* **R — Consultadas:** **Necessário.** Qualquer cidadão pode consultar e visualizar as denúncias espalhadas no mapa e no feed do aplicativo.
* **U — Atualizadas:** **Necessário (Parcial/Controlado).** A atualização dos dados ocorre de forma colaborativa: usuários incrementam o contador de confirmações ("Eu também vi isso") ou votam que o foco "Foi resolvido". Com 3 votos de pessoas diferentes, o ponto passa a ser considerado resolvido e sai do mapa.
* **D — Excluídas:** **Não aplicável diretamente ao usuário comum.**
  * *Justificativa:* Para preservar a integridade histórica dos dados e evitar que infratores apaguem denúncias de terceiros, usuários comuns não têm permissão para deletar registros. A exclusão é restrita à moderação interna do sistema quando uma denúncia atinge um limite crítico de sinalizações de spam ou após expiração automática de prazo (30 dias sem novas confirmações).

---

### 2.5 Priorização

* **Essenciais (Indispensáveis para a proposta principal):**
  * Painel de Risco Respiratório (Semáforo do Ar)
  * Mapeamento Colaborativo de Focos de Poluição
  * Captura e Registro com Foto e Geolocalização
  * Envio de Denúncias com Garantia de Anonimato

* **Importantes (Agregam valor, mas não são fundamentais):**
  * Validação Comunitária de Denúncias ("Efeito Waze")
  * Dicas Personalizadas de Saúde e Prevenção
  * Sistema de Notificações de Alerta de Risco

* **Secundárias (Podem ser desenvolvidas posteriormente):**
  * Histórico e Filtro de Ocorrências Locais

* **Adicionadas pelo aditivo da Unidade II (implementadas na Sprint 4):**
  * Atenção com a Água da Torneira
  * Comparação entre Regiões
  * Painel para Gestores Públicos
