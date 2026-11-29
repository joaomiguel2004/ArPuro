# Firebase e consulta de qualidade do ar sem servidor

O ArPuro consulta diretamente a API pública do Open-Meteo a partir do app Flutter. Essa consulta já acontece na nuvem do provedor: não é preciso manter um servidor local, publicar um Worker ou implantar Firebase Functions. A chamada não exige chave de API.

## O que já está configurado

- O app usa o projeto Firebase `arpuro-app`; as opções de configuração para Android e Web estão no repositório.
- O provedor **Anônimo** do Firebase Authentication está ativado no Console, conforme a captura enviada.
- O último índice de qualidade do ar é salvo no aparelho usando o cache local do app.
- O app não grava leituras, perfis ou denúncias no Firestore nesta versão.

## Open-Meteo

O app solicita os dados horários de material particulado, ozônio, monóxido de carbono, dióxido de nitrogênio e dióxido de enxofre. O Flutter calcula localmente o IQAr brasileiro, as recomendações e os pontos da previsão. A fonte exibida no app identifica Open-Meteo e o modelo CAMS ENSEMBLE.

Para executar no aparelho ou emulador, basta usar o comando normal do Flutter:

```powershell
flutter pub get
flutter run
```

Não passe `AIR_QUALITY_API_URL` nem configure `--dart-define`. Com internet disponível, o próprio app faz a chamada HTTPS ao Open-Meteo. Se a API ou a conexão falhar, ele mostra a última leitura guardada no aparelho como desatualizada; se ainda não houver cache, a tela informa que os dados estão indisponíveis.

O acesso gratuito do Open-Meteo não requer conta, chave ou cartão. Para uso **não comercial**, os limites publicados são 600 chamadas por minuto, 5.000 por hora, 10.000 por dia e 300.000 por mês; o plano gratuito não oferece garantia de disponibilidade. O ArPuro deve manter a atribuição a Open-Meteo/CAMS ENSEMBLE. Se o aplicativo passar a exibir anúncios, vender assinaturas ou ser usado comercialmente, o plano gratuito deixa de se aplicar; revise os [termos do Open-Meteo](https://open-meteo.com/en/terms) antes desse uso.

## Firebase e Firestore

Mantenha o projeto no plano **Spark** e não vincule faturamento para esta arquitetura. O app não precisa do Firestore para mostrar a qualidade do ar. A mensagem no Console dizendo que é necessário solicitar permissões para gerenciar o Cloud Firestore indica falta de permissão IAM na conta atual; não impede o app de consultar o Open-Meteo nem indica que a criação do banco seja necessária.

Se futuramente quiser guardar denúncias ou perfis na nuvem, o proprietário do projeto precisará conceder à sua conta uma função com permissão para administrar o Firebase/Firestore e criar o banco. Depois disso será necessário configurar regras de segurança e integrar a persistência no app. Não crie o banco apenas para a consulta do índice.

## Serviços que não são usados

- **Google Air Quality API:** não é usada. Ela exige uma conta de faturamento no Google Cloud, mesmo que o consumo fique dentro de uma franquia mensal sem custo.
- **Cloudflare Worker/OpenAQ:** removidos; não há uma segunda API de qualidade do ar.
- **Firebase Functions:** o código legado em `functions/` não está ligado ao app nem configurado em `firebase.json`. Não o publique para esta versão; Functions exigiria o plano Blaze e não é necessário para fazer a chamada direta.

## Referências

- [Documentação da API de qualidade do ar do Open-Meteo](https://open-meteo.com/en/docs/air-quality-api)
- [Termos e limites do Open-Meteo](https://open-meteo.com/en/terms)
- [Planos de preços do Firebase](https://firebase.google.com/docs/projects/billing/firebase-pricing-plans)
- [Uso e faturamento da Google Maps Air Quality API](https://developers.google.com/maps/documentation/air-quality/usage-and-billing)
