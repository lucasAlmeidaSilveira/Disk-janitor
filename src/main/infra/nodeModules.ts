import { readdir, stat } from 'node:fs/promises'
import { homedir } from 'node:os'
import { join, relative } from 'node:path'
import type { ScanItem } from '@shared/ipc-contract'
import { measurePath } from './du'
import { run } from './shell'

const NODE_MODULES = 'node_modules'
const STALE_AFTER_DAYS = 14
const MAX_DEPTH = 6

// No projects live here, and walking them is slow and triggers macOS permission prompts
const SKIPPED_HOME_DIRS = new Set(['Library', 'Applications', 'Pictures', 'Music', 'Movies', 'Public'])

// Dirent.isDirectory() is false for symlinks, so a node_modules linked from another project is left alone
const findProjects = async (directory: string, depth: number): Promise<string[]> => {
  const entries = await readdir(directory, { withFileTypes: true }).catch(() => [])
  const directories = entries.filter((entry) => entry.isDirectory())
  const own = directories.some((entry) => entry.name === NODE_MODULES) ? [directory] : []
  if (depth === MAX_DEPTH) return own

  const nested = await Promise.all(
    directories
      .filter((entry) => entry.name !== NODE_MODULES && !entry.name.startsWith('.'))
      .filter((entry) => depth > 0 || !SKIPPED_HOME_DIRS.has(entry.name))
      .map((entry) => findProjects(join(directory, entry.name), depth + 1))
  )
  return [...own, ...nested.flat()]
}

// git exits with this when there is no repository or no commit to read
const GIT_FATAL_EXIT = 128

// Only git's own "nothing here" answer becomes null: a timeout or crash must not make a project look idle
const git = async (project: string, args: readonly string[]): Promise<string | null> => {
  try {
    const { stdout } = await run('git', ['-C', project, ...args], { timeoutMs: 5_000 })
    return stdout.trim() || null
  } catch (err) {
    if ((err as { code?: unknown }).code === GIT_FATAL_EXIT) return null
    throw err
  }
}

const lastCommitDate = async (project: string): Promise<Date | null> => {
  const output = await git(project, ['log', '-1', '--no-show-signature', '--format=%cI'])
  const date = output ? new Date(output) : null
  return date && !Number.isNaN(date.getTime()) ? date : null
}

const readStaleProject = async (
  home: string,
  project: string,
  cutoff: number
): Promise<ScanItem | null> => {
  const modules = join(project, NODE_MODULES)
  const repository = await git(project, ['rev-parse', '--show-toplevel'])
  const [commit, installed] = await Promise.all([
    repository ? lastCommitDate(project) : null,
    stat(modules),
  ])
  // the folder's own mtime moves on every install, which covers projects that are not committed often
  const activity = commit && commit > installed.mtime ? commit : installed.mtime
  if (activity.getTime() > cutoff) return null

  const size = await measurePath(modules)
  if (size.bytes === 0) return null

  return {
    id: `nm:${modules}`,
    label: relative(home, project) || '~',
    path: modules,
    kind: 'directory',
    bytes: size.bytes,
    lastModified: activity.toISOString(),
    // workspace packages of a monorepo are listed together with the repository that holds them
    ...(repository ? { group: repository } : {}),
    cleanable: true,
  }
}

export async function scanStaleNodeModules(): Promise<ScanItem[]> {
  const home = homedir()
  const cutoff = Date.now() - STALE_AFTER_DAYS * 86_400 * 1000

  const items = await Promise.all(
    (await findProjects(home, 0)).map((project) =>
      // activity unknown (git failed): the project is not offered for cleanup
      readStaleProject(home, project, cutoff).catch(() => null)
    )
  )
  return items.filter((item) => item !== null).sort((a, b) => b.bytes - a.bytes)
}
