import { AlertTriangle } from 'lucide-react'
import type { SafetyTier, ScanItem } from '@shared/ipc-contract'
import {
  Dialog,
  DialogContent,
  DialogDescription,
  DialogFooter,
  DialogHeader,
  DialogTitle,
} from './ui/dialog'
import { Button } from './ui/button'
import { PathText } from './PathText'
import { UsageBadge } from './UsageBadge'
import { isRecentlyActive } from '@renderer/lib/activity'
import { formatBytes } from '@renderer/lib/format'
import { cn } from '@renderer/lib/utils'

type PreviewDialogProps = {
  open: boolean
  items: ScanItem[]
  tier: SafetyTier
  onCancel: () => void
  onConfirm: () => void
}

const REVIEW_WARNING = 'Envolve arquivos pessoais ou apps. Confira cada linha antes de confirmar.'

const MAX_TARGET_NAMES = 4

const describeTargets = (item: ScanItem): string | null => {
  if (!item.targets) return null
  const names = item.targets.slice(0, MAX_TARGET_NAMES).map((target) => target.name)
  const rest = item.targets.length - names.length
  return `Remove só: ${names.join(', ')}${rest > 0 ? ` e mais ${rest}` : ''}`
}

export function PreviewDialog({ open, items, tier, onCancel, onConfirm }: PreviewDialogProps) {
  const total = items.reduce((sum, item) => sum + item.bytes, 0)
  const runningApps = [...new Set(items.flatMap((item) => item.runningApp ?? []))]
  const recentCount = items.filter((item) => !item.runningApp && isRecentlyActive(item)).length
  const tierWarning = tier === 'review' ? REVIEW_WARNING : null
  const countLabel = `${items.length} ${items.length === 1 ? 'item' : 'itens'}`

  return (
    <Dialog open={open} onOpenChange={(next) => !next && onCancel()}>
      <DialogContent className="max-w-2xl">
        <DialogHeader>
          <DialogTitle>Confirmar limpeza</DialogTitle>
          <DialogDescription>
            Os itens abaixo serão enviados para a Lixeira. Você pode restaurar de lá enquanto ela
            não for esvaziada.
          </DialogDescription>
        </DialogHeader>

        {(tierWarning || recentCount > 0 || runningApps.length > 0) && (
          <div
            className={cn(
              'flex items-start gap-3 rounded-md border px-4 py-3 text-sm',
              tier === 'review'
                ? 'border-review/40 bg-review/10'
                : 'border-caution/40 bg-caution/10'
            )}
          >
            <AlertTriangle
              className={cn(
                'mt-0.5 h-4 w-4 shrink-0',
                tier === 'review' ? 'text-review' : 'text-caution'
              )}
            />
            <div className="space-y-1">
              {tierWarning && <p>{tierWarning}</p>}
              {runningApps.length > 0 && (
                <p>
                  {runningApps.length === 1 ? 'App aberto' : 'Apps abertos'} usando estes itens:{' '}
                  <span className="font-medium">{runningApps.join(', ')}</span>. Feche antes de
                  confirmar — com o app aberto ele pode falhar ou recriar os arquivos na hora.
                </p>
              )}
              {recentCount > 0 && (
                <p>
                  {recentCount === 1
                    ? '1 item foi usado ou modificado'
                    : `${recentCount} itens foram usados ou modificados`}{' '}
                  nos últimos 7 dias — pode ainda estar em uso.
                </p>
              )}
            </div>
          </div>
        )}

        <div className="scrollbar-thin max-h-[45vh] overflow-y-auto rounded-md border border-border/60 bg-muted/30">
          <ul className="divide-y divide-border/50 text-sm">
            {items.map((item) => {
              const targets = describeTargets(item)
              return (
                <li key={item.id} className="flex items-start justify-between gap-4 px-4 py-2.5">
                  <div className="min-w-0 flex-1">
                    <div className="flex items-center gap-2">
                      <p className="truncate font-medium" title={item.label}>
                        {item.label}
                      </p>
                      <UsageBadge item={item} />
                    </div>
                    {item.note && <p className="text-xs text-muted-foreground">{item.note}</p>}
                    {item.kind === 'command' ? (
                      <code className="block truncate font-mono text-xs text-muted-foreground">
                        $ {item.path}
                      </code>
                    ) : (
                      <PathText path={item.path} />
                    )}
                    {targets && <p className="mt-0.5 text-xs text-foreground/80">{targets}</p>}
                  </div>
                  <span className="shrink-0 font-mono text-sm tabular-nums">
                    {formatBytes(item.bytes)}
                  </span>
                </li>
              )
            })}
          </ul>
        </div>

        <div className="flex items-center justify-between rounded-md bg-muted/40 px-4 py-2 text-sm">
          <span className="text-muted-foreground">Total · {countLabel}</span>
          <span className="font-mono text-base font-semibold tabular-nums">{formatBytes(total)}</span>
        </div>

        <DialogFooter>
          <Button variant="ghost" onClick={onCancel}>
            Cancelar
          </Button>
          <Button onClick={onConfirm}>Enviar {countLabel} para a Lixeira</Button>
        </DialogFooter>
      </DialogContent>
    </Dialog>
  )
}
