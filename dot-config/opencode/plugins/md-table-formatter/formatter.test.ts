import { describe, expect, test } from "bun:test"
import { formatMarkdownTables } from "./formatter"

describe("formatMarkdownTables", () => {
  test("aligns cells and preserves markdown width", () => {
    const input = "| Name | Value |\n| :--- | ---: |\n| **Ada** | `x|y` |"
    const output = "| Name | Value |\n| :--- | ----: |\n| **Ada**  |   `x|y` |"

    expect(formatMarkdownTables(input)).toBe(output)
  })

  test("supports escaped and unwrapped pipes", () => {
    const input = "Name | Notes\n--- | ---\nAda | A \\| B"
    const output = "| Name | Notes |\n| ---- | ----- |\n| Ada  | A \\| B |"

    expect(formatMarkdownTables(input)).toBe(output)
  })

  test("keeps escaped emphasis visible and code pipes in one cell", () => {
    const input = "| Value |\n| --- |\n| \\*literal\\* and `a|b` |"
    const output = "| Value             |\n| ----------------- |\n| \\*literal\\* and `a|b` |"

    expect(formatMarkdownTables(input)).toBe(output)
  })

  test("does not format fenced code or invalid tables", () => {
    const input = "```md\n| a | b |\n| --- | --- |\n```\n\n| a | b |\n| --- |"
    expect(formatMarkdownTables(input)).toBe(input)
  })

  test("preserves indentation and CRLF line endings", () => {
    const input = "  | A | B |\r\n  | --- | --- |\r\n  | 1 | 2 |"
    const output = "  | A   | B   |\r\n  | --- | --- |\r\n  | 1   | 2   |"

    expect(formatMarkdownTables(input)).toBe(output)
  })

  test("leaves oversized input unchanged", () => {
    const input = "| A | B |\n| --- | --- |\n| x | y |"
    expect(formatMarkdownTables(input, { maxRows: 2 })).toBe(input)
  })
})
