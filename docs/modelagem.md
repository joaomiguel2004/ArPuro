# Modelagem Técnica — ArPuro

Este documento reúne os artefatos do item **b)** da avaliação na **versão final** do aplicativo (01/12/2026): casos de uso, classes de domínio, banco de dados, mapeamento Dart ↔ Firestore e fluxo de navegação.

## Modelos novos e modelos antigos

| Artefato | **Modelo novo (versão final)** | Modelo antigo (Sprint 1, 10/11) |
| :--- | :--- | :--- |
| Casos de uso | [Seção 1](#1-diagrama-de-casos-de-uso) | `docs/caso_uso.jpg` |
| Diagrama de classes | [Seção 2](#2-diagrama-de-classes-modelos-de-domínio) | `docs/diagrama_classes.png` |
| Modelagem do banco (Firestore) | [Seção 3](#3-modelagem-do-banco-de-dados-cloud-firestore) | `docs/modelagem_banco_dados.png` |
| Mapeamento Dart ↔ Firestore | [Seção 4](#4-mapeamento-das-classes-dart-para-o-firestore) | `docs/Mapeamento_Dominio_Dart.jpg` |
| Fluxo de navegação | [Seção 5](#5-fluxo-de-navegação-real) | `docs/fluxograma_telas.jpg` |

**Os modelos novos são os que valem.** As imagens antigas foram feitas na Sprint 1, antes do código, e ficam no repositório como **histórico da modelagem inicial**. Os modelos novos foram feitos em Mermaid, que o GitHub mostra como diagrama direto na página, a partir do código atual.

### O que mudou da Sprint 1 para a versão final

| Modelo antigo dizia | Versão final | Motivo |
| :--- | :--- | :--- |
| Ator externo **Google Maps** | **OpenStreetMap** (`flutter_map`) e **Nominatim** para a busca | Custo zero: o Google Maps exige conta de faturamento (`docs/justificativas.md`, seção 10) |
| Ator externo **API Pública (CETESB)** | **Open-Meteo** (qualidade do ar, vento, chuva e temperatura); IQAr calculado no app com as faixas do CONAMA 506/2024 | A CETESB não tem API aberta com dados de todo o país; a Open-Meteo tem cobertura nacional e é gratuita |
| Bucket do **Firebase Storage** para as fotos | Coleção **`fotos_denuncias`** no Cloud Firestore (até 700 KB por foto) | O Storage só funciona no plano pago Blaze |
| Coleção **`usuarios`** com `usuarioId` e `usuarioId` (FK) nas denúncias | **Não existe coleção de usuários.** Nenhum documento guarda UID, nome ou apelido | Anonimato total (RF06, RNF02, `docs/escopo.md`, seção 5.1) |
| `alertas_personalizados`, `locais_monitorados`, `historico_indices` e `registros_sintomas` no Firestore | Guardados **só no aparelho** (`shared_preferences`) | Esses dados descrevem a saúde e os lugares da pessoa. Se fossem ao servidor, daria para identificá-la |
| Coleções `orientacoes_protecao` e `estatisticas_consolidadas` | Orientações no código do app; estatísticas calculadas no aparelho a partir das denúncias públicas (Painel para gestores) | Sem Cloud Functions no plano gratuito; as orientações não mudam com frequência |
| Sem moderação | Subcoleções `confirmacoes_sessao`, `votos_resolucao`, `sinalizacoes_spam` e `sinalizacoes_foto`, com ID = SHA-256 da sessão | Validação comunitária sem revelar quem votou (RF08, RF09) |
| Sem painel, comparação, alertas configuráveis nem água | Painel para gestores, Comparar regiões, alerta a partir do nível escolhido e card "Água da torneira" | Itens do aditivo da Unidade II e da missão do estudo de caso |

---

## 1. Diagrama de casos de uso

O Mermaid não tem um diagrama de casos de uso próprio. Por isso, os atores e sistemas externos aparecem como retângulos e os casos de uso do Sistema ArPuro como elipses. Uma seta pontilhada `include` vai do caso de uso para o comportamento que ele sempre inclui. Uma linha pontilhada `extend` liga o caso de uso base (à esquerda) ao comportamento opcional que o estende (à direita). Os itens marcados com ★ são novos em relação ao modelo antigo.

```mermaid
flowchart LR
    Cidadao["👤 Cidadão<br/>(anônimo)"]
    Gestor["👤 Gestor público /<br/>pesquisador"]
    OpenMeteo["🌐 Open-Meteo<br/>(ar, vento, chuva, temperatura)"]
    OSM["🌐 OpenStreetMap<br/>+ Nominatim"]
    Firebase["☁️ Firebase<br/>(Auth anônimo + Firestore)"]
    Comunidade["👥 Comunidade<br/>(outros usuários a até 5 km)"]

        UC1(["Consultar qualidade do ar<br/>(semáforo + risco)"])
        UC1a(["Exibir dado em cache<br/>'Desatualizado'"])
        UC1b(["Atualizar em 2º plano<br/>(validade de 30 min) ★"])
        UC2(["Notificar foco de poluição"])
        UC2a(["Capturar foto e GPS"])
        UC2b(["Comprimir foto e remover EXIF"])
        UC2c(["Guardar na fila offline<br/>(envio só no Wi-Fi)"])
        UC3(["Visualizar mapa de focos"])
        UC3a(["Filtrar por categoria e período"])
        UC3b(["Buscar bairro ou cidade"])
        UC4(["Validar foco<br/>(confirmar, resolvido, spam, foto imprópria) ★"])
        UC5(["Registrar sintomas respiratórios"])
        UC6(["Consultar dicas de proteção"])
        UC7(["Ver tendência sazonal<br/>(risco por estação e região)"])
        UC8(["Gerenciar locais favoritos"])
        UC9(["Comparar regiões ★"])
        UC10(["Configurar alertas de piora ★"])
        UC11(["Receber alerta de piora"])
        UC12(["Ver atenção com a água<br/>da torneira ★"])
        UC13(["Consultar painel para gestores ★"])
        UC14(["Exportar dados em PDF / CSV"])

    Cidadao --- UC1
    Cidadao --- UC2
    Cidadao --- UC3
    Cidadao --- UC5
    Cidadao --- UC6
    Cidadao --- UC7
    Cidadao --- UC8
    Cidadao --- UC9
    Cidadao --- UC10
    Cidadao --- UC12
    Comunidade --- UC4
    Gestor --- UC13
    Gestor --- UC14

    UC1 -. extend .- UC1a
    UC1 -. extend .- UC1b
    UC2 -. include .-> UC2a
    UC2 -. include .-> UC2b
    UC2 -. extend .- UC2c
    UC3 -. extend .- UC3a
    UC3 -. extend .- UC3b
    UC3 -. extend .- UC4
    UC9 -. include .-> UC8
    UC10 -. extend .- UC11
    UC13 -. extend .- UC14

    UC1 --- OpenMeteo
    UC12 --- OpenMeteo
    UC3b --- OSM
    UC2 --- Firebase
    UC4 --- Firebase
```

Para o diagrama ficar legível, cada sistema externo aparece ligado só ao caso de uso principal dele. Na prática, a Open-Meteo também alimenta a tendência sazonal e a comparação de regiões, e o Firebase também alimenta o mapa e o painel para gestores.

**Novas regras de negócio representadas:**

- **Anonimato:** o cidadão nunca se identifica. O Firebase Auth cria uma sessão anônima automática, usada só nas regras de segurança.
- **Validação comunitária (RF08, RF09):** só quem está a até 5 km do foco pode validar. Cada sessão vota uma vez. Com 3 votos "Foi resolvido" ou 3 sinalizações de spam, o foco sai do mapa. Uma foto com 3 denúncias fica oculta até a revisão da equipe.
- **Expiração:** o foco sai do mapa 30 dias depois de criado.
- **Offline-first (RNF04):** sem internet ou fora do Wi-Fi, a denúncia e a foto ficam numa fila no aparelho e são enviadas pelo `WorkManager` quando houver Wi-Fi.
- **Cache com validade:** o IQAr salvo vale por 30 minutos e a até 1,5 km do ponto consultado. Se a API cair ou passar de 10 s, aparece o último dado com o aviso "Desatualizado".
- **Alertas personalizados:** o usuário escolhe a partir de qual nível quer ser avisado (Moderado, Alto ou Crítico). A checagem roda a cada hora em segundo plano, com intervalo mínimo de 6 horas entre avisos do mesmo nível.
- **Água da torneira:** o nível de atenção (Sem alertas, Atenção, Cuidado redobrado) é calculado no aparelho com as denúncias de água/esgoto a até 2 km, a chuva das últimas 24 h e os dias seguidos de calor. É um indicador, não uma medição da água.

---

## 2. Diagrama de classes (modelos de domínio)

As classes ficam na camada **Domain** de cada feature (`lib/features/<feature>/domain`), sem depender de Flutter nem de Firebase. As classes marcadas com ★ não existiam no modelo antigo.

```mermaid
classDiagram
    direction LR

    class PollutionReport {
        +String id
        +ReportCategory category
        +DateTime createdAt
        +double latitude
        +double longitude
        +String geohash
        +String? photoUrl
        +bool exifRemoved
        +int confirmations
        +int resolutionVotes
        +int spamFlags
        +int photoFlags
        +PhotoModeration photoModeration
        +ReportStatus status
        +bool isPendingSync
        +isResolved() bool
        +isSpamHidden() bool
        +isExpiredAt(now) bool
        +isVisibleOnMap(now) bool
        +isPhotoHidden() bool
        +canFlagPhoto() bool
    }

    class ReportCategory {
        <<enumeration>>
        queimada
        aguaEsgoto
        lixoEntulho
        industria
        outros
    }

    class ReportStatus {
        <<enumeration>>
        ativa
        resolvida
    }

    class PhotoModeration {
        <<enumeration>>
        pendente
        aprovada
        removida
    }

    class QueuedReportDraft {
        +String id
        +ReportCategory category
        +DateTime createdAt
        +double latitude
        +double longitude
        +bool hasPhoto
        +bool exifRemoved
        +toNewReportInput() NewReportInput
    }

    class PreparedReportMedia {
        +Uint8List bytes
        +bool exifRemoved
        +String mimeType
    }

    class HomeAirQuality {
        +int index
        +AirQualityBand band
        +RespiratoryRisk risk
        +String dominantPollutant
        +DateTime observedAt
        +bool isStale
        +String locationLabel
        +List~AirQualityForecastPoint~ forecast
        +List~AirQualityRecommendation~ recommendations
        +copyWith(isStale, locationLabel) HomeAirQuality
    }

    class AirQualityBand {
        <<enumeration>>
        good
        moderate
        poor
        veryPoor
        severe
    }

    class RespiratoryRisk {
        <<enumeration>>
        low
        moderate
        high
        critical
    }

    class HomeLocation {
        +double latitude
        +double longitude
        +bool isLastKnown
        +String? customLabel
    }

    class DailyHealthEntry {
        +String dateKey
        +DateTime date
        +int maxIqar
        +int lastIqar
        +String dominantPollutant
        +BreathingStatus? breathingStatus
    }

    class BreathingStatus {
        <<enumeration>>
        optimal
        fatigue
        cough
    }

    class SeasonalForecast {
        +String locationLabel
        +List~SeasonalMonthPoint~ months
        +int totalCommunityReports
        +bool isStale
        +peakMonth() SeasonalMonthPoint
        +toCardSummary() SeasonalAlertSummary
    }

    class FavoritePlace {
        +String id
        +String name
        +String subtitle
        +double latitude
        +double longitude
        +DateTime addedAt
        +displayName() String
    }

    class RegionComparison {
        <<★>>
        +List~RegionReading~ ranked
        +best() RegionReading?
        +worst() RegionReading?
        +spread() int?
        +scaleMax() int
    }

    class RegionReading {
        <<★>>
        +String id
        +String name
        +bool isCurrentLocation
        +HomeAirQuality? reading
        +bool failed
    }

    class PublicDashboardStats {
        <<★>>
        +int total
        +int active
        +int resolved
        +int expired
        +int hiddenAsSpam
        +int confirmations
        +Map byCategory
        +List~DashboardBucket~ timeline
        +compute(reports, now, range)$ PublicDashboardStats
        +resolutionRate() double
        +topCategory() ReportCategory?
    }

    class WaterAttention {
        <<★>>
        +WaterAttentionLevel level
        +int nearbySewageReports
        +WaterWeather? weather
        +List~String~ reasons
        +headline() String
        +evaluate(reports, latitude, longitude, now, weather)$ WaterAttention
    }

    class WaterWeather {
        <<★>>
        +double rainLast24hMm
        +int hotDaysInRow
    }

    class WaterAttentionLevel {
        <<enumeration>>
        normal
        attention
        high
    }

    class UserProfile {
        +String name
        +int xp
        +int reportCount
        +int validationsGiven
        +int validationsReceived
        +List~String~ myReportIds
        +level() UserLevel
    }

    class AppSettings {
        +Set~HealthGroup~ healthGroups
        +bool notificationsEnabled
        +RespiratoryRisk alertMinRisk ★
        +BreathingStatus breathingStatus
    }

    class ProfileNotification {
        +String id
        +ProfileNotificationKind kind
        +String title
        +String body
        +DateTime createdAt
        +bool read
        +String? reportId
    }

    class ReportRepository {
        <<interface>>
        +allocateId() String
        +watchReports() Stream
        +create(input) Future~String~
        +attachPhoto(reportId, photoUrl)
        +confirm(reportId, sessionUid)
        +voteResolved(reportId, sessionUid)
        +flagPhoto(reportId, sessionUid)
        +flagSpam(reportId, sessionUid)
    }

    class AirQualityRepository {
        <<interface>>
        +getCurrent(location, forceRefresh) Future~HomeAirQuality~
    }

    class RiskAlertService {
        <<interface>>
        +notifyIfRiskAtLeast(reading, minRisk)
    }

    class RegionalExportService {
        <<interface>>
        +generate(format, airQuality, reports, healthHistory, now)
    }

    PollutionReport --> ReportCategory
    PollutionReport --> ReportStatus
    PollutionReport --> PhotoModeration
    QueuedReportDraft --> ReportCategory
    QueuedReportDraft ..> PreparedReportMedia : foto na fila
    HomeAirQuality --> AirQualityBand
    HomeAirQuality --> RespiratoryRisk
    DailyHealthEntry --> BreathingStatus
    AppSettings --> RespiratoryRisk : nível do alerta
    UserProfile "1" --> "0..*" PollutionReport : myReportIds (só no aparelho)
    UserProfile "1" --> "0..*" ProfileNotification
    RegionComparison "1" *-- "1..*" RegionReading
    RegionReading --> HomeAirQuality
    RegionReading ..> FavoritePlace : origem
    PublicDashboardStats ..> PollutionReport : calcula a partir de
    WaterAttention ..> PollutionReport : denúncias aguaEsgoto a 2 km
    WaterAttention *-- WaterWeather
    WaterAttention --> WaterAttentionLevel
    ReportRepository ..> PollutionReport
    AirQualityRepository ..> HomeAirQuality
    AirQualityRepository ..> HomeLocation
    RiskAlertService ..> HomeAirQuality
    RegionalExportService ..> PollutionReport
    RegionalExportService ..> DailyHealthEntry
```

**Camadas:** a **Domain** tem as entidades e interfaces acima. A **Data** implementa as interfaces (por exemplo, `FirestoreReportRepository`, `CachedAirQualityRepository` e `OpenMeteoWaterWeatherDataSource`). A **Presentation** tem as telas e os providers do Riverpod. O teste "Clean Architecture" em `test/unit2_fixes_test.dart` falha se uma classe de Domain importar Flutter, Firebase ou a camada Data.

---

## 3. Modelagem do banco de dados (Cloud Firestore)

O banco remoto tem **duas coleções** e quatro subcoleções. Todas as regras estão em `firestore.rules`.

```mermaid
erDiagram
    denuncias_focos ||--o| fotos_denuncias : "mesmo ID (0 ou 1 foto)"
    denuncias_focos ||--o{ confirmacoes_sessao : "Eu também vi isso"
    denuncias_focos ||--o{ votos_resolucao : "Foi resolvido"
    denuncias_focos ||--o{ sinalizacoes_spam : "Foco falso / spam"
    denuncias_focos ||--o{ sinalizacoes_foto : "Foto imprópria"

    denuncias_focos {
        string id PK "gerado no aparelho antes do envio"
        string tipoPoluicao "queimada | aguaEsgoto | lixoEntulho | industria | outros"
        timestamp dataHoraCriacao
        map midiaGeo "fotoUrl, lat, lng, geohash, semExif"
        int confirmacoes "começa em 1"
        int votosResolucao "3 = resolvido"
        int denunciasSpam "3 = some do mapa"
        int denunciasFoto "3 = foto oculta"
        string fotoModeracao "vazio | aprovada | removida (só a equipe)"
        string status "ativa | resolvida (legado)"
    }

    fotos_denuncias {
        string id PK "mesmo ID da denúncia"
        bytes dados "até 700 KB, sem EXIF"
        string tipo "image/jpeg | image/png | image/webp"
        int tamanho "igual a dados.size()"
    }

    confirmacoes_sessao {
        string id PK "SHA-256(uid/denúncia), documento vazio"
    }

    votos_resolucao {
        string id PK "SHA-256(uid/denúncia), documento vazio"
    }

    sinalizacoes_spam {
        string id PK "SHA-256(uid/denúncia), documento vazio"
    }

    sinalizacoes_foto {
        string id PK "SHA-256(uid/denúncia), documento vazio"
    }
```

**Regras principais:**

| Coleção | Leitura | Escrita |
| :--- | :--- | :--- |
| `denuncias_focos` | Pública | Criação por sessão anônima com campos validados; atualização só de `+1` em um contador por vez e junto com o registro da sessão; **sem exclusão** |
| `fotos_denuncias` | Só se a foto não estiver oculta pela moderação | Criação única, só se a denúncia existir, até 700 KB; **imutável** |
| Subcoleções de sessão | Ninguém lê | Criação única por sessão (o ID é o hash), documento vazio |
| Qualquer outra | Bloqueada | Bloqueada |

### Dados guardados só no aparelho

Para manter o anonimato, tudo o que é pessoal fica no celular (`shared_preferences` e arquivos do app) e **nunca vai ao Firebase**:

| Dado | Onde fica | Chaves principais |
| :--- | :--- | :--- |
| Perfil, XP e nível | `LocalProfileRepository` | `profile_name`, `profile_xp`, `profile_report_count`, `profile_my_report_ids` |
| Configurações e alertas personalizados | `LocalSettingsRepository` | `settings_health_groups`, `settings_notifications_enabled`, `settings_alert_min_risk` |
| Último IQAr (cache com validade) | `AirQualityCache` | `air_quality_last_reading`, `air_quality_last_reading_meta` |
| Controle dos alertas de piora | `LocalRiskAlertService` | `risk_alert_last_sent_at`, `risk_alert_last_risk` |
| Locais favoritos | `LocalFavoritePlacesRepository` | `favorite_places_v1` |
| Histórico diário e sintomas | `LocalHealthHistoryRepository` | `health_daily_history_v1` |
| Fila offline de denúncias e fotos | `LocalPendingReportsRepository`, `LocalPhotoStore` | `pending_report_drafts_v1` (rascunhos `QueuedReportDraft`) e bytes da foto (arquivo no aparelho; na web, `pending_photo_bytes_<id>`) |
| Votos já dados por este aparelho | `LocalConfirmedReportsRepository`, `LocalReportActionsRepository` | `confirmed_report_ids`, `resolution_voted_report_ids`, `spam_flagged_report_ids`, `flagged_photo_report_ids` |
| Cópia das denúncias para o mapa offline | `LocalReportsCacheRepository` | `cached_map_reports_v1` |
| Avisos do sino | `LocalNotificationsRepository` | `profile_notifications_v1`, `profile_tracked_reports_v1` |

---

## 4. Mapeamento das classes Dart para o Firestore

A conversão fica na camada **Data**, em `ReportModel` (`lib/features/report/data/report_model.dart`) e `FirebaseReportMediaRepository` (`lib/features/report/data/report_media_repository.dart`). As classes de Domain não conhecem o Firestore.

```mermaid
flowchart LR
    subgraph Domain["Domain (Dart puro)"]
        NRI["NewReportInput<br/>category, createdAt,<br/>latitude, longitude,<br/>photoUrl, exifRemoved"]
        PR["PollutionReport<br/>id, category, createdAt,<br/>latitude, longitude, geohash,<br/>photoUrl, exifRemoved,<br/>confirmations, resolutionVotes,<br/>spamFlags, photoFlags,<br/>photoModeration, status"]
        PRM["PreparedReportMedia<br/>bytes, mimeType, exifRemoved"]
    end

    subgraph Data["Data (conversores)"]
        RM["ReportModel<br/>newDocument()<br/>fromDocument()"]
        MR["FirebaseReportMediaRepository<br/>uploadPreparedPhoto()"]
    end

    subgraph Firestore["Cloud Firestore"]
        DF["denuncias_focos/{id}"]
        FD["fotos_denuncias/{id}"]
    end

    NRI -->|newDocument| RM --> DF
    DF -->|fromDocument| RM -->|null se o documento<br/>estiver incompleto| PR
    PRM --> MR -->|Blob| FD
```

| Classe Dart (campo) | Documento no Firestore (campo) | Conversão |
| :--- | :--- | :--- |
| `PollutionReport.id` | ID do documento em `denuncias_focos` | Gerado no aparelho por `allocateId()`, para a fila offline e a foto usarem o mesmo ID |
| `category` (`ReportCategory`) | `tipoPoluicao` (string) | `category.name` ↔ `ReportCategory.values.asNameMap()` |
| `createdAt` (`DateTime`) | `dataHoraCriacao` (timestamp) | `Timestamp.fromDate()` ↔ `toDate()` |
| `latitude`, `longitude` | `midiaGeo.lat`, `midiaGeo.lng` | Mapa embutido (`MidiaGeo` 1:1) |
| `geohash` | `midiaGeo.geohash` | Calculado com `encodeGeohash()` |
| `photoUrl` | `midiaGeo.fotoUrl` | Referência à foto em `fotos_denuncias` |
| `exifRemoved` | `midiaGeo.semExif` | Booleano |
| `confirmations` | `confirmacoes` | Começa em 1; `+1` com `confirmacoes_sessao` |
| `resolutionVotes` | `votosResolucao` | `+1` com `votos_resolucao` |
| `spamFlags` | `denunciasSpam` | `+1` com `sinalizacoes_spam` |
| `photoFlags` | `denunciasFoto` | `+1` com `sinalizacoes_foto` |
| `photoModeration` (`PhotoModeration`) | `fotoModeracao` | Vazio = `pendente` |
| `status` (`ReportStatus`) | `status` | `ativa` / `resolvida` |
| `isPendingSync` | — | Só existe no aparelho (denúncia ainda na fila) |
| `PreparedReportMedia.bytes` | `fotos_denuncias/{id}.dados` | `Blob` |
| `PreparedReportMedia.mimeType` | `fotos_denuncias/{id}.tipo` | String |
| `bytes.length` | `fotos_denuncias/{id}.tamanho` | Inteiro |

**Classes que não são mapeadas para o Firestore**, de propósito: `UserProfile`, `AppSettings`, `FavoritePlace`, `DailyHealthEntry`, `ProfileNotification` e `QueuedReportDraft` (ficam no aparelho), e `HomeAirQuality`, `SeasonalForecast`, `WaterAttention`, `RegionComparison` e `PublicDashboardStats` (são calculadas no app a partir da Open-Meteo e das denúncias públicas).

---

## 5. Fluxo de navegação real

Retângulos verdes são telas, e retângulos cinza são folhas inferiores (bottom sheets) e diálogos. Os itens marcados com ★ não existiam no fluxograma antigo.

```mermaid
flowchart TD
    Splash["Splash<br/>(entrada anônima automática)"]
    Nav{{"Barra inferior<br/>+ botão central da câmera"}}

    Home["Aba Início<br/>Semáforo do ar, risco,<br/>previsão e dicas"]
    Mapa["Aba Mapa<br/>Focos, vento, busca<br/>e favoritar local"]
    Camera["Câmera<br/>(foto + GPS)"]
    Saude["Aba Saúde<br/>Guia, check-in, tendência,<br/>histórico, água da torneira ★"]
    Perfil["Perfil<br/>XP, avisos, favoritos,<br/>configurações e alertas ★"]

    Indice["Entendendo o índice"]
    Filtros["Filtrar focos ★<br/>(categoria e período)"]
    Detalhe["Detalhe do foco<br/>confirmar, resolvido,<br/>spam, foto imprópria"]
    NovaDen["Nova Denúncia<br/>(categoria + enviar)"]
    Online["Enviada para a comunidade"]
    Offline["Guardada na fila<br/>(envio no Wi-Fi)"]
    Sucesso["Alerta registrado<br/>(+50 XP)"]
    Sazonal["Previsão sazonal"]
    Agua["Água segura ★<br/>(orientações)"]
    Sino["Avisos (sino)"]
    Comparar["Comparar regiões ★"]
    Painel["Painel para gestores ★<br/>(estatísticas por período)"]
    Exportar["Exportar PDF / CSV ★<br/>(pasta Downloads)"]

    Splash --> Nav
    Nav --> Home
    Nav --> Mapa
    Nav --> Camera
    Nav --> Saude

    Home --> Indice
    Home --> Perfil

    Mapa --> Filtros
    Mapa --> Detalhe

    Camera --> NovaDen
    NovaDen --> Online
    NovaDen --> Offline
    Online --> Sucesso
    Offline --> Sucesso
    Sucesso -->|volta| Home

    Saude --> Sazonal
    Saude --> Agua

    Perfil --> Sino
    Perfil --> Comparar
    Perfil --> Painel
    Painel --> Exportar

    classDef tela fill:#2E7D32,stroke:#1B5E20,color:#fff
    classDef folha fill:#37474F,stroke:#263238,color:#fff
    class Splash,Home,Mapa,Camera,Saude,Perfil,NovaDen,Comparar,Painel tela
    class Indice,Filtros,Detalhe,Online,Offline,Sucesso,Sazonal,Agua,Sino,Exportar folha
```

**Ação principal em 3 toques (estudo de caso, item 4):** abrir o app → tocar no botão central da câmera → tirar a foto → enviar.
