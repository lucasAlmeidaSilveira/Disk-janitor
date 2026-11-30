import { BrowserWindow, ipcMain, shell } from 'electron'
import { realpath } from 'node:fs/promises'
import { IpcChannel, PathRequest } from '@shared/ipc-contract'
import { assertAllowed } from '../domain/safety'
import { listChildren } from '../infra/children'

// Resolve symlinks first so a link inside $HOME can't be used to inspect a path outside the whitelist
const resolveAllowed = async (rawRequest: unknown): Promise<string> =>
  assertAllowed(await realpath(assertAllowed(PathRequest.parse(rawRequest).path)))

export function registerInspectHandlers(): void {
  ipcMain.handle(IpcChannel.ItemReveal, async (_event, rawRequest: unknown) => {
    shell.showItemInFolder(await resolveAllowed(rawRequest))
  })

  ipcMain.handle(IpcChannel.ItemQuickLook, async (event, rawRequest: unknown) => {
    BrowserWindow.fromWebContents(event.sender)?.previewFile(await resolveAllowed(rawRequest))
  })

  ipcMain.handle(IpcChannel.ItemChildren, async (_event, rawRequest: unknown) => {
    return listChildren(await resolveAllowed(rawRequest))
  })
}
