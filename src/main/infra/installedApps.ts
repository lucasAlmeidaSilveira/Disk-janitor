import { readdir } from 'node:fs/promises'
import { homedir } from 'node:os'
import { basename, join } from 'node:path'
import { plistString, readPlistAsXml } from './plist'
import { tryRun } from './shell'

export type InstalledApp = {
  path: string
  bundleId: string | null
  names: string[]
}

const APP_DIRS = [
  '/Applications',
  join(homedir(), 'Applications'),
  '/System/Applications',
  '/System/Library/CoreServices',
] as const

const MAX_DEPTH = 2

// Apps in the Trash, on external volumes or inside Time Machine backups are not "installed"
const NON_INSTALLED_SEGMENTS = ['/.Trash/', '/Volumes/', '/Backups.backupdb/']

async function listAppsIn(dir: string, depth: number): Promise<string[]> {
  const entries = await readdir(dir, { withFileTypes: true }).catch(() => [])
  const found: string[] = []
  for (const entry of entries) {
    if (!entry.isDirectory()) continue
    const full = join(dir, entry.name)
    if (entry.name.endsWith('.app')) {
      found.push(full)
    } else if (depth > 1) {
      found.push(...(await listAppsIn(full, depth - 1)))
    }
  }
  return found
}

async function listAppsViaSpotlight(): Promise<string[]> {
  const result = await tryRun(
    'mdfind',
    ["kMDItemContentType == 'com.apple.application-bundle'"],
    { timeoutMs: 30_000 }
  )
  const paths = result?.stdout.split('\n').filter((line) => line.endsWith('.app')) ?? []
  // Without Spotlight the installed list is incomplete and everything would look orphaned
  if (paths.length === 0) {
    throw new Error('Spotlight indisponível — não dá pra listar os apps instalados com segurança')
  }
  return paths
}

async function readApp(appPath: string): Promise<InstalledApp> {
  const baseName = basename(appPath, '.app')
  const xml = await readPlistAsXml(join(appPath, 'Contents', 'Info.plist'))
  if (!xml) return { path: appPath, bundleId: null, names: [baseName] }

  const names = new Set([baseName])
  for (const key of ['CFBundleName', 'CFBundleDisplayName']) {
    const value = plistString(xml, key)
    if (value) names.add(value)
  }
  return {
    path: appPath,
    bundleId: plistString(xml, 'CFBundleIdentifier'),
    names: [...names],
  }
}

export async function listInstalledApps(): Promise<InstalledApp[]> {
  const [viaSpotlight, ...viaDirs] = await Promise.all([
    listAppsViaSpotlight(),
    ...APP_DIRS.map((dir) => listAppsIn(dir, MAX_DEPTH)),
  ])

  const paths = new Set(
    [...viaSpotlight, ...viaDirs.flat()].filter(
      (path) => !NON_INSTALLED_SEGMENTS.some((segment) => path.includes(segment))
    )
  )

  return Promise.all([...paths].map(readApp))
}
