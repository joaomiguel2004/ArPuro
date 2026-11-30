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

## Limites conhecidos

- Uma pessoa mal-intencionada pode limpar os dados do app para ganhar uma nova
  sessão anônima e denunciar de novo. O limite de 3 e a revisão da equipe
  reduzem o impacto: no pior caso, uma foto adequada fica oculta até a revisão.
- Antes de 3 denúncias, uma foto imprópria pode ser vista por quem tocar para
  revelá-la. O embaçamento reduz a exposição acidental.
- Detecção automática no aparelho (ML Kit, gratuito e offline no Android) pode
  ser adicionada depois como camada extra; não funciona na versão web.
