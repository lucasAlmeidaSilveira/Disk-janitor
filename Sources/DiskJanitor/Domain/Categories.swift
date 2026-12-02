import Foundation

private struct Target: Sendable {
    let id: String
    let label: String
    let path: String
    var note: String?
}

struct ScanOutput: Sendable {
    var items: [ScanItem]
    var errors: [ScanIssue] = []
    var hiddenCount = 0
}

struct Category: Sendable {
    let meta: CategoryMeta
    let scan: @Sendable () async throws -> ScanOutput
    let cleanItem: @Sendable (ScanItem) async throws -> Int
}

private func measureTargets(_ targets: [Target]) async -> ScanOutput {
    let items = await targets.concurrentMap { target -> ScanItem? in
        let expanded = expandPath(target.path)
        let size = await measurePath(expanded)
        guard size.exists, size.bytes > 0 else { return nil }
        return ScanItem(id: target.id, label: target.label, path: expanded, kind: .directory, bytes: size.bytes, note: target.note)
    }
    return ScanOutput(items: items.compactMap { $0 }.sorted { $0.bytes > $1.bytes })
}

private let browserTargets = [
    Target(id: "spotify", label: "Spotify cache", path: "~/Library/Caches/com.spotify.client"),
    Target(id: "arc-caches", label: "Arc cache", path: "~/Library/Caches/Arc"),
    Target(id: "arc-browser", label: "Arc Browser cache", path: "~/Library/Caches/company.thebrowser.Browser"),
    Target(id: "chrome", label: "Google/Chrome cache", path: "~/Library/Caches/Google"),
    Target(id: "edge", label: "Microsoft Edge cache", path: "~/Library/Caches/Microsoft Edge"),
    Target(id: "brave", label: "Brave cache", path: "~/Library/Caches/BraveSoftware"),
    Target(id: "firefox", label: "Firefox cache", path: "~/Library/Caches/Firefox"),
    Target(id: "opera-gx", label: "Opera GX cache", path: "~/Library/Caches/com.operasoftware.OperaGX"),
    Target(id: "camera-raw", label: "Camera Raw cache (Lightroom/Photoshop)", path: "~/Library/Caches/Adobe Camera Raw 2"),
    Target(id: "cloudkit", label: "CloudKit cache", path: "~/Library/Caches/CloudKit"),
    Target(id: "playwright", label: "Playwright browsers", path: "~/Library/Caches/ms-playwright"),
    Target(id: "typescript", label: "TypeScript cache", path: "~/Library/Caches/typescript"),
]

private let devTargets = [
    Target(id: "pnpm", label: "pnpm store", path: "~/Library/pnpm/store"),
    Target(id: "pnpm-cache", label: "pnpm cache", path: "~/Library/Caches/pnpm"),
    Target(id: "npm", label: "npm cache", path: "~/.npm"),
    Target(id: "yarn", label: "Yarn cache", path: "~/Library/Caches/Yarn"),
    Target(id: "cache", label: "~/.cache", path: "~/.cache"),
    Target(id: "pip", label: "pip cache", path: "~/Library/Caches/pip"),
    Target(id: "homebrew", label: "Homebrew cache", path: "~/Library/Caches/Homebrew"),
    Target(id: "go-build", label: "Go build cache", path: "~/Library/Caches/go-build"),
    Target(id: "cocoapods", label: "CocoaPods cache", path: "~/Library/Caches/CocoaPods"),
    Target(id: "gradle", label: "Gradle caches", path: "~/.gradle/caches"),
    Target(id: "claude-code", label: "Claude Code cache", path: "~/Library/Caches/claude-cli-nodejs"),
    Target(id: "codex", label: "Codex cache", path: "~/Library/Caches/Codex"),
    Target(
        id: "xcode-derived-data",
        label: "Xcode DerivedData",
        path: "~/Library/Developer/Xcode/DerivedData",
        note: "Builds e índices. O Xcode recompila no próximo build."
    ),
    Target(
        id: "xcode-device-support",
        label: "Xcode iOS DeviceSupport",
        path: "~/Library/Developer/Xcode/iOS DeviceSupport",
        note: "Símbolos de debug por versão do iOS. O Xcode recria ao conectar o iPhone."
    ),
]

private let diagnosticReportsTarget = Target(
    id: "diagnostic-reports",
    label: "Relatórios de diagnóstico do macOS",
    path: "~/Library/Logs/DiagnosticReports",
    note: "Relatórios de crash e travamento (.ips, .diag) que o macOS guarda por app."
)

private let crashSurgeThreshold = 500

