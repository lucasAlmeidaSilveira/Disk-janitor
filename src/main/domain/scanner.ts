import type { ScanResult } from '@shared/ipc-contract'
import { findCategory } from './categories'

export async function scanCategory(categoryId: string): Promise<ScanResult> {
  const category = findCategory(categoryId)
  if (!category) throw new Error(`unknown category: ${categoryId}`)

  const { items, errors, hiddenCount = 0 } = await category.scan()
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
