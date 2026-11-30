import type { CategoryMeta, ScanItem } from '@shared/ipc-contract'
import {
  cacheSubpaths,
  discoverElectronApps,
  measureAppCache,
  type AppCacheTarget,
} from '../infra/appCaches'
import { scanAppLeftovers } from '../infra/appLeftovers'
import { scanUnusedApps } from '../infra/apps'
import { scanCrashStores } from '../infra/crashReports'
import { pruneDocker, readDockerState } from '../infra/docker'
import { scanOldInstallers } from '../infra/downloads'
import { measurePath } from '../infra/du'
import { evictWhatsAppBackup, listWhatsAppBackups, WHATSAPP_CONTAINER_DIR } from '../infra/icloud'
import { scanLargeFiles } from '../infra/largeFiles'
import { scanStaleNodeModules } from '../infra/nodeModules'
import { listUpdaterCaches } from '../infra/updaterCaches'
import { listInactiveWallpapers } from '../infra/wallpaper'
import { expandPath } from './safety'
import { trashChildren, trashPath } from './trash'

type Target = {
  id: string
  label: string
  path: string
  note?: string
}

type ScanOutput = {
  items: ScanItem[]
  errors: Array<{ path: string; message: string }>
  hiddenCount?: number
}

export type Category = {
  meta: CategoryMeta
  scan: () => Promise<ScanOutput>
  cleanItem: (item: ScanItem) => Promise<number>
}

const measureTargets = async (targets: readonly Target[]): Promise<ScanOutput> => {
  const errors: ScanOutput['errors'] = []
  const items: ScanItem[] = []

  await Promise.all(
    targets.map(async (target) => {
      const expanded = expandPath(target.path)
      try {
        const size = await measurePath(expanded)
        if (!size.exists || size.bytes === 0) return
        items.push({
          id: target.id,
          label: target.label,
          path: expanded,
          kind: 'directory',
          bytes: size.bytes,
          cleanable: true,
          ...(target.note ? { note: target.note } : {}),
        })
      } catch (err) {
        errors.push({ path: expanded, message: err instanceof Error ? err.message : String(err) })
      }
    })
  )

  items.sort((a, b) => b.bytes - a.bytes)
  return { items, errors }
}

const BROWSER_TARGETS: Target[] = [
  { id: 'spotify', label: 'Spotify cache', path: '~/Library/Caches/com.spotify.client' },
  { id: 'arc-caches', label: 'Arc cache', path: '~/Library/Caches/Arc' },
  { id: 'arc-browser', label: 'Arc Browser cache', path: '~/Library/Caches/company.thebrowser.Browser' },
  { id: 'chrome', label: 'Google/Chrome cache', path: '~/Library/Caches/Google' },
  { id: 'edge', label: 'Microsoft Edge cache', path: '~/Library/Caches/Microsoft Edge' },
  { id: 'brave', label: 'Brave cache', path: '~/Library/Caches/BraveSoftware' },
  { id: 'firefox', label: 'Firefox cache', path: '~/Library/Caches/Firefox' },
  { id: 'opera-gx', label: 'Opera GX cache', path: '~/Library/Caches/com.operasoftware.OperaGX' },
  { id: 'camera-raw', label: 'Camera Raw cache (Lightroom/Photoshop)', path: '~/Library/Caches/Adobe Camera Raw 2' },
  { id: 'cloudkit', label: 'CloudKit cache', path: '~/Library/Caches/CloudKit' },
  { id: 'playwright', label: 'Playwright browsers', path: '~/Library/Caches/ms-playwright' },
  { id: 'typescript', label: 'TypeScript cache', path: '~/Library/Caches/typescript' },
]

