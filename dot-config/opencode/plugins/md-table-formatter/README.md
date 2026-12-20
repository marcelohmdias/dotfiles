# Markdown table formatter

Local OpenCode plugin for formatting Markdown pipe tables with concealment-aware
widths.

The plugin exposes the native OpenCode v2 `id`/`setup` entrypoint and a small
`experimental.text.complete` compatibility adapter for hosts that still expose
the legacy completion hook. The v2 context hook normalizes assistant messages
before they are sent back to the model; the compatibility hook formats the
completed text in hosts that support post-completion mutation.

It intentionally does not add diagnostic comments to invalid tables. Invalid,
fenced, oversized, or unsupported content is returned unchanged.

## Development

```sh
bun test plugins/md-table-formatter/formatter.test.ts
```
