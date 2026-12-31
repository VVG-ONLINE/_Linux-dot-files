/**
 * Permissions Extension (opencode-style permission policy)
 *
 * Mirrors the opencode.json permission block:
 *   "edit":  "ask"
 *   "bash": { "*": "ask", "ls": "allow", "cat": "allow", "echo": "allow",
 *             "find": "allow", "pwd": "allow", "whoami": "allow",
 *             "date": "allow", "uptime": "allow", "du": "allow", "git": "ask" }
 *
 * Behavior:
 *   - bash: allowlisted commands run silently; `git` and everything else asks
 *   - edit/write: always asks for confirmation
 *   - Non-interactive mode (no UI): anything not allowlisted is BLOCKED
 */

import type { ExtensionAPI } from "@earendil-works/pi-coding-agent";

const BASH_ALLOWLIST = new Set([
	"ls",
	"cat",
	"echo",
	"find",
	"pwd",
	"whoami",
	"date",
	"uptime",
	"du",
]);

/** Split a command line into simple segments (pipes, ;, &&, ||, newlines). */
function splitSegments(command: string): string[] {
	return command
		.split(/\n|&&|\|\||[;|]/)
		.map((s) => s.trim())
		.filter(Boolean);
}

/** Get the first executable token of a segment, ignoring leading env assignments. */
function firstToken(segment: string): string {
	const parts = segment.replace(/^\$\S*|\bexport\s+/, "").split(/\s+/);
	for (const part of parts) {
		if (!part) continue;
		// skip env-var assignments like FOO=bar
		if (/^[A-Za-z_][A-Za-z0-9_]*=/.test(part)) continue;
		// skip common option flags
		if (part.startsWith("-")) continue;
		return part.split("/").pop() ?? part;
	}
	return "";
}

export default function permissionsExtension(pi: ExtensionAPI): void {
	pi.on("tool_call", async (event, ctx) => {
		// --- bash policy ---
		if (event.toolName === "bash") {
			const command = (event.input.command as string) ?? "";
			const segments = splitSegments(command);

			const needsAsk = segments.some((seg) => {
				const token = firstToken(seg);
				// allowlisted -> no ask
				if (BASH_ALLOWLIST.has(token)) return false;
				// explicitly "ask" (git and everything else)
				return true;
			});

			if (!needsAsk) return undefined; // fully allowlisted

			if (!ctx.hasUI) {
				return {
					block: true,
					reason: `Blocked: command not in allowlist (no UI to confirm). Command: ${command}`,
				};
			}

			const choice = await ctx.ui.select(
				`🔐 Permission required:\n\n  ${command}\n\nAllow?`,
				["Yes", "No"],
			);
			if (choice !== "Yes") {
				return { block: true, reason: "Blocked by user" };
			}
			return undefined;
		}

		// --- edit/write policy: always ask ---
		if (event.toolName === "edit" || event.toolName === "write") {
			if (!ctx.hasUI) {
				return {
					block: true,
					reason: `Blocked: ${event.toolName} requires confirmation (no UI available)`,
				};
			}
			const path = (event.input.path as string) ?? "(unknown path)";
			const confirmed = await ctx.ui.confirm(
				`🔐 Permission required: ${event.toolName} ${path}`,
				"Allow this file modification?",
			);
			if (!confirmed) {
				return { block: true, reason: "Blocked by user" };
			}
		}

		return undefined;
	});
}
