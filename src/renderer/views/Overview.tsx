import { Loader2, RefreshCw, Sparkles } from 'lucide-react'
import type { SafetyTier } from '@shared/ipc-contract'
import { Button } from '@renderer/components/ui/button'
import { DiskGauge } from '@renderer/components/DiskGauge'
import { PotentialBar } from '@renderer/components/PotentialBar'
import { SafetyBadge, TIER_EXPLANATION } from '@renderer/components/SafetyBadge'
import { useSelectedBytes } from '@renderer/hooks/useSelectedBytes'
import { useScanStore } from '@renderer/store/scan.store'

const TIERS: SafetyTier[] = ['safe', 'caution', 'review']

export function Overview() {
  const disk = useScanStore((s) => s.disk)
  const diskLoading = useScanStore((s) => s.diskLoading)
  const categories = useScanStore((s) => s.categories)
  const scans = useScanStore((s) => s.scans)
  const anyLoading = useScanStore((s) => s.loadingCategoryIds.size > 0)
  const refreshDisk = useScanStore((s) => s.refreshDisk)
  const runAllScans = useScanStore((s) => s.runAllScans)

  const selectedBytes = useSelectedBytes()
  const nothingScanned = Object.keys(scans).length === 0

  return (
    <div className="flex h-full flex-col">
      <header className="drag-region flex items-start justify-between gap-6 px-8 pb-5 pt-6">
        <div>
          <h1 className="text-xl font-semibold tracking-tight">Visão geral</h1>
          <p className="text-sm text-muted-foreground">
            Diagnóstico e limpeza do disco, por categorias.
          </p>
        </div>
        <Button variant="ghost" size="sm" onClick={refreshDisk} disabled={diskLoading}>
          <RefreshCw className={diskLoading ? 'h-4 w-4 animate-spin' : 'h-4 w-4'} />
          Atualizar disco
        </Button>
      </header>

      <main className="scrollbar-thin flex-1 overflow-y-auto px-8 pb-8">
        <div className="max-w-5xl space-y-5">
          <DiskGauge disk={disk} loading={diskLoading} selectedBytes={selectedBytes} />

          {nothingScanned ? (
            <section className="rounded-xl border border-dashed border-border/70 px-6 py-8 text-center">
              <p className="text-sm font-medium">Nenhuma categoria escaneada ainda</p>
              <p className="mt-1 text-sm text-muted-foreground">
                O scan só mede. Nada vai para a Lixeira sem você revisar e confirmar.
              </p>
              <Button className="mt-4" onClick={runAllScans} disabled={anyLoading}>
                {anyLoading ? (
                  <>
                    <Loader2 className="h-4 w-4 animate-spin" />
                    Escaneando
                  </>
                ) : (
                  <>
                    <Sparkles className="h-4 w-4" />
                    Escanear tudo
                  </>
                )}
              </Button>
            </section>
          ) : (
            <PotentialBar categories={categories} scans={scans} />
          )}

          <section className="rounded-xl border border-border/60 bg-card/70 px-5 py-4">
            <h2 className="text-sm text-muted-foreground">Níveis de risco das categorias</h2>
            <dl className="mt-3 space-y-2.5">
              {TIERS.map((tier) => (
                <div key={tier} className="flex items-start gap-3">
                  <dt className="w-24 shrink-0">
                    <SafetyBadge tier={tier} />
                  </dt>
                  <dd className="text-sm text-muted-foreground">{TIER_EXPLANATION[tier]}</dd>
                </div>
              ))}
            </dl>
          </section>
        </div>
      </main>
    </div>
  )
}