private let wallpaperTarget = Target(
    id: "aerials",
    label: "Aerial wallpaper videos",
    path: "~/Library/Application Support/com.apple.wallpaper/aerials/videos",
    note: "Vídeos de wallpapers dinâmicos. O wallpaper ativo fica de fora da contagem e da limpeza."
)

private let vmImageTargets = [
    Target(
        id: "claude-vm",
        label: "Claude — VM do Cowork",
        path: "~/Library/Application Support/Claude/vm_bundles/claudevm.bundle",
        note: "Imagem Linux do modo Cowork/agente local. O Claude baixa de novo quando esse modo for usado."
    ),
]

private let whatsappBackupNote =
    "Nada vai para a Lixeira: só a cópia baixada no Mac é liberada e o backup continua no iCloud. Com \"Otimizar Armazenamento do Mac\" desligado, o iCloud baixa tudo de novo."

private func cleanChildren(_ item: ScanItem) async throws -> Int {
    try await trashChildren(item.path)
}

private func scanWhatsAppBackups() -> ScanOutput {
    ScanOutput(items: listWhatsAppBackups().map { backup in
        ScanItem(
            id: "whatsapp-backup:\(backup.account)",
            label: "Backup do WhatsApp — \(backup.account)",
            path: backup.path,
            kind: .directory,
            bytes: backup.bytes,
            note: whatsappBackupNote
        )
    })
}

private func listUpdaterTargets() -> [Target] {
    listUpdaterCaches().map { cache in
        Target(
            id: "updater:\(cache.path)",
            label: "Atualização baixada — \(cache.app)",
            path: cache.path,
            note: "Instalador de atualização já baixado. O app baixa de novo se precisar."
        )
    }
}

private func scanBrowserCaches() async -> ScanOutput {
    await measureTargets(browserTargets + listUpdaterTargets())
}

private func scanWallpapers() -> ScanOutput {
    let directory = expandPath(wallpaperTarget.path)
    let targets = listInactiveWallpapers(directory)
    if targets.isEmpty { return ScanOutput(items: []) }
    return ScanOutput(items: [
        ScanItem(
            id: wallpaperTarget.id,
            label: wallpaperTarget.label,
            path: directory,
            kind: .directory,
            bytes: targets.reduce(0) { $0 + $1.bytes },
            targets: targets,
            note: wallpaperTarget.note
        ),
    ])
}

// Trashes exactly what the scan listed, so the preview never understates what gets removed
private func cleanTargets(_ item: ScanItem) async -> Int {
    var freed = 0
    for target in item.targets ?? [] {
        // skip a missing or locked entry
        if let bytes = try? await trashPath(target.path) {
            freed += bytes
        }
    }
    return freed
}

private func cleanDockerItem(_ item: ScanItem) async -> Int {
    item.id == "docker-reclaimable" ? await pruneDocker() : 0
}

private let appCacheTargets = [
    AppCacheTarget(
        id: "claude",
        label: "Claude",
        base: "~/Library/Application Support/Claude",
        note: "Cache Electron (HTTP/GPU/code). Preserva sessões e checkpoints."
    ),
    AppCacheTarget(
        id: "cursor",
        label: "Cursor",
        base: "~/Library/Application Support/Cursor",
        note: "Cache Electron. Preserva workspaces recentes e extensões."
    ),
    AppCacheTarget(
        id: "vscode",
        label: "VS Code",
        base: "~/Library/Application Support/Code",
        note: "Cache Electron. Preserva extensões, settings e workspaces."
    ),
    AppCacheTarget(
        id: "discord",
        label: "Discord",
        base: "~/Library/Application Support/discord",
        note: "Cache de imagens/mídia. Preserva login (fica no Keychain)."
    ),
    AppCacheTarget(
        id: "notion",
        label: "Notion",
        base: "~/Library/Application Support/Notion",
        note: "Cache offline. Preserva login."
    ),
    AppCacheTarget(
        id: "figma",
        label: "Figma",
        base: "~/Library/Application Support/Figma",
        note: "Cache Electron. Preserva drafts locais e login."
    ),
    AppCacheTarget(
        id: "gather",
        label: "GatherV2",
        base: "~/Library/Application Support/GatherV2",
        note: "Cache Electron. Preserva login."
    ),
    AppCacheTarget(
        id: "atlas",
        label: "ChatGPT Atlas",
        base: "~/Library/Application Support/com.openai.atlas",
        note: "Cache Electron. Preserva login e histórico."
    ),
]

