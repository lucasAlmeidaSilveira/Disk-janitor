# CLAUDE.md

Instruções específicas deste projeto. Leia primeiro `README.md` pra visão geral e como usar. Este arquivo cobre **regras que devem ser seguidas** ao alterar o código.

## Contexto rápido

App nativo SwiftUI, macOS 14+ em Apple Silicon. Toolchain Swift 6 em modo de linguagem Swift 5, SwiftPM puro: sem projeto Xcode, só as Command Line Tools. Ferramenta pessoal; o `.app` é publicado nas Releases do GitHub, sem notarização da Apple. Stack completa em `README.md`.

## Comandos principais

| Ação | Comando |
|---|---|
| Compilar (serve de typecheck) | `swift build` |
| Rodar sem empacotar | `swift run DiskJanitor` |
| Criar o certificado que assina o app (uma vez por Mac) | `scripts/setup-signing.sh` |
| Empacotar `build/Disk Janitor.app` | `scripts/build-app.sh` |
| Instalar/atualizar em /Applications | `scripts/install.sh` |
| Publicar o `.app` nas Releases do GitHub | `scripts/release.sh <notas.md>` |

`scripts/install.sh` fecha o app aberto, manda o `.app` antigo pra Lixeira, copia o novo e abre.

## Regras não-negociáveis (safety)

Este app deleta arquivos do usuário. Violar qualquer regra abaixo é bug crítico:

1. **Nunca use `FileManager.removeItem`, `unlink`, `rmdir` nem `rm` via processo.** Use `trashPath()` ou `trashChildren()` de `Sources/DiskJanitor/Domain/Trash.swift` — vai pra Lixeira, restaurável. A única operação irreversível é esvaziar a Lixeira, e ela só existe em `permanentlyEmptyTrash(confirmed:)` (mesmo arquivo): quem apaga é o Finder, e só se a Lixeira ainda tiver exatamente o que a pessoa confirmou.
2. **Nunca ignore `assertAllowed()`.** Antes de qualquer trash, valide o path via `Domain/Safety.swift` (whitelist: `$HOME`, `/Applications`, `/opt/homebrew`). Pra revelar no Finder, abrir no Quick Look ou listar uma pasta, use `resolveAllowed()`, que resolve symlinks antes de validar.
3. **Processos só via `run()`/`tryRun()` de `Infra/Shell.swift`.** Executável + array de argumentos; nunca `/bin/sh -c`, nunca linha de comando montada com string. AppleScript só como constante no código, nunca interpolado.
4. **Re-scan antes de limpar.** `cleanCategory()` em `Domain/Cleaner.swift` chama `scanCategory()` antes de agir e só toca nos ids pedidos que ainda existem. A UI só envia ids. Não confie em dados stale.
5. **Confirmação obrigatória no fluxo de UI.** Nada chama `store.clean` sem passar pelo `PreviewSheet`, e nada chama `store.emptyTrash` sem passar pelo `EmptyTrashSheet`.

## Extensão: adicionar categoria

Único ponto de extensão: `Sources/DiskJanitor/Domain/Categories.swift`. Não precisa mexer na UI. Ver README §"Adicionar uma categoria". Se a categoria precisa de infra nova (ex.: parsear um formato de arquivo, chamar uma ferramenta), coloque em `Sources/DiskJanitor/Infra/<Nome>.swift` — não polua `Domain/`.

## Arquitetura — regras

- **`Domain/` guarda as regras; `Infra/` fala com o sistema.** Nada de SwiftUI/AppKit no domínio. `Process`, POSIX, Spotlight, plist e Apple Events ficam em `Infra/`, e o domínio chama essas funções. Exceções justificadas: `Trash.swift` usa `FileManager.trashItem` direto, porque mover pra Lixeira é a primitiva de segurança, e `History.swift` lê e grava o próprio `history.jsonl`.
- **`Shared/Models.swift` é a fonte de verdade dos tipos.** Domínio e UI usam os mesmos structs. Nunca duplique tipos entre camadas.
- **Estado da UI em `UI/Store/`** (`@Observable` no main actor). Views em `UI/Views/`, peças reutilizáveis em `UI/Components/`, formatação em `UI/Lib/`. Não organize por tipo técnico.
- **Nunca crie `Utils.swift`.** Cada função mora perto do domínio dela.

## Estilo de código

- **Sem comentários que explicam O QUE o código faz.** Nomes claros fazem isso. Só comente WHY não-óbvio (workaround, invariante escondida).
- **Não adicione doc comments (`///`) por padrão.** Só em APIs públicas de biblioteca — não é o caso aqui.
- **Defaults nos próprios tipos**: valor padrão na propriedade do struct (`var cleanable = true`). Não crie helpers de "hidratar".
- **Não adicione error handling defensivo em código interno.** Só valide em boundaries (saída de processo, plist, JSON do histórico). Confie em invariants dentro do domínio.

## Coisas a evitar

- Adicionar dependência (pacote SwiftPM) sem consultar. A stack não usa nenhuma.
- Feature flags, "backwards-compat", ou código morto marcado com `// removed`. Delete de vez.
- Wrappers "utils" pra `FileManager`, POSIX etc. Use a API direto.
- Testes de UI automatizados no repo — se precisar validar, teste na mão com `swift run DiskJanitor`.
- Refatorar de raspa sem motivo. Se três linhas parecidas não incomodam, deixa.

## Antes de considerar "pronto"

1. `swift build` — zero erros e zero warnings
2. `scripts/build-app.sh` — passa
3. Se mudou UI, abra com `swift run DiskJanitor` (ou instale) e confira na mão
4. Se mudou lógica de limpeza, teste com **um item pequeno** primeiro (Lixeira permite reverter)
5. Nunca teste "Esvaziar Lixeira" de verdade sem a pessoa pedir — é irreversível

## Convenções específicas

- **Idioma da UI**: pt-BR. Labels, tooltips, toasts, notas de categoria, textos de permissão no `Info.plist` — tudo em português. Código e comentários (se houver) em inglês.
- **Ícones**: SF Symbols — sempre. A categoria declara uma chave em `icon:`; mapeie a chave no dict `icons` de `UI/Components/CategoryRow.swift`.
- **Toasts**: `ToastCenter` (`toasts.success/error`), já injetado no environment pelo `DiskJanitorApp`.
- **Diálogos**: sempre `.sheet` do SwiftUI. Nunca `NSAlert` nem janela custom.
- **Releases**: `scripts/release.sh` publica a versão de `CFBundleShortVersionString` (`resources/Info.plist`) como tag do `origin/main`, e se recusa se o código do app local for diferente do que está lá. Suba esse número antes de uma versão nova. Publicar é público e imediato: só quando a pessoa pedir. Notas da versão em pt-BR, com os passos de instalação e do Gatekeeper.
- **Permissões (TCC)**: os textos ficam em `resources/Info.plist`. O app é sempre assinado com o certificado local "Disk Janitor Local Signing" (criado por `scripts/setup-signing.sh`), e as permissões concedidas (Acesso Total ao Disco, Finder) ficam amarradas a ele. Nunca volte para assinatura ad-hoc nem recrie o certificado sem avisar: as permissões se perdem. O setup mexe nas Chaves e na confiança de certificados — só rode com aprovação explícita da pessoa.
