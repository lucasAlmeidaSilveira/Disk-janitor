import {
  AlertTriangle,
  AppWindow,
  Bug,
  Cloud,
  Container,
  Download,
  FileSearch,
  Ghost,
  Globe,
  Image as ImageIcon,
  Layers,
  Loader2,
  Package,
  Server,
  Terminal,
} from 'lucide-react'
import type { CategoryMeta, SafetyTier, ScanResult } from '@shared/ipc-contract'
import { formatBytes } from '@renderer/lib/format'
import { cn } from '@renderer/lib/utils'

const ICONS = {
  globe: Globe,
  terminal: Terminal,
  container: Container,
  image: ImageIcon,
  layers: Layers,
  download: Download,
  app: AppWindow,
  file: FileSearch,
  ghost: Ghost,
  bug: Bug,
  server: Server,
  cloud: Cloud,
  package: Package,
} as const

const TIER_BAR: Record<SafetyTier, string> = {
  safe: 'bg-safe',
  caution: 'bg-caution',
  review: 'bg-review',
}

type CategoryRowProps = {
  category: CategoryMeta
  scan: ScanResult | undefined
  loading: boolean
  active: boolean
  maxBytes: number
  selectedCount: number
  onOpen: () => void
}

export function CategoryRow({
  category,
  scan,
  loading,
  active,
  maxBytes,
  selectedCount,
  onOpen,
}: CategoryRowProps) {
  const Icon = ICONS[category.icon as keyof typeof ICONS] ?? Globe
  const bytes = scan?.totalBytes ?? 0
  const barPct = bytes > 0 && maxBytes > 0 ? Math.max(2, (bytes / maxBytes) * 100) : 0

  return (
    <button
      type="button"
      onClick={onOpen}
      title={`${category.label}\n${category.description}`}
      aria-current={active ? 'page' : undefined}
      className={cn(
        'flex w-full items-center gap-3 rounded-md px-2.5 py-2 text-left transition-colors focus-visible:outline-none focus-visible:ring-2 focus-visible:ring-ring',
        active ? 'bg-accent' : 'hover:bg-accent/50'
      )}
    >
      <Icon
        className={cn('h-4 w-4 shrink-0', active ? 'text-foreground' : 'text-muted-foreground')}
      />
      <div className="min-w-0 flex-1">
        <div className="flex items-center gap-2">
          <span
            className={cn(
              'min-w-0 flex-1 truncate text-[13px] font-medium',
              scan && bytes === 0 && 'text-muted-foreground'
            )}
          >
            {category.label}
          </span>
          {scan && scan.errors.length > 0 && (
            <AlertTriangle
              className="h-3 w-3 shrink-0 text-caution"
              aria-label="Scan incompleto"
            />
          )}
          {selectedCount > 0 && (
            <span
              className="shrink-0 rounded-full bg-primary/15 px-1.5 text-[11px] font-medium leading-4 text-primary tabular-nums"
              title={`${selectedCount} ${selectedCount === 1 ? 'item selecionado' : 'itens selecionados'} para limpeza`}
            >
              {selectedCount}
            </span>
          )}
          {loading ? (
            <Loader2 className="h-3.5 w-3.5 shrink-0 animate-spin text-muted-foreground" />
          ) : (
            <span
              className={cn(
                'shrink-0 font-mono text-xs tabular-nums',
                bytes === 0 && 'text-muted-foreground'
              )}
            >
              {scan ? formatBytes(bytes) : '—'}
            </span>
          )}
        </div>
        <div className="mt-1.5 h-0.5 overflow-hidden rounded-full bg-secondary/70">
          <div
            className={cn('h-full rounded-full transition-[width] duration-500', TIER_BAR[category.tier])}
            style={{ width: `${barPct}%` }}
          />
        </div>
      </div>
    </button>
  )
}
