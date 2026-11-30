import { app } from 'electron'
import { readdir, stat } from 'node:fs/promises'
import { join } from 'node:path'
import type { ChildEntry } from '@shared/ipc-contract'
import { expandPath } from '../domain/safety'
import { measurePath } from './du'

const APP_SUPPORT_DIR = '~/Library/Application Support'

// Only Chromium creates folders with these names, so one of them marks an Electron data folder
const CHROMIUM_MARKERS = [
  'Code Cache',
  'GPUCache',
  'DawnCache',
  'DawnGraphiteCache',
  'DawnWebGPUCache',
] as const

const ELECTRON_CACHE_SUBDIRS = [
  'Cache',
  ...CHROMIUM_MARKERS,
  'GrShaderCache',
  'ShaderCache',
  'Service Worker/CacheStorage',
  'Service Worker/ScriptCache',
] as const

export type AppCacheTarget = {
  id: string
  label: string
  base: string
  note?: string
}

export type ElectronApp = { name: string; base: string }

export const cacheSubpaths = (base: string): string[] =>
  ELECTRON_CACHE_SUBDIRS.map((sub) => join(expandPath(base), sub))

const isDirectory = (path: string): Promise<boolean> =>
  stat(path).then(
    (stats) => stats.isDirectory(),
    () => false
  )

// "Cache" is a generic name: only treat it as regenerable when it has Chromium's disk-cache layout
const isChromiumDiskCache = async (cache: string): Promise<boolean> =>
  (await isDirectory(join(cache, 'Cache_Data'))) ||
  stat(join(cache, 'index')).then(
    () => true,
    () => false
  )

export async function measureAppCache(base: string): Promise<ChildEntry[]> {
  const sizes = await Promise.all(
    cacheSubpaths(base).map(async (path, index) =>
      ELECTRON_CACHE_SUBDIRS[index] === 'Cache' && !(await isChromiumDiskCache(path))
        ? null
        : measurePath(path)
    )
  )
  return sizes.flatMap((size, index) =>
    size?.exists && size.bytes > 0
      ? [{ name: ELECTRON_CACHE_SUBDIRS[index]!, path: size.path, bytes: size.bytes, isDirectory: true }]
      : []
  )
}

export async function discoverElectronApps(): Promise<ElectronApp[]> {
  const root = expandPath(APP_SUPPORT_DIR)
  const ownData = app.getPath('userData')
  const entries = await readdir(root, { withFileTypes: true }).catch(() => [])

  const apps = await Promise.all(
    entries
      .filter((entry) => entry.isDirectory())
      .map(async (entry): Promise<ElectronApp[]> => {
        const base = join(root, entry.name)
        if (base.toLowerCase() === ownData.toLowerCase()) return []
        const markers = await Promise.all(CHROMIUM_MARKERS.map((marker) => isDirectory(join(base, marker))))
        return markers.some(Boolean) ? [{ name: entry.name, base }] : []
      })
  )
  return apps.flat()
}
