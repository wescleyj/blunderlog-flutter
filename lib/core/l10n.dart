/// Os dois idiomas do app. Cada texto leva as duas versões no mesmo lugar, para uma não mudar
/// sem a outra.
library;

/// Inglês é o idioma de quem chega; a escolha fica gravada em [Library].
bool english = true;

String tr(String pt, String en) => english ? en : pt;
