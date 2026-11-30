import { Clock, RefreshCw, Sparkles } from 'lucide-react'
import { useEffect, useMemo, useState } from 'react'
import { Button } from '@renderer/components/ui/button'
import { CategoryCard } from '@renderer/components/CategoryCard'
import { DiskGauge } from '@renderer/components/DiskGauge'
import { Logo } from '@renderer/components/Logo'
import { PotentialBar } from '@renderer/components/PotentialBar'
import { useScanStore } from '@renderer/store/scan.store'
import { useSelectionStore } from '@renderer/store/selection.store'

export function Dashboard() {
  const disk = useScanStore((s) => s.disk)
  const diskLoading = useScanStore((s) => s.diskLoading)
  const categories = useScanStore((s) => s.categories)
  const scans = useScanStore((s) => s.scans)
  const loadingIds = useScanStore((s) => s.loadingCategoryIds)
  const refreshDisk = useScanStore((s) => s.refreshDisk)
  const runScan = useScanStore((s) => s.runScan)
  const runAllScans = useScanStore((s) => s.runAllScans)
  const openCategory = useScanStore((s) => s.openCategory)
  const toggleHistory = useScanStore((s) => s.toggleHistory)

  const selection = useSelectionStore((s) => s.selection)

  const anyLoading = loadingIds.size > 0

  const selectedBytes = useMemo(() => {
    let sum = 0
    for (const [categoryId, ids] of Object.entries(selection)) {
      for (const item of scans[categoryId]?.items ?? []) {
        if (item.cleanable && ids.has(item.id)) sum += item.bytes
      }
    }
    return sum
  }, [selection, scans])

  // Heaviest categories first, but only reorder once scans settle so cards don't jump mid-scan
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

  return (
    <div className="flex h-full flex-col">
      <header className="drag-region flex items-center justify-between px-8 pb-4 pt-16">
        <div className="flex items-center gap-3 pl-16">
          <Logo className="h-10 w-10 shrink-0" />
          <div>
            <h1 className="text-xl font-semibold tracking-tight">Disk Janitor</h1>
            <p className="text-sm text-muted-foreground">
              Diagnóstico e limpeza do disco, por categorias.
            </p>
          </div>
        </div>
        <div className="no-drag flex items-center gap-2">
          <Button variant="ghost" size="sm" onClick={toggleHistory}>
            <Clock className="h-4 w-4" />
            Histórico
          </Button>
          <Button variant="ghost" size="sm" onClick={refreshDisk} disabled={diskLoading}>
            <RefreshCw className={diskLoading ? 'h-4 w-4 animate-spin' : 'h-4 w-4'} />
            Atualizar disco
          </Button>
          <Button size="sm" onClick={runAllScans} disabled={anyLoading}>
            <Sparkles className="h-4 w-4" />
            Escanear tudo
          </Button>
        </div>
      </header>

      <main className="scrollbar-thin flex-1 overflow-y-auto px-8 pb-10">
        <div className="mx-auto max-w-5xl space-y-8">
          <DiskGauge disk={disk} loading={diskLoading} selectedBytes={selectedBytes} />

          <PotentialBar categories={categories} scans={scans} />

          <div className="grid grid-cols-1 gap-4 md:grid-cols-2">
            {orderedCategories.map((category) => (
              <CategoryCard
                key={category.id}
                category={category}
                scan={scans[category.id]}
                loading={loadingIds.has(category.id)}
                onScan={() => runScan(category.id)}
                onOpen={() => openCategory(category.id)}
              />
            ))}
          </div>
        </div>
      </main>
    </div>
  )
}
