# Pesquisa

### Informações relevantes sobre o problema:
A poluição atmosférica e a falta de saneamento básico são crises interligadas que sobrecarregam o sistema público de saúde. Dados da OMS apontam que a maior parte da população global respira ar com poluentes acima do limite seguro. No Brasil, o reflexo direto disso aparece nas internações do SUS por doenças respiratórias crônicas (como asma e bronquite), que dão saltos drásticos em períodos de estiagem e alta de queimadas urbanas.

O problema vai além do clima e esbarra na infraestrutura. Levantamentos do Instituto Trata Brasil mostram que uma parcela enorme da população ainda convive com a falta de coleta de esgoto. Esse esgoto a céu aberto, somado a lixões irregulares nas periferias, libera gases tóxicos e bactérias. O morador local sofre os sintomas na pele, mas não tem uma ferramenta acessível para se antecipar aos dias de ar ruim, nem um canal rápido e sem burocracia para cobrar os órgãos públicos ao flagrar um crime ambiental no seu bairro.

### Necessidades e dificuldades dos usuários:
* **Linguagem técnica como barreira:** Índices científicos (como microgramas de material particulado por metro cúbico) não significam nada para o usuário comum. A pessoa só precisa saber respostas práticas: "é seguro sair pra correr hoje?" ou "preciso levar a bombinha de asma na bolsa?".
* **Medo de retaliação ao denunciar:** Quando o problema é local (um vizinho queimando lixo ou uma empresa despejando resíduos), existe um receio real de exposição. Se a denúncia exigir um cadastro complexo ou mostrar o nome completo, o morador simplesmente desiste.
* **Barreira de hardware e conectividade:** Nas áreas onde a infraestrutura é mais precária, o sinal de celular oscila muito. Além disso, aparelhos de entrada têm pouco espaço e bateria limitada, fazendo com que apps muito pesados ou que exigem internet o tempo todo sejam rapidamente desinstalados.

### Dados que possam influenciar o aplicativo:
* Como o público não tem obrigação de entender química ambiental, o app precisa traduzir os dados técnicos em um sistema visual instantâneo (como um semáforo de cores) atrelado a ações preventivas diretas.
* O receio de represálias torna a denúncia anônima uma exigência técnica inegociável. O banco de dados deve registrar a foto e o GPS sem atrelar a um ID de usuário que possa ser rastreado.
* A instabilidade da internet nas ruas dita uma arquitetura *offline-first*. O usuário precisa conseguir abrir a câmera, registrar o foco de poluição e salvar localmente no celular. A sincronização automática deve ocorrer apenas quando o aparelho detectar Wi-Fi, poupando a franquia de dados do usuário.
* A usabilidade em movimento é crucial. Na rua, sob sol forte e prestando atenção ao redor, o fluxo de denúncia precisa respeitar a "regra dos 3 toques". 

### 3 Descobertas importantes e como elas podem influenciar o projeto
1. **A tradução do dado científico para o cotidiano é o maior motor de uso diário:** O paciente com asma busca previsibilidade e segurança. Transformar a qualidade do ar em um painel simples garante que o app seja consultado toda manhã, criando um hábito real de uso.
2. **O gargalo da denúncia colaborativa é a conectividade e a exposição:** As pessoas querem ver seus bairros limpos, mas não ao custo de sua segurança ou do seu plano de dados. Garantir o anonimato total e o armazenamento em cache para upload posterior (exclusivo via Wi-Fi) é o que fará o mapa colaborativo funcionar na prática.
3. **A interface precisa ser projetada para o "ambiente hostil" da rua:** Telas escuras, letras miúdas e fluxos longos falham sob luz solar direta. O design do projeto precisa adotar alto contraste, modo claro obrigatório e botões grandes, permitindo que a pessoa use o app segurando o celular com apenas uma mão.

### Fontes utilizadas
* **Organização Mundial da Saúde (OMS):** Diretrizes globais atualizadas sobre a qualidade do ar e o impacto do material particulado na exacerbação de doenças respiratórias.
* **DataSUS (Ministério da Saúde):** Registros de sazonalidade das internações por doenças do aparelho respiratório no Brasil.
* **Instituto Trata Brasil e IBGE (PNAD Contínua / Munic):** Levantamentos anuais sobre o déficit de saneamento básico urbano e a população exposta a esgoto a céu aberto.
* **CETESB (Companhia Ambiental do Estado de São Paulo):** relatórios anuais "Qualidade do Ar no Estado de São Paulo" e sistema QUALAR, que mostram como o índice de qualidade do ar é calculado a partir do MP10, MP2,5, ozônio, NO₂, SO₂ e CO e como cada faixa é explicada à população. Os relatórios "Qualidade das Águas Interiores" mostram a relação entre esgoto sem tratamento, chuva e piora da qualidade dos rios e córregos.
* **CONAMA (Resoluções nº 491/2018 e nº 506/2024) e Ministério do Meio Ambiente:** padrões nacionais de qualidade do ar e faixas do IQAr usadas pela CETESB e pelo app.
* **Ministério da Saúde (Portaria GM/MS nº 888/2021 e Decreto nº 5.440/2005):** padrão de potabilidade da água e direito do consumidor à informação sobre a qualidade da água na conta. Também traz as orientações de tratamento doméstico (fervura e hipoclorito de sódio a 2,5%) usadas no card "Água da torneira".

### Como as fontes foram usadas no aplicativo

| Fonte | Onde aparece no ArPuro |
| :--- | :--- |
| OMS | Dicas de proteção por nível de risco e atenção extra a grupos sensíveis (asmáticos, crianças e idosos) |
| CETESB e CONAMA | Faixas do semáforo (IQAr de 0 a 40 = Boa, até 80 = Moderada, até 120 = Ruim, até 200 = Muito Ruim, acima = Péssima) e tradução do índice em linguagem simples ("Entendendo o índice") |
| CETESB (águas interiores) e Ministério da Saúde | Regras do card "Água da torneira": esgoto próximo, chuva forte e calor seguido aumentam o nível de atenção; orientações de água segura |
| DataSUS | Motivou a previsão sazonal, que avisa sobre os meses de pior ar (estiagem e queimadas), quando as internações respiratórias sobem |
| Instituto Trata Brasil e IBGE | Motivaram a categoria `Água / Esgoto` nas denúncias e o card "Água da torneira" |

**Por que o app não consulta a CETESB diretamente:** a CETESB não oferece uma API pública aberta, e as estações dela cobrem só o estado de São Paulo. Para atender usuários de todo o Brasil, o app usa a Open-Meteo (dados de modelo com cobertura nacional e gratuita) e calcula o IQAr no próprio aparelho com as mesmas faixas do CONAMA usadas pela CETESB (`lib/core/utils/conama_iqar.dart`).
