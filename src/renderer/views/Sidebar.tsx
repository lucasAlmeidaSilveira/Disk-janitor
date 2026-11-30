import { Clock, Loader2, Sparkles } from 'lucide-react'
import { useEffect, useState, type KeyboardEvent } from 'react'
import { Button } from '@renderer/components/ui/button'
import { CategoryRow } from '@renderer/components/CategoryRow'
import { DiskBar } from '@renderer/components/DiskGauge'
import { Logo } from '@renderer/components/Logo'
import { useSelectedBytes } from '@renderer/hooks/useSelectedBytes'
import { formatBytes } from '@renderer/lib/format'
import { cn } from '@renderer/lib/utils'
import { useScanStore } from '@renderer/store/scan.store'
import { useSelectionStore } from '@renderer/store/selection.store'

const moveBetweenRows = (event: KeyboardEvent<HTMLElement>) => {
  if (event.key !== 'ArrowDown' && event.key !== 'ArrowUp') return
  const rows = [...event.currentTarget.querySelectorAll('button')]
  const current = rows.indexOf(document.activeElement as HTMLButtonElement)
  const next = rows[current + (event.key === 'ArrowDown' ? 1 : -1)]
  if (!next) return
  event.preventDefault()
  next.focus()
  next.click()
}

export function Sidebar() {
  const disk = useScanStore((s) => s.disk)
  const categories = useScanStore((s) => s.categories)
  const scans = useScanStore((s) => s.scans)
  const loadingIds = useScanStore((s) => s.loadingCategoryIds)
  const activeCategoryId = useScanStore((s) => s.activeCategoryId)
  const runAllScans = useScanStore((s) => s.runAllScans)
  const openCategory = useScanStore((s) => s.openCategory)
  const closeCategory = useScanStore((s) => s.closeCategory)
  const toggleHistory = useScanStore((s) => s.toggleHistory)

  const selection = useSelectionStore((s) => s.selection)
  const selectedBytes = useSelectedBytes()

  const anyLoading = loadingIds.size > 0

  // Heaviest categories first, but only reorder once scans settle so rows don't jump mid-scan
  const [orderedIds, setOrderedIds] = useState<string[]>([])
  useEffect(() => {
    if (anyLoading) return
    const bytesOf = (id: string) => scans[id]?.totalBytes ?? -1
    setOrderedIds(
      [...categories].sort((a, b) => bytesOf(b.id) - bytesOf(a.id)).map((category) => category.id)
    )
  }, [anyLoading, categories, scans])

  const orderedCategories =
    orderedIds.length === categories.length
      ? orderedIds.map((id) => categories.find((category) => category.id === id)!)
      : categories

  const maxBytes = Math.max(0, ...categories.map((category) => scans[category.id]?.totalBytes ?? 0))
  const overviewActive = activeCategoryId === null

  return (
    <aside className="flex h-full w-80 shrink-0 flex-col border-r border-border/60 bg-card/40">
      <div className="drag-region flex h-[52px] shrink-0 items-center gap-2 pl-[88px]">
        <Logo className="h-5 w-5 shrink-0" />
        <span className="text-[13px] font-semibold tracking-tight">Disk Janitor</span>
      </div>

      <div className="px-3 pb-3">
        <button
          type="button"
          onClick={closeCategory}
          aria-current={overviewActive ? 'page' : undefined}
          className={cn(
            'w-full rounded-md px-2.5 py-2.5 text-left transition-colors focus-visible:outline-none focus-visible:ring-2 focus-visible:ring-ring',
            overviewActive ? 'bg-accent' : 'hover:bg-accent/50'
          )}
        >
          <div className="flex items-baseline justify-between gap-3">
            <span className="text-[13px] font-medium">Visão geral</span>
            <span className="text-xs text-muted-foreground">
              <span className="font-mono text-sm font-semibold tabular-nums text-foreground">
                {disk ? formatBytes(disk.freeBytes) : '—'}
              </span>{' '}
              livres
            </span>
          </div>
          <DiskBar disk={disk} selectedBytes={selectedBytes} className="mt-2.5 h-1.5" />
          {selectedBytes > 0 && (
            <p className="mt-2 text-xs text-safe">
              <span className="font-mono tabular-nums">+{formatBytes(selectedBytes)}</span> ao limpar
              a seleção
            </p>
          )}
        </button>
      </div>

      <nav
        aria-label="Categorias"
        onKeyDown={moveBetweenRows}
        className="scrollbar-thin flex-1 space-y-0.5 overflow-y-auto border-t border-border/60 px-3 py-3"
      >
        {orderedCategories.map((category) => {
          const scan = scans[category.id]
          const selectedIds = selection[category.id]
          const selectedCount = selectedIds
            ? (scan?.items ?? []).filter((item) => item.cleanable && selectedIds.has(item.id)).length
            : 0

          return (
            <CategoryRow
              key={category.id}
              category={category}
              scan={scan}
              loading={loadingIds.has(category.id)}
              active={category.id === activeCategoryId}
              maxBytes={maxBytes}
              selectedCount={selectedCount}
              onOpen={() => openCategory(category.id)}
            />
          )
        })}
      </nav>

      <div className="flex items-center gap-2 border-t border-border/60 p-3">
        <Button
          variant="secondary"
          size="sm"
          className="flex-1"
          onClick={runAllScans}
          disabled={anyLoading}
        >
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
        <Button
          variant="ghost"
          size="icon"
          className="h-8 w-8 shrink-0"
          onClick={toggleHistory}
          title="Histórico de limpezas"
          aria-label="Histórico de limpezas"
        >
          <Clock className="h-4 w-4" />
        </Button>
      </div>
    </aside>
  )
}