const DEV_TARGETS: Target[] = [
  { id: 'pnpm', label: 'pnpm store', path: '~/Library/pnpm/store' },
  { id: 'pnpm-cache', label: 'pnpm cache', path: '~/Library/Caches/pnpm' },
  { id: 'npm', label: 'npm cache', path: '~/.npm' },
  { id: 'yarn', label: 'Yarn cache', path: '~/Library/Caches/Yarn' },
  { id: 'cache', label: '~/.cache', path: '~/.cache' },
  { id: 'pip', label: 'pip cache', path: '~/Library/Caches/pip' },
  { id: 'homebrew', label: 'Homebrew cache', path: '~/Library/Caches/Homebrew' },
  { id: 'go-build', label: 'Go build cache', path: '~/Library/Caches/go-build' },
  { id: 'cocoapods', label: 'CocoaPods cache', path: '~/Library/Caches/CocoaPods' },
  { id: 'gradle', label: 'Gradle caches', path: '~/.gradle/caches' },
  { id: 'claude-code', label: 'Claude Code cache', path: '~/Library/Caches/claude-cli-nodejs' },
  { id: 'codex', label: 'Codex cache', path: '~/Library/Caches/Codex' },
  {
    id: 'xcode-derived-data',
    label: 'Xcode DerivedData',
    path: '~/Library/Developer/Xcode/DerivedData',
    note: 'Builds e índices. O Xcode recompila no próximo build.',
  },
  {
    id: 'xcode-device-support',
    label: 'Xcode iOS DeviceSupport',
    path: '~/Library/Developer/Xcode/iOS DeviceSupport',
    note: 'Símbolos de debug por versão do iOS. O Xcode recria ao conectar o iPhone.',
  },
]

const DIAGNOSTIC_REPORTS_TARGET = {
  id: 'diagnostic-reports',
  label: 'Relatórios de diagnóstico do macOS',
  path: '~/Library/Logs/DiagnosticReports',
  note: 'Relatórios de crash e travamento (.ips, .diag) que o macOS guarda por app.',
} satisfies Target

const CRASH_SURGE_THRESHOLD = 500

const WALLPAPER_TARGET = {
  id: 'aerials',
  label: 'Aerial wallpaper videos',
  path: '~/Library/Application Support/com.apple.wallpaper/aerials/videos',
  note: 'Vídeos de wallpapers dinâmicos. O wallpaper ativo fica de fora da contagem e da limpeza.',
} satisfies Target

const VM_IMAGE_TARGETS: Target[] = [
  {
    id: 'claude-vm',
    label: 'Claude — VM do Cowork',
    path: '~/Library/Application Support/Claude/vm_bundles/claudevm.bundle',
    note: 'Imagem Linux do modo Cowork/agente local. O Claude baixa de novo quando esse modo for usado.',
  },
]

const WHATSAPP_BACKUP_NOTE =
  'Nada vai para a Lixeira: só a cópia baixada no Mac é liberada e o backup continua no iCloud. Com "Otimizar Armazenamento do Mac" desligado, o iCloud baixa tudo de novo.'

const cleanChildren = (item: ScanItem) => trashChildren(item.path)

const scanWhatsAppBackups = async (): Promise<ScanOutput> => ({
  items: (await listWhatsAppBackups()).map(
    (backup): ScanItem => ({
      id: `whatsapp-backup:${backup.account}`,
      label: `Backup do WhatsApp — ${backup.account}`,
      path: backup.path,
      kind: 'directory',
      bytes: backup.bytes,
      cleanable: true,
      note: WHATSAPP_BACKUP_NOTE,
    })
  ),
  errors: [],
})

const listUpdaterTargets = async (): Promise<Target[]> =>
  (await listUpdaterCaches()).map(({ app, path }) => ({
    id: `updater:${path}`,
    label: `Atualização baixada — ${app}`,
    path,
    note: 'Instalador de atualização já baixado. O app baixa de novo se precisar.',
  }))

const scanBrowserCaches = async (): Promise<ScanOutput> =>
  measureTargets([...BROWSER_TARGETS, ...(await listUpdaterTargets())])

const scanWallpapers = async (): Promise<ScanOutput> => {
  const directory = expandPath(WALLPAPER_TARGET.path)
  const targets = await listInactiveWallpapers(directory)
  if (targets.length === 0) return { items: [], errors: [] }
  return {
    items: [
      {
        id: WALLPAPER_TARGET.id,
        label: WALLPAPER_TARGET.label,
        path: directory,
        kind: 'directory',
        bytes: targets.reduce((sum, target) => sum + target.bytes, 0),
        targets,
        cleanable: true,
        note: WALLPAPER_TARGET.note,
      },
    ],
    errors: [],
  }
}

