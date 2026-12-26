# Idiomas

O app tem inglês e português. Quem instala começa em inglês e escolhe a bandeira na primeira
tela; a troca fica em Configurações → Aparência → Language · Idioma. Quem já usava o app antes da
1.9.0 continua em português.

A escolha vale para telas, lições, explicações dos lances, notação (Nf3 em inglês, Cf3 em
português), nomes das aberturas, números e datas, tutorial, widget e aviso de versão nova. O nome
do widget na lista do Android segue o idioma do celular.

## Para quem programa

- Cada texto leva as duas versões juntas: `tr('Treinar', 'Practice')` (`lib/core/l10n.dart`).
  Não há arquivo de tradução separado.
- Lista ou mapa com texto é um *getter*, nunca `const`, para mudar junto com o idioma.
- O nome da abertura fica gravado em português (é o que agrupa as partidas) e é convertido na hora
  de mostrar (`openingName`).
- O widget não traduz nada: recebe do app os textos prontos.
- Novidades da versão (`docs/novidades/`): itens em português com `-`; o inglês vai recolhido
  (`<details>`), com o título `## English` e itens com `*`, para a página de download não parecer
  misturada. Versões antigas do app só leem os de `-`. Modelo: `docs/novidades/1.10.2.md`.
- Os testes rodam em português (`test/flutter_test_config.dart`); `test/idioma_test.dart` passa
  pelas telas em inglês e reclama de qualquer texto em português que sobrar.
