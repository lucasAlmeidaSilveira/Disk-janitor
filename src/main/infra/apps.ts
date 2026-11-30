import { readdir } from 'node:fs/promises'
import { basename, join } from 'node:path'
import type { ScanItem } from '@shared/ipc-contract'
import { measurePath } from './du'
import { readLastUsedDate } from './spotlight'

const APPS_DIR = '/Applications'
const UNUSED_THRESHOLD_DAYS = 180

async function listAppBundles(): Promise<string[]> {
  const entries = await readdir(APPS_DIR, { withFileTypes: true }).catch(() => [])
  return entries
    .filter((e) => e.isDirectory() && e.name.endsWith('.app'))
    .map((e) => join(APPS_DIR, e.name))
}

export async function scanUnusedApps(): Promise<ScanItem[]> {
  const bundles = await listAppBundles()
  const cutoff = Date.now() - UNUSED_THRESHOLD_DAYS * 86_400 * 1000

  const items: ScanItem[] = []
  await Promise.all(
    bundles.map(async (bundlePath) => {
      const [lastOpened, size] = await Promise.all([
        readLastUsedDate(bundlePath),
        measurePath(bundlePath),
      ])
      if (!size.exists || size.bytes === 0) return

      const isUnused = !lastOpened || lastOpened.getTime() < cutoff
      if (!isUnused) return

      items.push({
        id: `app:${basename(bundlePath, '.app')}`,
        label: basename(bundlePath, '.app'),
        path: bundlePath,
        kind: 'file',
        bytes: size.bytes,
        cleanable: true,
        ...(lastOpened
          ? { lastUsed: lastOpened.toISOString() }
          : { note: 'Nunca aberto (segundo Spotlight)' }),
      })
    })
  )

  items.sort((a, b) => b.bytes - a.bytes)
  return items
}