// Trashes exactly what the scan listed, so the preview never understates what gets removed
const cleanTargets = async (item: ScanItem): Promise<number> => {
  let freed = 0
  for (const target of item.targets ?? []) {
    try {
      freed += await trashPath(target.path)
    } catch {
      // skip missing or locked entry
    }
  }
  return freed
}

const cleanDockerItem = async (item: ScanItem): Promise<number> => {
  if (item.id === 'docker-reclaimable') return pruneDocker()
  return 0
}

const APP_CACHE_TARGETS: AppCacheTarget[] = [
  {
    id: 'claude',
    label: 'Claude',
    base: '~/Library/Application Support/Claude',
    note: 'Cache Electron (HTTP/GPU/code). Preserva sessões e checkpoints.',
  },
  {
    id: 'cursor',
    label: 'Cursor',
    base: '~/Library/Application Support/Cursor',
    note: 'Cache Electron. Preserva workspaces recentes e extensões.',
  },
  {
    id: 'vscode',
    label: 'VS Code',
    base: '~/Library/Application Support/Code',
    note: 'Cache Electron. Preserva extensões, settings e workspaces.',
  },
  {
    id: 'discord',
    label: 'Discord',
    base: '~/Library/Application Support/discord',
    note: 'Cache de imagens/mídia. Preserva login (fica no Keychain).',
  },
  {
    id: 'notion',
    label: 'Notion',
    base: '~/Library/Application Support/Notion',
    note: 'Cache offline. Preserva login.',
  },
  {
    id: 'figma',
    label: 'Figma',
    base: '~/Library/Application Support/Figma',
    note: 'Cache Electron. Preserva drafts locais e login.',
  },
  {
    id: 'gather',
    label: 'GatherV2',
    base: '~/Library/Application Support/GatherV2',
    note: 'Cache Electron. Preserva login.',
  },
  {
    id: 'atlas',
    label: 'ChatGPT Atlas',
    base: '~/Library/Application Support/com.openai.atlas',
    note: 'Cache Electron. Preserva login e histórico.',
  },
]

const listAppCacheTargets = async (): Promise<AppCacheTarget[]> => {
  const curated = APP_CACHE_TARGETS.map((target) => ({ ...target, base: expandPath(target.base) }))
  // the volume is case-insensitive, so a curated base can differ from the on-disk name only by case
  const curatedBases = new Set(curated.map((target) => target.base.toLowerCase()))
  const discovered = (await discoverElectronApps())
    .filter(({ base }) => !curatedBases.has(base.toLowerCase()))
    .map(({ name, base }) => ({
      id: `electron:${name}`,
      label: name,
      base,
      note: 'App Electron detectado automaticamente. Só o cache HTTP/GPU/code; preserva login e dados.',
    }))
  return [...curated, ...discovered]
}

const crashNote = (reportCount: number): string => {
  const reports = reportCount === 1 ? '1 relatório' : `${reportCount} relatórios`
  return reportCount >= CRASH_SURGE_THRESHOLD
    ? `${reports} — o app pode estar crashando em loop. Vale investigar antes que acumule de novo.`
    : `${reports} de crash. O app cria de novo se crashar.`
}

const scanCrashReports = async (): Promise<ScanOutput> => {
  const [stores, diagnostics] = await Promise.all([
    scanCrashStores(),
    measureTargets([DIAGNOSTIC_REPORTS_TARGET]),
  ])
  const items: ScanItem[] = [
    ...diagnostics.items,
    ...stores.map(
      (store): ScanItem => ({
        id: `crashpad:${store.path}`,
        label: store.app,
        path: store.path,
        kind: 'directory',
        bytes: store.targets.reduce((sum, target) => sum + target.bytes, 0),
        targets: store.targets,
        cleanable: true,
        note: crashNote(store.reportCount),
      })
    ),
  ]
  items.sort((a, b) => b.bytes - a.bytes)
  return { items, errors: diagnostics.errors }
}

