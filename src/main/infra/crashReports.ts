import { lstat, readdir } from 'node:fs/promises'
import { dirname, join, relative } from 'node:path'
import type { ChildEntry } from '@shared/ipc-contract'
import { expandPath } from '../domain/safety'
import { measurePath } from './du'

const APP_SUPPORT_DIR = '~/Library/Application Support'
const CACHES_DIR = '~/Library/Caches'
const CRASHPAD_DIR = 'Crashpad'
const REPORT_SUBDIRS = ['pending', 'completed', 'new'] as const

export type CrashStore = {
  app: string
  path: string
  reportCount: number
  targets: ChildEntry[]
}

const subdirectories = async (directory: string): Promise<string[]> => {
  const entries = await readdir(directory, { withFileTypes: true }).catch(() => [])
  return entries.filter((entry) => entry.isDirectory()).map((entry) => join(directory, entry.name))
}

// Apps keep it at <App>/Crashpad; vendor folders nest one level deeper (Google/Chrome/Crashpad)
const crashpadCandidates = async (root: string, nested: boolean): Promise<string[]> => {
  const apps = await subdirectories(root)
  const owners = nested ? [...apps, ...(await Promise.all(apps.map(subdirectories))).flat()] : apps
  return owners.map((owner) => join(owner, CRASHPAD_DIR))
}

const readStore = async (root: string, path: string): Promise<CrashStore | null> => {
  const info = await lstat(path).catch(() => null)
  if (!info?.isDirectory()) return null

  let reportCount = 0
  const targets: ChildEntry[] = []
  await Promise.all(
    REPORT_SUBDIRS.map(async (name) => {
      const directory = join(path, name)
      const reports = await readdir(directory).catch(() => [])
      if (reports.length === 0) return
      const size = await measurePath(directory)
      reportCount += reports.length
      targets.push({ name, path: directory, bytes: size.bytes, isDirectory: true })
    })
  )
  if (targets.length === 0) return null
  targets.sort((a, b) => b.bytes - a.bytes)
  return { app: relative(root, dirname(path)), path, reportCount, targets }
}

export async function scanCrashStores(): Promise<CrashStore[]> {
  const roots = [
    { root: expandPath(APP_SUPPORT_DIR), nested: true },
    { root: expandPath(CACHES_DIR), nested: false },
  ]
  const stores = await Promise.all(
    roots.map(async ({ root, nested }) => {
      const candidates = await crashpadCandidates(root, nested)
      return Promise.all(candidates.map((path) => readStore(root, path)))
    })
  )
  return stores.flat().filter((store) => store !== null)
}
