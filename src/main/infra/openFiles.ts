import { homedir } from 'node:os'
import { basename } from 'node:path'
import { tryRun } from './shell'

type OpenFile = { path: string; app: string }

export type OpenFileLookup = (roots: readonly string[]) => string | undefined

const CACHE_TTL_MS = 5_000
const WATCHED_ROOTS = [homedir(), '/Applications', '/opt/homebrew'].map((root) => root + '/')
const PROCESS_LINE = /^\s*(\d+)\s+(\d+)\s+(.+)$/
const APP_BUNDLE = /\/([^/]+)\.app\//

const appName = (executable: string): string =>
  executable.match(APP_BUNDLE)?.[1] ?? basename(executable)

// Our own process tree is left out: the du/mdfind children of a running scan would show up as owners
async function readForeignProcesses(): Promise<Map<string, string>> {
  const result = await tryRun('ps', ['-axo', 'pid=,ppid=,comm='])
  const own = String(process.pid)
  const apps = new Map<string, string>()
  for (const line of result?.stdout.split('\n') ?? []) {
    const match = line.match(PROCESS_LINE)
    if (!match) continue
    const [, pid, parentPid, executable] = match
    if (pid === own || parentPid === own) continue
    apps.set(pid!, appName(executable!))
  }
  return apps
}

async function readOpenFiles(): Promise<OpenFile[]> {
  const [processes, listing] = await Promise.all([
    readForeignProcesses(),
    // -n -P -l skip host, port and user lookups, which otherwise take several seconds
    tryRun('lsof', ['-w', '-n', '-P', '-l', '-F', 'pn'], {
      timeoutMs: 15_000,
      maxBufferBytes: 64 * 1024 * 1024,
    }),
  ])

  const files: OpenFile[] = []
  let app: string | undefined
  for (const line of listing?.stdout.split('\n') ?? []) {
    if (line.startsWith('p')) {
      app = processes.get(line.slice(1))
      continue
    }
    if (!app || !line.startsWith('n/')) continue
    const path = line.slice(1)
    if (WATCHED_ROOTS.some((root) => path.startsWith(root))) files.push({ path, app })
  }
  return files
}

let cached: { at: number; files: Promise<OpenFile[]> } | null = null

export async function findOpenFileOwners(): Promise<OpenFileLookup> {
  if (!cached || Date.now() - cached.at > CACHE_TTL_MS) {
    cached = { at: Date.now(), files: readOpenFiles() }
  }
  const files = await cached.files
  return (roots) =>
    files.find(({ path }) => roots.some((root) => path === root || path.startsWith(root + '/')))?.app
}
