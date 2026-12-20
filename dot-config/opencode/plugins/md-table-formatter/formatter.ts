export type ColumnAlignment = "left" | "center" | "right"

interface Alignment {
  readonly direction: ColumnAlignment
  readonly leftMarker: boolean
  readonly rightMarker: boolean
}

export interface TableFormatterOptions {
  readonly maxRows?: number
  readonly maxColumns?: number
  readonly maxCellLength?: number
}

interface ParsedRow {
  readonly indent: string
  readonly cells: string[]
}

interface TableBlock {
  readonly rows: ParsedRow[]
  readonly end: number
}

const DEFAULT_OPTIONS: Required<TableFormatterOptions> = {
  maxRows: 500,
  maxColumns: 80,
  maxCellLength: 20_000,
}

const widthCache = new Map<string, number>()
const MAX_WIDTH_CACHE_ENTRIES = 4096
const MARK_PATTERN = /\p{Mark}/u

/**
 * Formats Markdown pipe tables without changing non-table content.
 *
 * ```ts
 * formatMarkdownTables("| Name |\n| --- |\n| Ada |")
 * ```
 */
export function formatMarkdownTables(text: string, options: TableFormatterOptions = {}): string {
  if (!text || !text.includes("|")) return text

  const limits = { ...DEFAULT_OPTIONS, ...options }
  const lineEnding = text.includes("\r\n") ? "\r\n" : "\n"
  const lines = text.split(/\r?\n/)
  const result: string[] = []
  let fence: Fence | undefined

  for (let index = 0; index < lines.length;) {
    const currentLine = lines[index]
    const nextFence = updateFence(fence, currentLine)

    if (fence || nextFence !== fence || isFenceLine(currentLine)) {
      result.push(currentLine)
      fence = nextFence
      index++
      continue
    }

    const block = collectTableBlock(lines, index, limits)
    if (!block || !isValidTable(block.rows, limits)) {
      result.push(currentLine)
      index++
      continue
    }

    result.push(...renderTable(block.rows))
    index = block.end
  }

  return result.join(lineEnding)
}

interface Fence {
  readonly marker: "`" | "~"
  readonly length: number
}

function isFenceLine(line: string): boolean {
  return /^\s*(`{3,}|~{3,})/.test(line)
}

function updateFence(fence: Fence | undefined, line: string): Fence | undefined {
  const match = line.match(/^\s*(`{3,}|~{3,})/)
  if (!match) return fence

  const marker = match[1][0] as "`" | "~"
  const length = match[1].length
  if (!fence) return { marker, length }
  if (fence.marker !== marker || length < fence.length) return fence
  return undefined
}

function collectTableBlock(
  lines: readonly string[],
  start: number,
  options: Required<TableFormatterOptions>,
): TableBlock | undefined {
  const rows: ParsedRow[] = []
  let index = start

  while (index < lines.length && rows.length <= options.maxRows) {
    const row = parseTableRow(lines[index], options.maxColumns, options.maxCellLength)
    if (!row) break
    rows.push(row)
    index++
  }

  return rows.length >= 2 ? { rows, end: index } : undefined
}

function parseTableRow(
  line: string,
  maxColumns: number,
  maxCellLength: number,
): ParsedRow | undefined {
  const match = line.match(/^(\s*)(.*)$/)
  if (!match || !match[2].includes("|")) return undefined

  const cells = splitCells(match[2])
  const wrapped = match[2].trimStart().startsWith("|") && match[2].trimEnd().endsWith("|")
  if ((cells.length < 2 && !wrapped) || cells.length > maxColumns) return undefined
  if (cells.some((cell) => cell.length > maxCellLength)) return undefined

  return { indent: match[1], cells }
}

function splitCells(content: string): string[] {
  const segments: string[] = []
  let segment = ""
  let codeSpanLength = 0

  for (let index = 0; index < content.length; index++) {
    const character = content[index]
    if (character === "\\" && index + 1 < content.length) {
      segment += character + content[index + 1]
      index++
      continue
    }

    if (character === "`") {
      const runLength = countRun(content, index, "`")
      segment += content.slice(index, index + runLength)
      if (codeSpanLength === 0) codeSpanLength = runLength
      else if (codeSpanLength === runLength) codeSpanLength = 0
      index += runLength - 1
      continue
    }

    if (character === "|" && codeSpanLength === 0) {
      segments.push(segment.trim())
      segment = ""
      continue
    }

    segment += character
  }
  segments.push(segment.trim())

  const first = content.trimStart().startsWith("|")
  const last = content.trimEnd().endsWith("|")
  if (first) segments.shift()
  if (last) segments.pop()
  return segments
}

function countRun(value: string, start: number, character: string): number {
  let length = 0
  while (value[start + length] === character) length++
  return length
}

function isValidTable(rows: readonly ParsedRow[], options: Required<TableFormatterOptions>): boolean {
  if (rows.length < 2 || rows.length > options.maxRows) return false
  if (rows.some((row) => row.indent !== rows[0].indent)) return false

  const columnCount = rows[0].cells.length
  if (rows.some((row) => row.cells.length !== columnCount)) return false
  return rows[1].cells.every(isSeparatorCell)
}

function isSeparatorCell(cell: string): boolean {
  return /^:?-{1,}:?$/.test(cell.replace(/\s+/g, ""))
}

