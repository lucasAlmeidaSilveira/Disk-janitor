import type { ScanItem, ScanResult } from '@shared/ipc-contract'
import { findOpenFileOwners } from '../infra/openFiles'
import { findCategory } from './categories'

export async function scanCategory(categoryId: string): Promise<ScanResult> {
  const category = findCategory(categoryId)
  if (!category) throw new Error(`unknown category: ${categoryId}`)

  const [{ items: scanned, errors, hiddenCount = 0 }, ownerOf] = await Promise.all([
    category.scan(),
    findOpenFileOwners(),
  ])

  const items = scanned.map((item): ScanItem => {
    if (item.kind === 'command') return item
    const runningApp = ownerOf(item.targets?.map((target) => target.path) ?? [item.path])
    return runningApp ? { ...item, runningApp } : item
  })
  const totalBytes = items.reduce((sum, item) => (item.cleanable ? sum + item.bytes : sum), 0)

  return {
    categoryId,
    scannedAt: new Date().toISOString(),
    totalBytes,
    items,
    hiddenCount,
    errors,
  }
}
