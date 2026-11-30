import { AlertTriangle, ArrowLeft, Info, RefreshCw, Loader2 } from 'lucide-react'
import { useMemo, useState } from 'react'
import { toast } from 'sonner'
import type { CategoryMeta, ScanResult } from '@shared/ipc-contract'
import { Button } from '@renderer/components/ui/button'
import { CleanupBar } from '@renderer/components/CleanupBar'
import { ItemTable } from '@renderer/components/ItemTable'
import { PreviewDialog } from '@renderer/components/PreviewDialog'
import { SafetyBadge } from '@renderer/components/SafetyBadge'
import { formatBytes, formatPath } from '@renderer/lib/format'
import { useScanStore } from '@renderer/store/scan.store'
import { useSelectionStore } from '@renderer/store/selection.store'

type CategoryViewProps = {
  category: CategoryMeta
  scan: ScanResult | undefined
}

const TIER_EXPLANATION: Record<CategoryMeta['tier'], string> = {
  safe: 'Baixo risco: caches ou dados regeneráveis. Nenhum login é perdido.',
  caution: 'Risco médio: pode invalidar sessões locais ou cache offline dos apps.',
  review: 'Alto risco: envolve arquivos pessoais. Revise item por item.',
}

export function CategoryView({ category, scan }: CategoryViewProps) {
  const closeCategory = useScanStore((s) => s.closeCategory)
  const runScan = useScanStore((s) => s.runScan)
  const cleanCategory = useScanStore((s) => s.cleanCategory)
  const loading = useScanStore((s) => s.loadingCategoryIds.has(category.id))
  const cleaning = useScanStore((s) => s.cleaningCategoryIds.has(category.id))

  const selectedIds = useSelectionStore((s) => s.selection[category.id])
  const toggle = useSelectionStore((s) => s.toggle)
  const setMany = useSelectionStore((s) => s.setMany)
  const clear = useSelectionStore((s) => s.clear)

  const [previewOpen, setPreviewOpen] = useState(false)

  const cleanableItems = useMemo(
    () => (scan ? scan.items.filter((i) => i.cleanable !== false) : []),
    [scan]
  )
  const selected = selectedIds ?? new Set<string>()
  const selectedItems = cleanableItems.filter((i) => selected.has(i.id))
  const selectedBytes = selectedItems.reduce((sum, i) => sum + i.bytes, 0)

  const handleClean = async () => {
    setPreviewOpen(false)
    const ids = selectedItems.map((i) => i.id)
    if (ids.length === 0) return
    try {
      const result = await cleanCategory(category.id, ids)
      clear(category.id)
      toast.success(`Liberado ${formatBytes(result.freedBytes)}`, {
        description: `${result.successCount} de ${ids.length} itens enviados para a Lixeira${result.failed.length ? ` · ${result.failed.length} falharam` : ''}`,
      })
    } catch (err) {
      toast.error('Falha ao limpar', {
        description: err instanceof Error ? err.message : String(err),
      })
    }
  }

  return (
    <div className="flex h-full flex-col">
      <header className="drag-region flex items-center justify-between px-8 pb-6 pt-16">
        <div className="no-drag flex items-center gap-4">
          <Button variant="ghost" size="icon" onClick={closeCategory} title="Voltar">
            <ArrowLeft className="h-4 w-4" />
          </Button>
          <div>
            <div className="flex items-center gap-2">
              <h1 className="text-xl font-semibold tracking-tight">{category.label}</h1>
              <SafetyBadge tier={category.tier} />
            </div>
            <p className="text-sm text-muted-foreground">{category.description}</p>
          </div>
        </div>
        <div className="no-drag">
          <Button
            variant="secondary"
            size="sm"
            onClick={() => runScan(category.id)}
            disabled={loading || cleaning}
          >
            {loading ? <Loader2 className="h-4 w-4 animate-spin" /> : <RefreshCw className="h-4 w-4" />}
            Reescanear
          </Button>
        </div>
      </header>

      <main className="scrollbar-thin flex-1 overflow-y-auto px-8">
        <div className="mx-auto max-w-4xl space-y-6 pb-4">
          <div className="flex items-start gap-3 rounded-lg border border-border/60 bg-muted/40 px-4 py-3 text-sm text-muted-foreground">
            <Info className="mt-0.5 h-4 w-4 shrink-0" />
            <p>{TIER_EXPLANATION[category.tier]}</p>
          </div>

          {scan && scan.errors.length > 0 && (
            <div className="flex items-start gap-3 rounded-lg border border-caution/40 bg-caution/10 px-4 py-3 text-sm">
              <AlertTriangle className="mt-0.5 h-4 w-4 shrink-0 text-caution" />
              <div className="min-w-0">
                <p className="font-medium">
                  O scan não conseguiu ler tudo — a lista abaixo pode estar incompleta.
                </p>
                <ul className="mt-1 space-y-0.5 text-xs text-muted-foreground">
                  {scan.errors.map((error) => (
                    <li key={error.path} className="break-words">
                      <span className="font-mono">{formatPath(error.path)}</span> · {error.message}
                    </li>
                  ))}
                </ul>
              </div>
            </div>
          )}

          {!scan ? (
            <EmptyState onScan={() => runScan(category.id)} loading={loading} />
          ) : scan.items.length === 0 ? (
            scan.errors.length === 0 && <NothingFound />
          ) : (
            <ItemTable
              scan={scan}
              selected={selected}
              onToggle={(id) => toggle(category.id, id)}
              onSetMany={(ids, value) => setMany(category.id, ids, value)}
            />
          )}
        </div>
      </main>

      {scan && cleanableItems.length > 0 && (
        <CleanupBar
          selectedCount={selectedItems.length}
          selectedBytes={selectedBytes}
          cleaning={cleaning}
          onClear={() => clear(category.id)}
          onPreview={() => setPreviewOpen(true)}
        />
      )}

      <PreviewDialog
        open={previewOpen}
        items={selectedItems}
        tier={category.tier}
        onCancel={() => setPreviewOpen(false)}
        onConfirm={handleClean}
      />
    </div>
  )
}

function EmptyState({ onScan, loading }: { onScan: () => void; loading: boolean }) {
  return (
    <div className="rounded-xl border border-dashed border-border/70 p-10 text-center">
      <p className="text-sm text-muted-foreground">Ainda não escaneado.</p>
      <Button className="mt-4" onClick={onScan} disabled={loading}>
        {loading ? (
          <>
            <Loader2 className="h-4 w-4 animate-spin" /> Escaneando
          </>
        ) : (
          'Escanear agora'
        )}
      </Button>
    </div>
  )
}

function NothingFound() {
  return (
    <div className="rounded-xl border border-dashed border-border/70 p-10 text-center">
      <p className="text-sm text-muted-foreground">Nada encontrado nesta categoria.</p>
    </div>
  )
}
