import { app } from 'electron'
import { readdir, stat } from 'node:fs/promises'
import { basename, join, relative } from 'node:path'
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

const PARTITIONS_DIR = 'Partitions'
const GENERIC_CACHE_DIR = 'Cache'

const ELECTRON_CACHE_SUBDIRS = [
  GENERIC_CACHE_DIR,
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

type CacheCandidate = { name: string; path: string }

// Each persistent session partition is a Chromium profile of its own; Notion keeps all its caches in one
const profileRoots = async (root: string): Promise<string[]> => {
  const partitions = await readdir(join(root, PARTITIONS_DIR), { withFileTypes: true }).catch(() => [])
  return [
    root,
    ...partitions
      .filter((entry) => entry.isDirectory())
      .map((entry) => join(root, PARTITIONS_DIR, entry.name)),
  ]
}

const cacheCandidates = async (base: string): Promise<CacheCandidate[]> => {
  const root = expandPath(base)
  return (await profileRoots(root)).flatMap((profile) =>
    ELECTRON_CACHE_SUBDIRS.map((sub) => ({
      name: join(relative(root, profile), sub),
      path: join(profile, sub),
    }))
  )
}

export const cacheSubpaths = async (base: string): Promise<string[]> =>
  (await cacheCandidates(base)).map(({ path }) => path)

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
  const candidates = await cacheCandidates(base)
  const sizes = await Promise.all(
    candidates.map(async ({ path }) =>
      basename(path) === GENERIC_CACHE_DIR && !(await isChromiumDiskCache(path))
        ? null
        : measurePath(path)
    )
  )
  return sizes.flatMap((size, index) =>
    size?.exists && size.bytes > 0
      ? [{ name: candidates[index]!.name, path: size.path, bytes: size.bytes, isDirectory: true }]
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
