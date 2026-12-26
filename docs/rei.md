# Sequência de dias, widget do rei e convite

## Regras

- **O que conta:** cada erro revisto vale 1, seja um flashcard respondido (certo ou errado) ou um
  erro seu aberto na curva de uma partida (o mesmo erro, na curva, uma vez por dia).
- **Sequência:** basta 1 no dia. **Meta:** 3, 5, 10, 15 ou 20, escolhida no fim do tutorial da primeira abertura e
  em Configurações; mudar a meta não altera os dias passados. Sem nada vencido, há a "Revisão
  extra".
- A sequência é da pessoa, não da conta do Chess.com. Fica em `sequencia.json`, no aparelho.
- **Humores:** radiante (meta batida), contente (sequência salva), e sem nenhuma revisão:
  esperando (até 14h), impaciente (14h), irritado (20h), furioso (23h, com contagem até a
  meia-noite) e tombado (só no dia seguinte ao que faltou). Sem sequência, o rei nunca se irrita.
- **Pergunta do foco:** em verde, a pergunta do primeiro ponto fraco das Lições. Só no widget
  largo, some na última hora e dá para desligar.
- **Roupas** (quando coincidem, vence a de cima): datas de um dia, Carnaval e Páscoa,
  temporadas (há pelo menos uma roupa por mês), dezembro, cachecol (30 dias seguidos),
  madrugada (0h–6h) e manhã (6h–12h). Datas em `lib/core/outfits.dart`.

## Como funciona

- `lib/core/streak.dart` calcula a linha do tempo dos próximos 60 dias, como se ninguém mais
  treinasse, e manda para o widget a cada mudança. Sem o app aberto por mais que isso, o rei
  para no último estado.
- `android/.../KingWidget.kt` só mostra o trecho atual e marca um despertador comum (não acorda o
  celular, sem permissão nova) para o próximo. A troca pode atrasar alguns minutos. Se o fuso do celular mudar, o widget
  só acerta os horários quando o app for aberto.
- A roupa é uma segunda imagem sobre o rei, na mesma pose.
- **Convite:** uma vez, depois do primeiro dia de meta cumprida, se a tela inicial aceitar fixar
  widgets. Em Configurações há o botão a qualquer momento.

## Mudar os desenhos

Edite `tool/gerar_rei.py` e rode `python3 tool/gerar_rei.py` (precisa de Playwright; aponte
`CHROMIUM` para o navegador se preciso). Um argumento extra gera a grade roupa × humor para
conferir. Os `.xml` `king_*` e `hat_*` são gerados: não edite à mão.
