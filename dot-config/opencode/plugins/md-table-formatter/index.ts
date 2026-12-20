import { formatMarkdownTables } from "./formatter"

interface LegacyTextCompleteInput {
  readonly sessionID: string
  readonly messageID: string
  readonly partID: string
}

interface LegacyTextCompleteOutput {
  text: string
}

interface LegacyHooks {
  readonly "experimental.text.complete": (
    input: LegacyTextCompleteInput,
    output: LegacyTextCompleteOutput,
  ) => Promise<void>
}

interface ContextMessage {
  readonly role?: unknown
  readonly content?: unknown
  readonly [key: string]: unknown
}

interface ContextEvent {
  messages: unknown[]
}

interface SessionHooks {
  hook(
    name: "context",
    callback: (event: ContextEvent) => void | Promise<void>,
  ): Promise<unknown>
}

interface V2PluginContext {
  readonly session?: SessionHooks
}

function formatContextMessage(message: unknown): unknown {
  if (!isContextMessage(message) || message.role !== "assistant") return message
  if (typeof message.content === "string") {
    return { ...message, content: formatMarkdownTables(message.content) }
  }
  if (!Array.isArray(message.content)) return message

  const content = message.content.map((part) => {
    if (!isContextMessage(part) || typeof part.text !== "string") return part
    if (part.type !== undefined && part.type !== "text") return part
    return { ...part, text: formatMarkdownTables(part.text) }
  })
  return { ...message, content }
}

function isContextMessage(value: unknown): value is ContextMessage {
  return typeof value === "object" && value !== null && !Array.isArray(value)
}

const MarkdownTableFormatter = {
  id: "markdown-table-formatter",

  async setup(context: V2PluginContext): Promise<void> {
    if (!context.session) return
    await context.session.hook("context", (event) => {
      event.messages = event.messages.map(formatContextMessage)
    })
  },

  async server(): Promise<LegacyHooks> {
    return {
      "experimental.text.complete": async (_input, output) => {
        if (typeof output.text !== "string") return
        output.text = formatMarkdownTables(output.text)
      },
    }
  },
}

export { formatMarkdownTables }
export default MarkdownTableFormatter
