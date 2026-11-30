import type { CategoryMeta, SafetyTier, ScanResult } from '@shared/ipc-contract'
import { formatBytes } from '@renderer/lib/format'
import { cn } from '@renderer/lib/utils'

const TIERS: Array<{ tier: SafetyTier; label: string; color: string }> = [
  { tier: 'safe', label: 'Seguro', color: 'bg-safe' },
  { tier: 'caution', label: 'Cuidado', color: 'bg-caution' },
  { tier: 'review', label: 'Revisar', color: 'bg-review' },
]

type PotentialBarProps = {
  categories: CategoryMeta[]
  scans: Record<string, ScanResult>
}

export function PotentialBar({ categories, scans }: PotentialBarProps) {
  const bytesByTier: Record<SafetyTier, number> = { safe: 0, caution: 0, review: 0 }
  for (const category of categories) {
    bytesByTier[category.tier] += scans[category.id]?.totalBytes ?? 0
  }
  const total = bytesByTier.safe + bytesByTier.caution + bytesByTier.review
  if (total === 0) return null

  return (
    <section className="rounded-xl border border-border/60 bg-card/70 px-5 py-4">
      <div className="flex items-baseline justify-between gap-4">
        <h2 className="text-sm text-muted-foreground">
          Potencial identificado nas categorias escaneadas
        </h2>
        <p className="font-mono text-lg font-semibold tabular-nums">{formatBytes(total)}</p>
      </div>

      <div className="mt-3 flex h-2 gap-0.5 overflow-hidden rounded-full">
        {TIERS.filter(({ tier }) => bytesByTier[tier] > 0).map(({ tier, color }) => (
          <div
            key={tier}
            className={cn('h-full min-w-1', color)}
            style={{ width: `${(bytesByTier[tier] / total) * 100}%` }}
          />
        ))}
      </div>

      <dl className="mt-3 flex flex-wrap gap-x-6 gap-y-1 text-xs">
        {TIERS.map(({ tier, label, color }) => (
          <div key={tier} className="flex items-center gap-2">
            <span className={cn('h-2 w-2 rounded-full', color)} />
            <dt className="text-muted-foreground">{label}</dt>
            <dd className="font-mono tabular-nums">{formatBytes(bytesByTier[tier])}</dd>
          </div>
        ))}
      </dl>
    </section>
  )
}
