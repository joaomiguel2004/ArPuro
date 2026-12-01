# Firebase, Cloud Firestore, App Check e Open-Meteo (Custo Zero)

O ArPuro utiliza o plano gratuito **Spark** do Firebase combinado com APIs abertas de qualidade do ar e mapas, sem necessidade de servidor pago, Cloud Functions ou conta de faturamento.

## O que está ativo no projeto

- **Projeto Firebase:** `arpuro-app`, com apps Android, Web e iOS registrados (`lib/firebase_options.dart`, `android/app/google-services.json` e `ios/Runner/GoogleService-Info.plist`). O iOS está configurado, mas não foi compilado por falta de Mac (`docs/escopo.md`, seção 5.5).
- **Firebase Authentication (Anônimo):** entrada automática via `signInAnonymously()` na abertura e reautenticação automática quando o aparelho volta a ficar online (`lib/core/auth/anonymous_auth_service.dart`). Nenhum dado pessoal, e-mail ou login é solicitado.
- **Cloud Firestore (`firestore.rules`):**
  - `denuncias_focos/{id}`: registros anônimos de poluição (`tipoPoluicao`, `dataHoraCriacao`, `midiaGeo`, `confirmacoes`, `votosResolucao`, `denunciasFoto`, `denunciasSpam`, `status`). Nunca armazena UID, nome ou apelido.
  - Subcoleções com trava criptográfica por sessão (`sha256("<uid>/<id>")`):
    - `confirmacoes_sessao/{hash}`: impede spam de "Eu também vi isso" e XP repetido no servidor;
    - `votos_resolucao/{hash}`: exige 3 votos de sessões diferentes para marcar o foco como resolvido;
    - `sinalizacoes_foto/{hash}`: exige 3 denúncias de sessões diferentes para ocultar fotos impróprias;
    - `sinalizacoes_spam/{hash}`: exige 3 sinalizações de sessões diferentes para remover focos falsos/trote do mapa.
  - `fotos_denuncias/{id}`: bytes comprimidos (`<= 700 KB`) da imagem já sanitizada sem metadados EXIF (`image/jpeg`, `image/png`, `image/webp`), evitando o Firebase Storage (exclusivo do plano Blaze).
- **Firebase App Check (`lib/core/security/app_check_service.dart`):** inicializado via `AppCheckService.activateSafely()` no `main.dart` e no worker em segundo plano (`AndroidProvider.playIntegrity` em release / `debug` em desenvolvimento; Web com `--dart-define=APP_CHECK_WEB_SITE_KEY=...`).

## Consultas diretas ao Open-Meteo e OpenStreetMap

- **Open-Meteo (`https://air-quality-api.open-meteo.com` e `api.open-meteo.com`):** fornece qualidade do ar horária, histórico sazonal (ano anterior) e vento atual. O Flutter calcula localmente o IQAr brasileiro (CONAMA), o risco respiratório e a tendência sazonal.
- **Privacidade das coordenadas (RNF02):** as consultas diretas de qualidade do ar e sazonalidade arredondam latitude e longitude para 2 casas decimais (`~1 km`), preservando o endereço exato do dispositivo.
- **Limitação do plano Spark sem proxy:** como não há Cloud Functions (plano Blaze), as requisições HTTPS ao Open-Meteo, tiles do OpenStreetMap e busca Nominatim partem diretamente do endereço IP do dispositivo aos respectivos serviços públicos.

## Implantação de regras e ativação do App Check

1. **Instalar dependências e rodar localmente:**
   ```powershell
   flutter pub get
   flutter run
   ```
   (Para Web com App Check reCAPTCHA v3, use `--dart-define=APP_CHECK_WEB_SITE_KEY=SUA_CHAVE`.)
2. **Publicar as regras de segurança atualizadas no Firestore:**
   ```powershell
   firebase deploy --only firestore:rules
   ```
3. **Configurar App Check no Console do Firebase:** acesse *Build → App Check*, cadastre a assinatura SHA-256 do app Android (`com.example.arpuro`) com **Play Integrity** (e tokens de debug para testes locais) antes de ativar o modo *Enforce* no Firestore.

## Serviços descartados para manter custo zero (Spark)

- **Google Air Quality API / Google Maps SDK:** exigem conta de faturamento vinculada. Substituídos por Open-Meteo e `flutter_map` (OpenStreetMap + Nominatim).
- **Firebase Storage / Cloud Functions:** disponíveis apenas no plano pago Blaze. Substituídos por `fotos_denuncias` no Cloud Firestore e cálculo/sincronização local (`WorkManager` no Android).

## Referências

- [Documentação da API de qualidade do ar do Open-Meteo](https://open-meteo.com/en/docs/air-quality-api)
- [Termos e limites do Open-Meteo](https://open-meteo.com/en/terms)
- [Planos de preços do Firebase](https://firebase.google.com/docs/projects/billing/firebase-pricing-plans)
- [Firebase App Check](https://firebase.google.com/docs/app-check)
