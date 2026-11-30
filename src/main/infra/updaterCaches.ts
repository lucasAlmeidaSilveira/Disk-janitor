import { readdir } from 'node:fs/promises'
import { join } from 'node:path'
import { expandPath } from '../domain/safety'

const CACHES_DIR = '~/Library/Caches'

// Squirrel.Mac (*.ShipIt) and electron-updater (*-updater) keep downloaded installers here
const UPDATER_SUFFIX = /(\.ShipIt|-updater)$/

export type UpdaterCache = { app: string; path: string }

export async function listUpdaterCaches(): Promise<UpdaterCache[]> {
  const root = expandPath(CACHES_DIR)
  const entries = await readdir(root, { withFileTypes: true }).catch(() => [])
  return entries
    .filter((entry) => entry.isDirectory() && UPDATER_SUFFIX.test(entry.name))
    .map((entry) => ({ app: entry.name.replace(UPDATER_SUFFIX, ''), path: join(root, entry.name) }))
}
