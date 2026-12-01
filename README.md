# ArPuro

## Integrantes
* Manuel Luan Santos Assis
* João Miguel de Jesus Silva Souza
* José Victor Pinto Marinho
* William Estevam dos Santos Silva
* Rian Vinícius Barros de Jesus

## Turma
PROGRAMAÇÃO PARA DISPOSITIVOS MÓVEIS (GP0015NOT07A) - Ciências da Computação (7º Período).

## Breve descrição do projeto
O ArPuro é um aplicativo que conecta a saúde respiratória à qualidade do ar e da água. Ele oferece um painel diário em formato de semáforo para informar o risco do ar e traz um mapa colaborativo onde os cidadãos podem fotografar e notificar focos de poluição (como córregos sujos, lixo e esgoto) de maneira rápida, anônima e georreferenciada.

## Responsabilidade de cada integrante nesta atividade
* **Manuel Luan Santos Assis:** Definição da personalidade, identidade e experiência, além das funcionalidades e características já definidas; Pesquisa; Requisitos Funcionais; Modelagem do Banco de Dados; Telas de sucesso pós-denúncia e Denúncia Offline; EAP simplificada e Registro de Uso de IA.
* **João Miguel de Jesus Silva Souza:** Descrição do objetivo e da problemática; Personas; Funcionalidades; Justificativas; Apresentação Final da Unidade I; Diagrama de Classes; Telas da aba Saúde e Previsão Sazonal; Autenticação anônima na splash, perfil local com XP e nível, cache do último índice com aviso "Desatualizado", correção dos testes automatizados.
* **José Victor Pinto Marinho:** Preenchimento dos tópicos Contexto de Uso e Objetivo & Proposta de valor; Benchmark; Funcionalidades; Fluxograma de Telas; Telas do Mapa e Denúncias; Planejamento em sprints e Escopo do projeto.
* **William Estevam dos Santos Silva:** Pesquisa sobre o público-alvo/usuários; Benchmark; Requisitos Não Funcionais e Apresentação dos Requisitos; Protótipos de Alta e Baixa Fidelidade; Apresentação Final da Unidade I; Diagrama de Caso de Uso; Telas de Carregamento, Home, Índice AQI e perfil; Integração da qualidade do ar via API, com backend do IQAr, classificação de risco respiratório e providers do Riverpod.
* **Rian Vinícius Barros de Jesus:** Estabelecimento das restrições & condições do projeto, e elencar os 3 pontos de atenção; Apresentação; CRUD e Priorização; Protótipo de Alta Fidelidade; Mapeamento de Domínio Dart; Implementação da funcionalidade da Câmera e integração de fotos à nova denúncia; Configuração do projeto Firebase e inicialização no main.dart.

## Arquitetura e stack (Unidade II)
- **Clean Architecture por feature** (`lib/features/<feature>/{domain,data,presentation,widgets}`), mantendo a camada `domain/` livre de dependências de UI e infraestrutura.
- **Estado & Offline-First:** Flutter + Riverpod (`flutter_riverpod`), fila local completa aguardando Wi-Fi com `WorkManager` no Android (`RNF04`), e remoção automática de EXIF/XMP em imagens JPEG/PNG/WebP (`RNF02`).
- **Serviços gratuitos (Firebase Spark):** Firebase Auth anônimo, Cloud Firestore (denúncias, fotos comprimidas, travas de sessão e moderação), Firebase App Check, Open-Meteo (IQAr CONAMA local, vento e tendência sazonal) e OpenStreetMap (`flutter_map` + Nominatim).
- **Verificação:** `dart analyze lib test` sem apontamentos e suíte automatizada com 72 testes em `test/`.
- Documentação detalhada em [docs/](docs/).
