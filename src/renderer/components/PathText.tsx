import { formatPath } from '@renderer/lib/format'
import { cn } from '@renderer/lib/utils'

type PathTextProps = {
  path: string
  hideName?: boolean
  className?: string
}

export function PathText({ path, hideName = false, className }: PathTextProps) {
  const pretty = formatPath(path)
  const cut = pretty.lastIndexOf('/')
  const directory = cut > 0 ? pretty.slice(0, cut) : pretty
  const name = cut > 0 ? pretty.slice(cut) : ''

  return (
    <span
      title={pretty}
      className={cn('flex min-w-0 font-mono text-xs text-muted-foreground', className)}
    >
      <span className="truncate">{directory}</span>
      {!hideName && name && <span className="max-w-[60%] shrink-0 truncate">{name}</span>}
    </span>
  )
}
