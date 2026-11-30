import { cn } from '@renderer/lib/utils'

type SizeBarProps = {
  bytes: number
  maxBytes: number
  muted?: boolean
}

export function SizeBar({ bytes, maxBytes, muted = false }: SizeBarProps) {
  const pct = maxBytes > 0 ? Math.max(2, (bytes / maxBytes) * 100) : 0

  return (
    <div className="h-1 w-full overflow-hidden rounded-full bg-secondary/60">
      <div
        className={cn('h-full rounded-full', muted ? 'bg-muted-foreground/40' : 'bg-primary/70')}
        style={{ width: `${pct}%` }}
      />
    </div>
  )
}