private func listAppCacheTargets() -> [AppCacheTarget] {
    let curated = appCacheTargets.map { target in
        AppCacheTarget(id: target.id, label: target.label, base: expandPath(target.base), note: target.note)
    }
    // the volume is case-insensitive, so a curated base can differ from the on-disk name only by case
    let curatedBases = Set(curated.map { $0.base.lowercased() })
    let discovered = discoverElectronApps()
        .filter { !curatedBases.contains($0.base.lowercased()) }
        .map { app in
            AppCacheTarget(
                id: "electron:\(app.name)",
                label: app.name,
                base: app.base,
                note: "App Electron detectado automaticamente. Só o cache HTTP/GPU/code; preserva login e dados."
            )
        }
    return curated + discovered
}

private func crashNote(_ reportCount: Int) -> String {
    let reports = reportCount == 1 ? "1 relatório" : "\(reportCount) relatórios"
    return reportCount >= crashSurgeThreshold
        ? "\(reports) — o app pode estar crashando em loop. Vale investigar antes que acumule de novo."
        : "\(reports) de crash. O app cria de novo se crashar."
}

private func scanCrashReports() async -> ScanOutput {
    async let stores = scanCrashStores()
    let diagnostics = await measureTargets([diagnosticReportsTarget])
    let crashpads = await stores.map { store in
        ScanItem(
            id: "crashpad:\(store.path)",
            label: store.app,
            path: store.path,
            kind: .directory,
            bytes: store.targets.reduce(0) { $0 + $1.bytes },
            targets: store.targets,
            note: crashNote(store.reportCount)
        )
    }
    let items = (diagnostics.items + crashpads).sorted { $0.bytes > $1.bytes }
    return ScanOutput(items: items, errors: diagnostics.errors)
}

private func scanAppCaches() async -> ScanOutput {
    let items = await listAppCacheTargets().concurrentMap { target -> ScanItem? in
        let targets = await measureAppCache(target.base)
        if targets.isEmpty { return nil }
        return ScanItem(
            id: target.id,
            label: target.label,
            path: target.base,
            kind: .directory,
            bytes: targets.reduce(0) { $0 + $1.bytes },
            targets: targets,
            note: target.note
        )
    }
    return ScanOutput(items: items.compactMap { $0 }.sorted { $0.bytes > $1.bytes })
}

private func scanLargeFilesDeduped() async -> ScanOutput {
    let installers = Set(scanOldInstallers().map(\.path))
    let directories = (browserTargets + devTargets + vmImageTargets + [wallpaperTarget] + listUpdaterTargets())
        .map { expandPath($0.path) }
        // trashing a file inside the iCloud container would delete the backup from iCloud itself
        + [expandPath(whatsappContainerDir)]
        + listAppCacheTargets().flatMap { cacheSubpaths($0.base) }
    let coveredElsewhere = directories.map { $0 + "/" }

    let scan = await scanLargeFiles { path in
        installers.contains(path) || coveredElsewhere.contains { path.hasPrefix($0) }
    }
    return ScanOutput(items: scan.items, errors: scan.errors, hiddenCount: scan.hiddenCount)
}

private func scanDocker() async -> ScanOutput {
    let state = await readDockerState()
    var items: [ScanItem] = []
    if state.raw.exists {
        items.append(ScanItem(
            id: "docker-raw",
            label: "Docker.raw (uso real)",
            path: state.raw.path,
            kind: .file,
            bytes: state.raw.bytes,
            note: "Sparse file — o tamanho real cresce e encolhe com o uso da VM.",
            cleanable: false
        ))
    }
    if let reclaimable = state.reclaimableBytes, reclaimable > 0 {
        items.append(ScanItem(
            id: "docker-reclaimable",
            label: "Recuperável via prune",
            path: "docker system prune -a --volumes",
            kind: .command,
            bytes: reclaimable,
            note: state.daemonRunning
                ? "Estimativa do daemon. Inclui build cache, imagens/volumes órfãos."
                : "Docker Desktop precisa estar rodando para estimar."
        ))
    }
    return ScanOutput(items: items)
}

