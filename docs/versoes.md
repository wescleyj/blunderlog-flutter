# Versões

## Numeração

Correção sobe o último número (1.0.1, 1.0.10), funcionalidade nova sobe o do meio (1.1.0) e
reformulação grande sobe o primeiro (2.0.0). Enquanto não estiver pronto para o dia a dia, as
versões são 0.x e saem como beta; a primeira usável será a 1.0.0.

## Publicação

Cada versão leva uma nota curta em `docs/novidades/<versão>.md`. Cada merge na `main` com uma `version:` nova no `pubspec.yaml` publica um release com o APK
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

## Atualização pelo app

Ao abrir, e em Configurações → Procurar atualização, o app consulta a lista de releases (inclusive
beta) e compara os números. Havendo versão nova, mostra as novidades e abre o APK no navegador; o
app não baixa nem instala nada. "Depois" não repete o aviso da mesma versão.