function renderTable(rows: readonly ParsedRow[]): string[] {
  const widths = rows[0].cells.map(() => 3)
  const alignments = rows[1].cells.map(getAlignment)

  for (const [rowIndex, row] of rows.entries()) {
    if (rowIndex === 1) continue
    for (const [columnIndex, cell] of row.cells.entries()) {
      widths[columnIndex] = Math.max(widths[columnIndex], calculateDisplayWidth(cell))
    }
  }

  return rows.map((row, rowIndex) => {
    const cells = row.cells.map((cell, columnIndex) => {
      if (rowIndex === 1) return formatSeparatorCell(widths[columnIndex], alignments[columnIndex])
      return padCell(cell, widths[columnIndex], alignments[columnIndex].direction)
    })
    return `${row.indent}| ${cells.join(" | ")} |`
  })
}

function getAlignment(cell: string): Alignment {
  const normalized = cell.replace(/\s+/g, "")
  const leftMarker = normalized.startsWith(":")
  const rightMarker = normalized.endsWith(":")
  const direction = leftMarker && rightMarker ? "center" : rightMarker ? "right" : "left"
  return { direction, leftMarker, rightMarker }
}

function calculateDisplayWidth(value: string): number {
  const cached = widthCache.get(value)
  if (cached !== undefined) return cached

  const width = stringWidth(stripMarkdownSyntax(value))
  if (widthCache.size >= MAX_WIDTH_CACHE_ENTRIES) {
    const oldest = widthCache.keys().next().value
    if (oldest !== undefined) widthCache.delete(oldest)
  }
  widthCache.set(value, width)
  return width
}

function stripMarkdownSyntax(value: string): string {
  const segments: string[] = []
  let plain = ""
  let index = 0

  while (index < value.length) {
    if (value[index] !== "`") {
      plain += value[index]
      index++
      continue
    }

    const runLength = countRun(value, index, "`")
    const closing = value.indexOf("`".repeat(runLength), index + runLength)
    if (closing < 0) {
      plain += value.slice(index, index + runLength)
      index += runLength
      continue
    }

    segments.push(stripInlineMarkdown(plain))
    segments.push(value.slice(index + runLength, closing))
    plain = ""
    index = closing + runLength
  }

  segments.push(stripInlineMarkdown(plain))
  return segments.join("")
}

function stripInlineMarkdown(value: string): string {
  const escaped: string[] = []
  const protectedValue = value.replace(/\\([\\|*_~`])/g, (_match, character: string) => {
    escaped.push(character)
    return `\u0000ESC${escaped.length - 1}\u0000`
  })
  const stripped = protectedValue
    .replace(/!\[([^\]]*)\]\([^)]*\)/g, "$1")
    .replace(/\[([^\]]+)\]\(([^)]*)\)/g, "$1 ($2)")
    .replace(/(\*{1,3}|_{1,3}|~{2})(?=\S)([\s\S]*?\S)\1/g, "$2")
  return stripped.replace(/\u0000ESC(\d+)\u0000/g, (_match, index: string) => escaped[Number(index)])
}

function stringWidth(value: string): number {
  const bun = (globalThis as { Bun?: { stringWidth: (input: string) => number } }).Bun
  if (bun?.stringWidth) return bun.stringWidth(value)

  let width = 0
  let regionalIndicator = 0
  let joined = false
  for (const character of value) {
    const codePoint = character.codePointAt(0) ?? 0
    if (isZeroWidth(codePoint)) {
      joined = codePoint === 0x200d
      continue
    }
    if (joined) {
      joined = false
      continue
    }
    if (isRegionalIndicator(codePoint)) {
      width += regionalIndicator++ % 2 === 0 ? 2 : 0
      continue
    }
    regionalIndicator = 0
    width += isWide(codePoint) ? 2 : 1
  }
  return width
}

function isZeroWidth(codePoint: number): boolean {
  return codePoint === 0x200d || codePoint === 0xfe0e || codePoint === 0xfe0f || MARK_PATTERN.test(String.fromCodePoint(codePoint))
}

function isRegionalIndicator(codePoint: number): boolean {
  return codePoint >= 0x1f1e6 && codePoint <= 0x1f1ff
}

function isWide(codePoint: number): boolean {
  return (
    (codePoint >= 0x1100 && codePoint <= 0x115f) ||
    (codePoint >= 0x2329 && codePoint <= 0x232a) ||
    (codePoint >= 0x2e80 && codePoint <= 0xa4cf) ||
    (codePoint >= 0xac00 && codePoint <= 0xd7a3) ||
    (codePoint >= 0xf900 && codePoint <= 0xfaff) ||
    (codePoint >= 0xfe10 && codePoint <= 0xfe19) ||
    (codePoint >= 0xff01 && codePoint <= 0xff60) ||
    (codePoint >= 0x1f300 && codePoint <= 0x1faff)
  )
}

function padCell(cell: string, width: number, alignment: ColumnAlignment): string {
  const padding = Math.max(0, width - calculateDisplayWidth(cell))
  if (alignment === "right") return " ".repeat(padding) + cell
  if (alignment === "center") {
    const left = Math.floor(padding / 2)
    return " ".repeat(left) + cell + " ".repeat(padding - left)
  }
  return cell + " ".repeat(padding)
}

function formatSeparatorCell(width: number, alignment: Alignment): string {
  const markerWidth = Number(alignment.leftMarker) + Number(alignment.rightMarker)
  const dashes = "-".repeat(Math.max(1, width - markerWidth))
  return `${alignment.leftMarker ? ":" : ""}${dashes}${alignment.rightMarker ? ":" : ""}`
}
