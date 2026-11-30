import { useMemo } from 'react'
import { useScanStore } from '@renderer/store/scan.store'
import { useSelectionStore } from '@renderer/store/selection.store'

export function useSelectedBytes(): number {
  const selection = useSelectionStore((s) => s.selection)
  const scans = useScanStore((s) => s.scans)

  return useMemo(() => {
    let sum = 0
    for (const [categoryId, ids] of Object.entries(selection)) {
      for (const item of scans[categoryId]?.items ?? []) {
        if (item.cleanable && ids.has(item.id)) sum += item.bytes
      }
    }
    return sum
  }, [selection, scans])
}
