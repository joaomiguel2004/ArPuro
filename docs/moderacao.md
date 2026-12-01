# Moderação de fotos das denúncias

O ArPuro não tem custo de servidor (sem plano Blaze), então não usa detecção
automática de imagens. A moderação combina três camadas, todas gratuitas:

| Camada | O que faz | Onde é garantida |
| :--- | :--- | :--- |
| 1. Denúncia pela comunidade | Botão **"Denunciar foto imprópria"** no detalhe do foco. Com **3 denúncias** a foto é ocultada para todos. | Regras do Firestore (`firestore.rules`) |
| 2. Foto embaçada | A foto abre desfocada, com **"Toque para ver a foto"**. | App (`report_detail_sheet.dart`) |
| 3. Revisão pela equipe | Fotos ocultadas são revisadas no Console do Firebase: **aprovar** ou **remover**. | Console do Firebase |

## Como os dados ficam no Firestore

Na denúncia (`denuncias_focos/{id}`):

- `denunciasFoto` (número): quantas sessões denunciaram a foto. Só aumenta de 1 em 1.
- `fotoModeracao` (texto, opcional): decisão da equipe.
  - sem o campo: ainda não revisada; some com 3 denúncias;
  - `"aprovada"`: a foto volta a aparecer e não aceita novas denúncias;
  - `"removida"`: a foto fica oculta para sempre.

Cada denúncia de foto cria um registro vazio em
`denuncias_focos/{id}/sinalizacoes_foto/{hash}`. O `hash` é o SHA-256 de
`"<uid anônimo>/<id da denúncia>"`: impede que a mesma sessão denuncie duas
vezes sem gravar o UID nem permitir descobrir quem denunciou (RNF02).
Ninguém pode ler esses registros pelo app.

O app **não consegue** gravar `fotoModeracao` nem diminuir `denunciasFoto`:
só a equipe, pelo Console (que ignora as regras de segurança).

## Passo a passo da revisão (equipe)

1. Abra o [Console do Firebase](https://console.firebase.google.com/project/arpuro-app/firestore) → **Firestore Database** → **Dados**.
2. Na coleção `denuncias_focos`, use **Filtrar** → campo `denunciasFoto` → `>=` → `3`.
3. Para cada denúncia encontrada, abra `fotos_denuncias/{mesmo id}` para ver a foto.
   O campo `dados` é a imagem em bytes; no Console use o botão de download/visualização do campo.
4. Decida e, na denúncia (`denuncias_focos/{id}`), clique em **Adicionar campo**:
   - foto adequada → `fotoModeracao` = `aprovada` (string);
   - foto imprópria → `fotoModeracao` = `removida` (string) e apague o documento
     `fotos_denuncias/{id}` (a foto deixa de existir no banco).
5. A mudança vale na hora para todos os usuários (o mapa é atualizado em tempo real).

Frequência sugerida: uma revisão por dia durante a fase de testes.

## Resolução dos focos por votação

O botão **"Foi resolvido"** no detalhe do foco não resolve a denúncia na hora:
ele registra um voto. O foco só sai do mapa com **3 votos** de sessões
diferentes, para que uma única pessoa não apague uma denúncia verdadeira.

Na denúncia (`denuncias_focos/{id}`):

- `votosResolucao` (número): quantas sessões votaram. Só aumenta de 1 em 1, e
  só enquanto houver menos de 3 votos.

Cada voto cria um registro vazio em
`denuncias_focos/{id}/votos_resolucao/{hash}`, com o mesmo hash da denúncia de
foto (SHA-256 de `"<uid anônimo>/<id da denúncia>"`): a mesma sessão não vota
duas vezes e ninguém descobre quem votou. Ninguém pode ler esses registros
pelo app.

O app não altera mais o campo `status`. Denúncias antigas, resolvidas antes da
votação, continuam com `status: "resolvida"` e seguem fora do mapa.

Para reabrir um foco resolvido por engano, a equipe apaga o campo
`votosResolucao` e os registros de `votos_resolucao` no Console.

## Trava anti-spam de confirmações, focos falsos e expiração (30 dias)

1. **Confirmação única por sessão (`confirmacoes_sessao`):** tocar em **"Eu também vi isso"** grava um documento de trava em `denuncias_focos/{id}/confirmacoes_sessao/{hash}` em lote atômico com `+1` em `confirmacoes`, impedindo spam de confirmações e de XP no servidor (`firestore.rules`).
2. **Proximidade física de 5 km (`RF08`):** os botões **"Eu também vi isso"**, **"Foi resolvido"** e **"Sinalizar foco falso / spam"** ficam bloqueados quando o GPS indica distância superior a 5 km do foco.
3. **Sinalização de foco falso / spam (`sinalizacoes_spam`):** cada sessão pode sinalizar o ponto uma vez em `denuncias_focos/{id}/sinalizacoes_spam/{hash}`, incrementando `denunciasSpam`. Ao atingir **3 sinalizações** de sessões diferentes, o foco sai automaticamente do mapa.
4. **Expiração automática (`CRUD D`):** ocorrências com mais de 30 dias sem novas confirmações deixam de ser exibidas no mapa ativo, preservando o registro histórico no banco.

## Limites conhecidos

- Uma pessoa mal-intencionada pode limpar os dados do app para ganhar uma nova
  sessão anônima e denunciar de novo. O limite de 3 e a revisão da equipe
  reduzem o impacto: no pior caso, uma foto adequada fica oculta até a revisão.
  O mesmo vale para os votos "Foi resolvido".
- Antes de 3 denúncias, uma foto imprópria pode ser vista por quem tocar para
  revelá-la. O embaçamento reduz a exposição acidental.
- Detecção automática no aparelho (ML Kit, gratuito e offline no Android) pode
  ser adicionada depois como camada extra; não funciona na versão web.
