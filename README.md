<p align="center">
  <img src="resources/icon.png" width="128" alt="Disk Janitor" />
</p>

<h1 align="center">Disk Janitor</h1>

<p align="center">
  Limpeza de disco no macOS com tiers de segurança, preview obrigatório e envio pra Lixeira — nunca <code>rm -rf</code>.
</p>

<p align="center">
  <img alt="Platform" src="https://img.shields.io/badge/platform-macOS%2014%2B%20Apple%20Silicon-black" />
  <img alt="Swift" src="https://img.shields.io/badge/Swift-6-F05138?logo=swift&logoColor=white" />
  <img alt="SwiftUI" src="https://img.shields.io/badge/UI-SwiftUI-0D96F6?logo=swift&logoColor=white" />
  <img alt="Status" src="https://img.shields.io/badge/status-personal%20project-blueviolet" />
</p>

<p align="center">
  <a href="https://github.com/lucasAlmeidaSilveira/Disk-janitor/releases/latest"><b>Baixar a última versão</b></a>
</p>

---

## Sumário

- [O que faz](#o-que-faz)
- [Instalar](#instalar)
- [Como usar](#como-usar)
- [Categorias](#categorias)
- [Como fica seguro](#como-fica-seguro)
- [Desenvolvimento](#desenvolvimento)
- [Tech stack](#tech-stack)
- [Roadmap](#roadmap)
- [Licença](#licença)

---

## O que faz

Resolve o problema clássico de "onde foi meu espaço em disco?" e permite limpar **com confiança**:

- **Diagnóstico por categoria** — caches de browsers, ferramentas de dev, relatórios de crash, Docker, wallpapers, apps não usados, restos de apps removidos, arquivos grandes...
- **Aviso de app aberto** — se algum processo está com arquivos abertos dentro do item, ele aparece marcado com o nome do app antes de você limpar
- **Tiers de segurança** — cada categoria é marcada como 🟢 safe, 🟡 caution ou 🔴 review
- **Preview obrigatório** — nada é apagado sem você ver a lista final e confirmar
- **Lixeira, sempre** — todos os deletes vão pra Lixeira do macOS; restauráveis enquanto ela não for esvaziada
- **Esvaziar Lixeira** — mostra quanto a Lixeira ocupa e esvazia pelo Finder, com confirmação própria (a única ação irreversível do app)
- **Histórico** — cada limpeza é logada (categoria, bytes liberados, timestamp, itens)
- **Nativo** — SwiftUI, `.app` de ~4 MB, sem runtime embutido

---

## Instalar

### Opção A — Baixar o app pronto

**Requisitos:** macOS 14 (Sonoma) ou mais novo, em Mac com Apple Silicon.

1. Baixe o `.zip` da [última versão](https://github.com/lucasAlmeidaSilveira/Disk-janitor/releases/latest), abra pra descompactar e arraste o **Disk Janitor** pra pasta **Aplicativos**.
2. Abra o app. Na primeira vez o macOS bloqueia, porque o app é assinado com um certificado próprio e não é notarizado pela Apple. Feche o aviso sem mandar o app pra Lixeira.
3. Em Ajustes do Sistema → Privacidade e Segurança, role até **Segurança** e clique em **Abrir Mesmo Assim** ao lado do Disk Janitor. Confirme com sua senha.

O bloqueio volta a cada versão nova baixada. Pelo Terminal, dá pra liberar o app antes de abrir:

```bash
xattr -dr com.apple.quarantine "/Applications/Disk Janitor.app"
```

### Opção B — Compilar no seu Mac

**Requisitos:** macOS 14 (Sonoma)+ em Apple Silicon e as Command Line Tools da Apple com Swift 6 (`xcode-select --install`). Não precisa do Xcode.

```bash
git clone https://github.com/lucasAlmeidaSilveira/Disk-janitor.git disk-janitor
cd disk-janitor
scripts/setup-signing.sh   # uma vez por Mac
scripts/install.sh
```

`setup-signing.sh` cria nas suas Chaves um certificado local, "Disk Janitor Local Signing", usado só pra assinar o app. O macOS pede sua senha duas vezes: pra confiar no certificado e pra liberar o `codesign` (escolha "Sempre Permitir"). `install.sh` compila em release, monta `build/Disk Janitor.app`, assina com esse certificado, fecha o app se estiver aberto, manda a versão antiga de `/Applications` pra Lixeira, copia a nova e abre.

### Permissões

Dê **Acesso Total ao Disco** ao app uma vez: Ajustes do Sistema → Privacidade e Segurança → Acesso Total ao Disco → **+** → Disk Janitor. Sem ele, o macOS pergunta a cada abertura se o app pode acessar "dados de outros apps" (esse consentimento só vale até o app fechar) e também pede acesso à Mesa, Documentos e Downloads.

Fora isso, o macOS pergunta uma única vez se o app pode controlar o Finder (na primeira vez que você esvazia a Lixeira) e, se você mandar um app pra Lixeira, se ele pode gerenciar apps.

Como o app é sempre assinado com o mesmo certificado local, essas permissões continuam valendo depois de rebuilds e reinstalações. Se o certificado for recriado, elas precisam ser dadas de novo.

---

## Como usar

### 1. Diagnóstico
A janela tem duas partes: à esquerda, a **barra lateral** com o resumo do disco e a lista de categorias; à direita, o que estiver selecionado. Ao abrir, a direita mostra a **Visão geral**: o gauge do disco (usado/livre/porcentagem, com cor por saturação), o card da Lixeira, o potencial por nível de risco e a legenda dos níveis.

- Clique **"Escanear tudo"** pra rodar todas as categorias em paralelo (escanear é só leitura).
- Ou clique numa categoria da lista e depois em **"Escanear agora"**.

Depois do scan, a lista fica ordenada da categoria mais pesada pra mais leve. Cada linha mostra o tamanho e uma barra proporcional à maior categoria, colorida pelo nível de risco. Categorias sem nada a limpar ficam esmaecidas no fim.

Nenhuma limpeza roda sem sua ação explícita — e sempre passa pelo preview.

### 2. Explorar uma categoria
Clique numa categoria da lista (ou navegue com as setas ↑/↓). A lista continua visível, então dá pra passar de uma categoria pra outra sem voltar. O painel da direita mostra:
- Cada item com **label, path, tamanho** (com barra proporcional), **atividade** (último uso / modificação) e uma **nota** (o que preserva ou apaga)
- Uma **explicação do tier** no topo (o que aquele nível de risco significa na prática)
- Clique nos cabeçalhos pra **ordenar** por nome, atividade ou tamanho; o campo de busca **filtra** por nome ou caminho
- O badge **"Aberto: <app>"** marca itens com arquivos abertos por um processo rodando agora (feche o app antes de limpar); **"Em uso?"** marca itens usados ou modificados nos últimos 7 dias
- Em cada linha: **seta** expande a pasta (maiores itens dentro, ou exatamente o que será removido), **olho** abre o Quick Look, **pasta** mostra no Finder
- Restos do mesmo app aparecem **agrupados**, com subtotal e checkbox do grupo
- Se o scan não conseguiu ler algo, um aviso lista os erros em vez de mostrar uma lista incompleta em silêncio

### 3. Selecionar
Clique na linha (ou na checkbox) dos itens que quiser limpar. O checkbox no header seleciona tudo o que está visível com o filtro atual. O rodapé mostra **quantos itens** e o **total em bytes**, e o resumo do disco na barra lateral projeta o espaço livre após limpar a seleção. Na lista, um contador ao lado da categoria indica quantos itens estão selecionados nela.

### 4. Preview
Clique **"Enviar para Lixeira"**. Uma janela mostra a lista final (com notas, alertas de apps abertos e de itens em uso recente e, quando a limpeza é parcial, os subcaminhos que serão removidos) + total agregado, com **Cancelar** ou **Enviar N itens para a Lixeira**. Itens que rodam um comando (como `$ docker system prune`) ganham um aviso em vermelho: o que eles removem não passa pela Lixeira.

### 5. Limpeza
Após confirmar, um overlay mostra progresso em tempo real:
- Item atual sendo processado
- Barra de progresso
- Bytes liberados até o momento

Ao terminar, um toast confirma o resultado. O gauge do disco, o card da Lixeira e o scan da categoria atualizam sozinhos.

### 6. Histórico
O botão de relógio no rodapé da barra lateral abre um painel com as últimas limpezas: categoria, bytes liberados, timestamp, itens com sucesso/falha. Quando a Lixeira é esvaziada pelo app, isso também entra no histórico.

### 7. Esvaziar a Lixeira
O que vai pra Lixeira continua ocupando espaço até ela ser esvaziada. Na **Visão geral**, o card **Lixeira** mostra quantos itens e quanto espaço ela ocupa, com o botão **"Esvaziar Lixeira…"** (também em **Arquivo → Esvaziar Lixeira…**, ⇧⌘⌫).

A janela de confirmação consulta o Finder, mostra itens e tamanho e avisa que a ação é irreversível e inclui tudo o que está na Lixeira, até o que você apagou fora do Disk Janitor. Quem apaga é o Finder, como em Finder → Esvaziar Lixeira. Se a Lixeira mudar enquanto a janela está aberta, o app não esvazia e pede pra conferir de novo.

### 8. Se se arrepender
Abra a **Lixeira** do macOS → botão direito no item → **Colocar de volta**. Funciona pra qualquer coisa que o app tenha enviado pra Lixeira e que ela ainda não tenha sido esvaziada. Depois de esvaziar, não tem volta.

---

## Categorias

### 🟢 Safe — nenhum login perdido, dados regeneráveis
| Categoria | O que faz |
|---|---|
| **Caches de browsers e apps** | Spotify, Arc, Chrome, Edge, Brave, Firefox, Opera GX, Camera Raw, Playwright, TypeScript, CloudKit + atualizações já baixadas de qualquer app (`~/Library/Caches/*.ShipIt` e `*-updater`, descobertas no scan) |
| **Ferramentas de dev** | pnpm (store e cache), npm, Yarn, pip, Homebrew, Go build, CocoaPods, Gradle (`~/.gradle/caches`), `~/.cache`, Claude Code, Codex, Xcode (DerivedData e iOS DeviceSupport) |
| **Relatórios de crash** | Dumps do Crashpad de qualquer app (`~/Library/Application Support/**/Crashpad/{pending,completed,new}`, `~/Library/Caches/*/Crashpad`) e `~/Library/Logs/DiagnosticReports`. Com 500+ relatórios num app, a nota avisa de possível **loop de crash** |
| **Docker** | Info sobre `Docker.raw` (sparse) + estimativa de `docker system prune -a --volumes`. O prune apaga de vez (não passa pela Lixeira) e só aparece com o Docker Desktop rodando |
| **Wallpapers dinâmicos** | Vídeos aerials em `~/Library/Application Support/com.apple.wallpaper/aerials/videos` — **preserva o wallpaper ativo** |

### 🟡 Caution — pode invalidar sessão local ou cache offline
| Categoria | O que faz |
|---|---|
| **Caches de apps Electron** | Cirúrgico por app: só `Cache`, `Code Cache`, `GPUCache`, caches Dawn/shader e `Service Worker/{CacheStorage,ScriptCache}` — na raiz do app e em cada `Partitions/<nome>` (é onde o Notion guarda o cache dele). Vale pra **qualquer app Electron** em `~/Library/Application Support` (detectado pela presença de pastas que só o Chromium cria), com notas específicas pra Claude, Cursor, VS Code, Discord, Notion, Figma, GatherV2 e ChatGPT Atlas. **Preserva login, cookies, IndexedDB e dados do usuário.** |
| **Imagens de VM de apps** | `~/Library/Application Support/Claude/vm_bundles/claudevm.bundle` — a VM Linux do modo Cowork/agente local do Claude desktop. O app baixa de novo quando esse modo for usado |
| **Backup do WhatsApp no iCloud** | Cópia local do backup do iPhone em `~/Library/Mobile Documents/57T9237FN3~net~whatsapp~WhatsApp/Accounts/*/backup`. **Não vai pra Lixeira**: usa `brctl evict`, que libera só o espaço no Mac e mantém o backup no iCloud. Com "Otimizar Armazenamento do Mac" desligado, o iCloud baixa tudo de novo |
| **Downloads antigos** | `.dmg`, `.pkg`, `.iso`, `.zip`, `.tar.gz`, `.xz` em `~/Downloads` com mais de 30 dias |
| **node_modules de projetos parados** | Pastas `node_modules` no `$HOME` (até 6 níveis, fora `Library`, pastas de mídia e pastas ocultas) de projetos sem commit nem instalação de dependências há mais de 14 dias. `node_modules` que é symlink pra outro projeto fica de fora |

### 🔴 Review — envolve arquivos pessoais, revisar item a item
| Categoria | O que faz |
|---|---|
| **Apps não abertos há tempos** | `/Applications/*.app` sem uso há mais de 180 dias (data de último uso do Spotlight, `kMDItemLastUsedDate`) |
| **Restos de apps removidos** | Entradas em `~/Library/{Application Support, Caches, Containers, Group Containers, Preferences, Saved Application State, HTTPStorages, WebKit, Cookies, LaunchAgents}` cujo bundle id / nome não casa com nenhum `.app` instalado (descobertos via `mdfind` + `/Applications`, `~/Applications`, `/System/Applications`; `CFBundleIdentifier`/`CFBundleName` lidos do `Info.plist`). Ignora namespace `com.apple.*` e os dados do próprio Disk Janitor; Launch Agents só entram se o programa apontado não existe mais. Helpers de apps instalados podem aparecer — por isso é review. |
| **Arquivos grandes** | Top 30 arquivos > 500 MB no `$HOME` (via `mdfind`), excluindo `node_modules/`, `.git/`, envs virtuais, bundles (`*.app`, `*.photoslibrary`, etc.), `Library/Containers/com.docker.docker/`, `Library/CloudStorage/` e tudo que já aparece em outra categoria (pastas de cache, instaladores antigos de `~/Downloads`, backup do WhatsApp no iCloud — mandar esse pra Lixeira apagaria o backup do iCloud) |

---

## Como fica seguro

Cinco garantias, aplicadas em **todo** delete:

1. **Whitelist de paths** — só `$HOME`, `/Applications`, `/opt/homebrew`. Fora disso, `assertAllowed()` nega. Antes de mover, o caminho real da pasta-mãe também é conferido, então um symlink não leva pra fora da whitelist.
2. **Nunca `rm -rf`** — só `FileManager.trashItem` (nativo macOS), via `trashPath()`/`trashChildren()`. Sempre restaurável.
3. **Processos sem shell** — `Process` com executável + array de argumentos (`run()` em `Infra/Shell.swift`), zero interpolação (sem risco de injection).
4. **Re-scan antes de limpar** — o cleaner re-executa o scan antes de agir. A UI só envia IDs, nunca dados stale.
5. **Confirmação obrigatória na UI** — nada limpa sem passar pelo `PreviewSheet`, e nada esvazia a Lixeira sem passar pelo `EmptyTrashSheet`.

Extras:
- Esvaziar a Lixeira é a única ação irreversível e mora num lugar só (`permanentlyEmptyTrash(confirmed:)`): quem apaga é o Finder, e só se a Lixeira ainda tiver exatamente o que você confirmou
- Docker.raw marcado `cleanable: false` (é sparse — não faz sentido "deletar") e fora dos totais
- Finder, Quick Look e listagem de pasta passam por `resolveAllowed()` (resolve symlinks e confere a whitelist)
- Se o plist do wallpaper estiver ilegível, ou indicar um aerial ativo que não dá pra identificar, o cleaner preserva **tudo** por precaução
- Limpezas parciais (caches Electron, relatórios de crash, wallpapers) removem exatamente os caminhos que o scan listou — nada além do que o preview mostra
- Apps abertos são detectados com `lsof` + `ps` (só leitura) a cada scan; o aviso não bloqueia a limpeza, só deixa claro o risco
- A pasta do próprio app (`~/Library/Application Support/disk-janitor`, com o histórico) nunca aparece como resto de app removido
- History log é best-effort — falha nele não aborta cleanup nem afeta bytes liberados reportados

---

## Desenvolvimento

<details>
<summary><b>Setup, workflow e arquitetura</b></summary>

### Setup
```bash
git clone <repo>
cd disk-janitor
swift build
```

### Comandos

| Comando | O que faz |
|---|---|
| `swift build` | Compila em debug. Faz o papel de typecheck. |
| `swift run DiskJanitor` | Abre o app direto do build, sem empacotar. |
| `scripts/setup-signing.sh` | Cria o certificado local que assina o app (uma vez por Mac). |
| `scripts/build-app.sh` | Build release + monta e assina `build/Disk Janitor.app`. |
| `scripts/install.sh` | Roda o build-app, troca o app de `/Applications` (o antigo vai pra Lixeira) e abre. |
| `scripts/release.sh <notas.md>` | Publica o `.zip` do app nas Releases do GitHub, com a versão de `resources/Info.plist`. O código do app precisa já estar no GitHub. |

### Fluxo — depois de alterar código

**Iterando:**
```bash
swift run DiskJanitor   # sem hot reload: feche com ⌘Q e rode de novo
```

**Refletir no app instalado em `/Applications/`:**
```bash
scripts/install.sh
```

Alias sugerido pro `~/.zshrc`:
```bash
alias dj-update='~/disk-janitor/scripts/install.sh'
```

### Arquitetura

App SwiftUI de um processo só, montado pelo SwiftPM (sem projeto Xcode). O `.app` é montado por `scripts/build-app.sh` a partir do executável, de `resources/Info.plist` e de `resources/icon.icns`.

```
Sources/DiskJanitor/
├── App/        # @main, janela e menus
├── Shared/     # Models.swift — tipos usados pelo domínio e pela UI (fonte de verdade)
├── Domain/     # regras: categorias, scanner, cleaner, safety, trash, histórico
├── Infra/      # bordas de sistema: Process, POSIX, du, df, lsof, ps, Spotlight, plist, docker, brctl, Finder
└── UI/
    ├── Store/       # estado @Observable no main actor (scans, seleção, toasts)
    ├── Views/       # telas: barra lateral, visão geral, categoria, histórico
    ├── Components/  # tabela de itens, preview, confirmação da Lixeira, gauges, badges
    └── Lib/         # formatação (bytes, datas, caminhos)
```

**Princípios:**
- **`Shared/Models.swift` é a fonte de verdade.** Domínio e UI usam os mesmos structs; nunca duplique tipos.
- **Regras em `Domain/`, sistema em `Infra/`.** Nada de SwiftUI/AppKit no domínio; processos, POSIX, Spotlight e Apple Events ficam em `Infra/`.
- **Escanear e limpar só pelo `ScanStore`.** As views leem o estado `@Observable` e chamam o store; nenhuma view chama `cleanCategory` ou esvazia a Lixeira direto.
- **Sem `Utils.swift`.** Cada função mora perto do domínio dela.
- **Sem comentários explicando O QUE o código faz.** Nomes claros fazem isso.

### Adicionar uma categoria

Único extension point: `Sources/DiskJanitor/Domain/Categories.swift`. Não precisa mexer na UI.

Passo a passo:
1. (Opcional) Adicione o scanner em `Sources/DiskJanitor/Infra/<Nome>.swift`
2. Adicione ao array `categories`:
   ```swift
   Category(
       meta: CategoryMeta(id: "minha-categoria", label: "Nome em pt-BR", description: "…", tier: .safe, icon: "globe"),
       scan: { await measureTargets(meusTargets) },
       cleanItem: { try await cleanChildren($0) }  // ou trashPath / estratégia própria
   )
   ```
3. Se o ícone for novo, mapeie a chave pra um SF Symbol no dict `icons` de `UI/Components/CategoryRow.swift`
4. `swift build` + `swift run DiskJanitor`

**Regras não-negociáveis** (ver `CLAUDE.md`): sempre `trashPath`/`trashChildren`, nunca `removeItem`/`rm`. Processos só via `run()`/`tryRun()` de `Infra/Shell.swift`.

</details>

---

## Tech stack

<table>
  <tr><td><b>Linguagem</b></td><td>Swift 6 (modo de linguagem Swift 5) · SwiftPM · Command Line Tools, sem Xcode</td></tr>
  <tr><td><b>UI</b></td><td>SwiftUI · Observation · AppKit (NSSearchField, NSWorkspace) · Quick Look · SF Symbols</td></tr>
  <tr><td><b>Sistema</b></td><td>POSIX (stat, readdir, realpath) · Spotlight (MDItem, mdfind) · Apple Events pro Finder (osascript)</td></tr>
  <tr><td><b>Dependências</b></td><td>Nenhuma</td></tr>
  <tr><td><b>Packaging</b></td><td><code>scripts/build-app.sh</code> (assinado com certificado local) · <code>.zip</code> nas Releases do GitHub (<code>scripts/release.sh</code>)</td></tr>
</table>

**Tamanho:** `.app` ~4,4 MB.

---

## Roadmap

**Feito**
- ✅ Layout mestre-detalhe: barra lateral com disco + categorias, revisão à direita
- ✅ Fluxo preview → confirmar → progresso em tempo real
- ✅ 13 categorias em 3 tiers de segurança
- ✅ Descoberta automática de apps Electron e de atualizações baixadas
- ✅ Aviso de app aberto usando o item
- ✅ Envio pra Lixeira (nunca `rm -rf`)
- ✅ History log persistente
- ✅ Logo + ícone + packaging + instalação em `/Applications`
- ✅ Reescrito em Swift nativo (SwiftUI): `.app` de ~4 MB em vez de ~271 MB, scan completo cerca de 2× mais rápido
- ✅ Esvaziar a Lixeira pelo app (via Finder, com confirmação)
- ✅ Download direto pelas Releases do GitHub

**Poderia vir depois**
- [ ] Time Machine snapshots locais (precisa `sudo` interativo)
- [ ] Assinatura + notarization pra distribuição pública (Apple Developer ID)
- [ ] Análise incremental do `$HOME` estilo treemap (GrandPerspective)
- [ ] Restore rápido do último cleanup via history log

---

## Licença

Projeto pessoal, sem licença explícita ainda. Se planeja distribuir/usar publicamente, adicione MIT ou Apache 2.0.

---

<p align="center">
  Feito com <a href="https://claude.com/claude-code">Claude Code</a>.
</p>