const scanAppCaches = async (): Promise<ScanOutput> => {
  const items: ScanItem[] = []
  await Promise.all(
    (await listAppCacheTargets()).map(async (target) => {
      const targets = await measureAppCache(target.base)
      if (targets.length === 0) return
      items.push({
        id: target.id,
        label: target.label,
        path: target.base,
        kind: 'directory',
        bytes: targets.reduce((sum, cache) => sum + cache.bytes, 0),
        targets,
        cleanable: true,
        ...(target.note ? { note: target.note } : {}),
      })
    })
  )
  items.sort((a, b) => b.bytes - a.bytes)
  return { items, errors: [] }
}

const scanLargeFilesDeduped = async (): Promise<ScanOutput> => {
  const [oldInstallers, updaters, appCaches] = await Promise.all([
    scanOldInstallers(),
    listUpdaterTargets(),
    listAppCacheTargets(),
  ])
  const installers = new Set(oldInstallers.map((item) => item.path))
  const coveredElsewhere = [
    ...[...BROWSER_TARGETS, ...DEV_TARGETS, ...VM_IMAGE_TARGETS, WALLPAPER_TARGET, ...updaters].map(
      (target) => expandPath(target.path)
    ),
    // trashing a file inside the iCloud container would delete the backup from iCloud itself
    expandPath(WHATSAPP_CONTAINER_DIR),
    ...(await Promise.all(appCaches.map((target) => cacheSubpaths(target.base)))).flat(),
  ].map((directory) => directory + '/')

  return scanLargeFiles(
    (path) => installers.has(path) || coveredElsewhere.some((root) => path.startsWith(root))
  )
}