private let categories: [Category] = [
    Category(
        meta: CategoryMeta(
            id: "browser-caches",
            label: "Caches de browsers e apps",
            description: "Caches de Spotify, Arc, Chrome, Edge, Brave, Firefox e atualizações já baixadas. Re-cachea sozinho, não desloga.",
            tier: .safe,
            icon: "globe"
        ),
        scan: { await scanBrowserCaches() },
        cleanItem: { try await cleanChildren($0) }
    ),
    Category(
        meta: CategoryMeta(
            id: "dev-tools",
            label: "Ferramentas de dev",
            description: "Caches de pnpm, npm, Yarn, pip, Homebrew, Go, CocoaPods, Gradle, Xcode e ~/.cache. Regenera quando você rodar os projetos.",
            tier: .safe,
            icon: "terminal"
        ),
        scan: { await measureTargets(devTargets) },
        cleanItem: { try await cleanChildren($0) }
    ),
    Category(
        meta: CategoryMeta(
            id: "crash-reports",
            label: "Relatórios de crash",
            description: "Dumps de crash dos apps (Crashpad) e relatórios de diagnóstico do macOS. Um app em loop de crash acumula GBs aqui.",
            tier: .safe,
            icon: "bug"
        ),
        scan: { await scanCrashReports() },
        cleanItem: { item in item.targets == nil ? try await cleanChildren(item) : await cleanTargets(item) }
    ),
    Category(
        meta: CategoryMeta(
            id: "docker",
            label: "Docker",
            description: "Volumes/imagens órfãos e Docker.raw (sparse — geralmente menor que aparenta).",
            tier: .safe,
            icon: "container"
        ),
        scan: { await scanDocker() },
        cleanItem: { await cleanDockerItem($0) }
    ),
    Category(
        meta: CategoryMeta(
            id: "wallpapers",
            label: "Wallpapers dinâmicos (aerials)",
            description: "Vídeos de wallpapers que você experimentou. Re-baixam se reabilitar.",
            tier: .safe,
            icon: "image"
        ),
        scan: { scanWallpapers() },
        cleanItem: { await cleanTargets($0) }
    ),
    Category(
        meta: CategoryMeta(
            id: "app-caches",
            label: "Caches de apps Electron",
            description: "Cache HTTP/GPU/code de todo app Electron encontrado no Mac. Preserva login e dados do usuário.",
            tier: .caution,
            icon: "layers"
        ),
        scan: { await scanAppCaches() },
        cleanItem: { await cleanTargets($0) }
    ),
    Category(
        meta: CategoryMeta(
            id: "vm-images",
            label: "Imagens de VM de apps",
            description: "Máquinas virtuais que apps baixam para rodar agentes locais (Cowork do Claude). O app baixa de novo quando precisar.",
            tier: .caution,
            icon: "server"
        ),
        scan: { await measureTargets(vmImageTargets) },
        cleanItem: { try await trashPath($0.path) }
    ),
    Category(
        meta: CategoryMeta(
            id: "whatsapp-icloud-backup",
            label: "Backup do WhatsApp no iCloud",
            description: "Cópia local do backup do WhatsApp do iPhone, baixada pelo iCloud Drive. Libera só o espaço no Mac — o backup continua no iCloud.",
            tier: .caution,
            icon: "cloud"
        ),
        scan: { scanWhatsAppBackups() },
        cleanItem: { try await evictWhatsAppBackup($0.path) }
    ),
    Category(
        meta: CategoryMeta(
            id: "old-downloads",
            label: "Downloads antigos",
            description: "Instaladores (.dmg, .pkg, .zip, .iso) em ~/Downloads com mais de 30 dias.",
            tier: .caution,
            icon: "download"
        ),
        scan: { ScanOutput(items: scanOldInstallers()) },
        cleanItem: { try await trashPath($0.path) }
    ),
    Category(
        meta: CategoryMeta(
            id: "stale-node-modules",
            label: "node_modules de projetos parados",
            description: "Pastas node_modules de projetos sem commit nem instalação de dependências há mais de 14 dias. Voltam com um install.",
            tier: .caution,
            icon: "package"
        ),
        scan: { ScanOutput(items: await scanStaleNodeModules()) },
        cleanItem: { try await trashPath($0.path) }
    ),
    Category(
        meta: CategoryMeta(
            id: "unused-apps",
            label: "Apps não abertos há tempos",
            description: "Apps em /Applications sem uso há mais de 6 meses (via Spotlight).",
            tier: .review,
            icon: "app"
        ),
        scan: { ScanOutput(items: await scanUnusedApps()) },
        cleanItem: { try await trashPath($0.path) }
    ),
    Category(
        meta: CategoryMeta(
            id: "app-leftovers",
            label: "Restos de apps removidos",
            description: "Caches, preferências e dados de apps que não estão mais instalados. Helpers de apps ativos e ferramentas de linha de comando podem aparecer — revise.",
            tier: .review,
            icon: "ghost"
        ),
        scan: { ScanOutput(items: try await scanAppLeftovers()) },
        cleanItem: { try await trashPath($0.path) }
    ),
    Category(
        meta: CategoryMeta(
            id: "large-files",
            label: "Arquivos grandes",
            description: "Top 30 arquivos com mais de 500 MB no seu $HOME (excluindo bundles, dev cruft e o que já aparece em outras categorias).",
            tier: .review,
            icon: "file"
        ),
        scan: { await scanLargeFilesDeduped() },
        cleanItem: { try await trashPath($0.path) }
    ),
]

func listCategories() -> [CategoryMeta] {
    categories.map(\.meta)
}

func findCategory(_ id: String) -> Category? {
    categories.first { $0.meta.id == id }
}
