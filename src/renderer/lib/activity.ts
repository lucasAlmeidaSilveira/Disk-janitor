import type { ScanItem } from '@shared/ipc-contract'

const RECENT_DAYS = 7

export function lastActivity(item: ScanItem): number | null {
  const times = [item.lastUsed, item.lastModified]
    .filter((iso): iso is string => Boolean(iso))
    .map((iso) => new Date(iso).getTime())
  return times.length > 0 ? Math.max(...times) : null
}

export function isRecentlyActive(item: ScanItem): boolean {
  const time = lastActivity(item)
  return time !== null && Date.now() - time < RECENT_DAYS * 86_400_000
}