const CATEGORIES: Category[] = [
  {
    meta: {
      id: 'browser-caches',
      label: 'Caches de browsers e apps',
      description:
        'Caches de Spotify, Arc, Chrome, Edge, Brave, Firefox e atualizações já baixadas. Re-cachea sozinho, não desloga.',
      tier: 'safe',
      icon: 'globe',
    },
    scan: scanBrowserCaches,
    cleanItem: cleanChildren,
  },
  {
    meta: {
      id: 'dev-tools',
      label: 'Ferramentas de dev',
      description:
        'Caches de pnpm, npm, Yarn, pip, Homebrew, Go, CocoaPods, Gradle, Xcode e ~/.cache. Regenera quando você rodar os projetos.',
      tier: 'safe',
      icon: 'terminal',
    },
    scan: () => measureTargets(DEV_TARGETS),
    cleanItem: cleanChildren,
  },
  {
    meta: {
      id: 'crash-reports',
      label: 'Relatórios de crash',
      description:
        'Dumps de crash dos apps (Crashpad) e relatórios de diagnóstico do macOS. Um app em loop de crash acumula GBs aqui.',
      tier: 'safe',
      icon: 'bug',
    },
    scan: scanCrashReports,
    cleanItem: (item) => (item.targets ? cleanTargets(item) : cleanChildren(item)),
  },
  {
    meta: {
      id: 'docker',
      label: 'Docker',
      description: 'Volumes/imagens órfãos e Docker.raw (sparse — geralmente menor que aparenta).',
      tier: 'safe',
      icon: 'container',
    },
    scan: async () => {
      const state = await readDockerState()
      const items: ScanItem[] = []
      if (state.raw.exists) {
        items.push({
          id: 'docker-raw',
          label: 'Docker.raw (uso real)',
          path: state.raw.path,
          kind: 'file',
          bytes: state.raw.bytes,
          cleanable: false,
          note: 'Sparse file — o tamanho real cresce e encolhe com o uso da VM.',
        })
      }
      if (state.reclaimableBytes !== null && state.reclaimableBytes > 0) {
        items.push({
          id: 'docker-reclaimable',
          label: 'Recuperável via prune',
          path: 'docker system prune -a --volumes',
          kind: 'command',
          bytes: state.reclaimableBytes,
          cleanable: true,
          note: state.daemonRunning
            ? 'Estimativa do daemon. Inclui build cache, imagens/volumes órfãos.'
            : 'Docker Desktop precisa estar rodando para estimar.',
        })
      }
      return { items, errors: [] }
    },
    cleanItem: cleanDockerItem,
  },
  {
    meta: {
      id: 'wallpapers',
      label: 'Wallpapers dinâmicos (aerials)',
      description: 'Vídeos de wallpapers que você experimentou. Re-baixam se reabilitar.',
      tier: 'safe',
      icon: 'image',
    },
    scan: scanWallpapers,
    cleanItem: cleanTargets,
  },
  {
    meta: {
      id: 'app-caches',
      label: 'Caches de apps Electron',
      description:
        'Cache HTTP/GPU/code de todo app Electron encontrado no Mac. Preserva login e dados do usuário.',
      tier: 'caution',
      icon: 'layers',
    },
    scan: scanAppCaches,
    cleanItem: cleanTargets,
  },
  {
    meta: {
      id: 'vm-images',
      label: 'Imagens de VM de apps',
      description:
        'Máquinas virtuais que apps baixam para rodar agentes locais (Cowork do Claude). O app baixa de novo quando precisar.',
      tier: 'caution',
      icon: 'server',
    },
    scan: () => measureTargets(VM_IMAGE_TARGETS),
    cleanItem: (item) => trashPath(item.path),
  },
  {
    meta: {
      id: 'whatsapp-icloud-backup',
      label: 'Backup do WhatsApp no iCloud',
      description:
        'Cópia local do backup do WhatsApp do iPhone, baixada pelo iCloud Drive. Libera só o espaço no Mac — o backup continua no iCloud.',
      tier: 'caution',
      icon: 'cloud',
    },
    scan: scanWhatsAppBackups,
    cleanItem: (item) => evictWhatsAppBackup(item.path),
  },
  {
    meta: {
      id: 'old-downloads',
      label: 'Downloads antigos',
      description: 'Instaladores (.dmg, .pkg, .zip, .iso) em ~/Downloads com mais de 30 dias.',
      tier: 'caution',
      icon: 'download',
    },
    scan: async () => ({ items: await scanOldInstallers(), errors: [] }),
    cleanItem: (item) => trashPath(item.path),
  },
  {
    meta: {
      id: 'stale-node-modules',
      label: 'node_modules de projetos parados',
      description:
        'Pastas node_modules de projetos sem commit nem instalação de dependências há mais de 14 dias. Voltam com um install.',
      tier: 'caution',
      icon: 'package',
    },
    scan: async () => ({ items: await scanStaleNodeModules(), errors: [] }),
    cleanItem: (item) => trashPath(item.path),
  },
  {
    meta: {
      id: 'unused-apps',
      label: 'Apps não abertos há tempos',
      description: 'Apps em /Applications sem uso há mais de 6 meses (via Spotlight).',
      tier: 'review',
      icon: 'app',
    },
    scan: async () => ({ items: await scanUnusedApps(), errors: [] }),
    cleanItem: (item) => trashPath(item.path),
  },
  {
    meta: {
      id: 'app-leftovers',
      label: 'Restos de apps removidos',
      description:
        'Caches, preferências e dados de apps que não estão mais instalados. Helpers de apps ativos e ferramentas de linha de comando podem aparecer — revise.',
      tier: 'review',
      icon: 'ghost',
    },
    scan: async () => ({ items: await scanAppLeftovers(), errors: [] }),
    cleanItem: (item) => trashPath(item.path),
  },
  {
    meta: {
      id: 'large-files',
      label: 'Arquivos grandes',
      description:
        'Top 30 arquivos com mais de 500 MB no seu $HOME (excluindo bundles, dev cruft e o que já aparece em outras categorias).',
      tier: 'review',
      icon: 'file',
    },
    scan: scanLargeFilesDeduped,
    cleanItem: (item) => trashPath(item.path),
  },
]

export function listCategories(): CategoryMeta[] {
  return CATEGORIES.map((c) => c.meta)
}

export function findCategory(id: string): Category | undefined {
  return CATEGORIES.find((c) => c.meta.id === id)
}
