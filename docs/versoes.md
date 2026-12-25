# Versões

Cada merge na `main` com uma `version:` nova no `pubspec.yaml` publica um release com o APK
(`.github/workflows/app.yml`). Para publicar, aumente os dois números, por exemplo
`0.2.0+2`: o Android só atualiza se o número depois do `+` subir.

## Chave de assinatura

O Android só instala por cima se a versão nova tiver a mesma assinatura. A chave fica fora do
repositório, em dois segredos (Settings → Secrets and variables → Actions):

| Segredo | Conteúdo |
|---|---|
| `KEYSTORE_BASE64` | o arquivo `.jks` em base64 (alias `blunderlog`) |
| `KEYSTORE_PASSWORD` | a senha do arquivo |

Sem eles, os testes rodam e nenhum release é publicado. Guarde uma cópia da chave: perdê-la
obriga todo mundo a desinstalar o app para atualizar.
