/**
 * Gruvbox Dark powerline footer for pi (recolored from Brian's Catppuccin version).
 *
 * Mirrors the Claude Code statusline (claude/.claude/statusline.sh):
 *
 *   Line 1: Gruvbox powerline segments, left→right, with left cap /
 *           arrows / right cap  (dir = darkyellow, branch = darkaqua,
 *           light text, as in the starship prompt)
 *   Line 2: colored FG on transparent background, left-aligned, in the
 *           statusline's order  model(orange) → effort(blue) →
 *           context%(green/yellow/orange) → token/cost stats(subtext)
 *
 * Colours are emitted as truecolor (`ESC[38;2;r;g;bm`) with *no* dim/faint
 * attribute, so they render at full Gruvbox saturation regardless of the
 * terminal's 256-colour palette.
 *
 * FONT — the glyphs below (powerline caps, and the dir/branch/model/context/
 * effort/cost icons) are Nerd-Font codepoints. This extension cannot set your
 * terminal's font: set your terminal (Kitty / …) to
 *   "JetBrainsMono Nerd Font"
 * so those glyphs render instead of boxes.
 */
import { execFileSync } from "node:child_process";
import { readFileSync, statSync } from "node:fs";
import { homedir } from "node:os";
import { join, relative, resolve, sep } from "node:path";
import type { AssistantMessage } from "@earendil-works/pi-ai";
import type { ExtensionAPI, ExtensionContext } from "@earendil-works/pi-coding-agent";
import { truncateToWidth, visibleWidth } from "@earendil-works/pi-tui";

// ---------------------------------------------------------------------------
// Gruvbox Dark palette (truecolor, same values as claude statusline.sh)
// ---------------------------------------------------------------------------
const C: Record<string, string> = {
	fg0: "#fbf1c7",
	fg3: "#bdae93",
	fg2: "#d5c4a1",
	green: "#b8bb26",
	yellow: "#fabd2f",
	darkyellow: "#d79921",
	blue: "#83a598",
	orange: "#fe8019",
	darkaqua: "#689d6a",
};

// Wallpaper colors from theme-sync's palette ("name=rrggbb" lines) replace the
// values above; the file is read again whenever theme-sync rewrites it.
const PALETTE = join(homedir(), ".cache", "theme", "palette");
let paletteMtime = 0;
function loadPalette(): void {
	try {
		const mtime = statSync(PALETTE).mtimeMs;
		if (mtime === paletteMtime) return;
		paletteMtime = mtime;
		for (const line of readFileSync(PALETTE, "utf8").split("\n")) {
			const [name, value] = line.split("=");
			if (name in C && /^[0-9a-f]{6}$/i.test(value ?? "")) C[name] = `#${value}`;
		}
	} catch {
		// no palette yet: keep Gruvbox
	}
}

const BOLD = "\x1b[1m";
const RESET = "\x1b[0m";

// Nerd Font powerline caps / joins (require a Nerd Font, e.g. JetBrainsMono Nerd Font).
const CAP_L = "\uE0B6"; // left rounded cap
const SEP = "\uE0B4"; // powerline arrow / right cap
const CAP_R = "\uE0B4"; // right rounded cap

// Nerd Font icons (same codepoints as the claude statusline).
const ICON_DIR = "\u{f07b}";
const ICON_BRANCH = "\u{f418}";
const ICON_MODEL = "\u{f035b}";
const ICON_CTX = "\u{f0185}";
const ICON_EFFORT = "\u{f04c5}";
const ICON_COST = "\u{f155}";

function fmtTokens(count: number): string {
	if (count < 1000) return count.toString();
	if (count < 10000) return `${(count / 1000).toFixed(1)}k`;
	if (count < 1000000) return `${Math.round(count / 1000)}k`;
	return `${(count / 1000000).toFixed(1)}M`;
}

/** Colored text on a transparent background, full saturation truecolor. */
function plain(color: string, content: string): string {
	return `\x1b[38;2;${hex(color)}m${BOLD}${content}${RESET}`;
}

function hex(color: string): string {
	return `${parseInt(color.slice(1, 3), 16)};${parseInt(color.slice(3, 5), 16)};${parseInt(color.slice(5, 7), 16)}`;
}

/** Short-cached git branch lookup; null when not in a repo. */
let branchCache: { cwd: string; branch: string | null; at: number } | null = null;
function gitBranch(cwd: string): string | null {
	const now = Date.now();
	if (branchCache && branchCache.cwd === cwd && now - branchCache.at < 1500) {
		return branchCache.branch;
	}
	let branch: string | null = null;
	try {
		const ref = execFileSync("git", ["-C", cwd, "symbolic-ref", "--short", "HEAD"], {
			encoding: "utf8",
			timeout: 1000,
		}).trim();
		if (ref) branch = ref;
	} catch {
		branch = null;
	}
	branchCache = { cwd, branch, at: now };
	return branch;
}

export default function (pi: ExtensionAPI) {
	let enabled = true;

	const install = (ctx: ExtensionContext) => {
		if (!enabled) {
			ctx.ui.setFooter(undefined);
			return;
		}

		ctx.ui.setFooter((tui, _theme, footerData) => {
			const unsub = footerData.onBranchChange(() => tui.requestRender());

			return {
				invalidate() {},
				dispose: unsub,
				render(width: number): string[] {
					loadPalette();
					// --- Line 1: powerline segments (dir, branch) ---
					const home = process.env.HOME || process.env.USERPROFILE;
					let cwd = ctx.sessionManager.getCwd();
					if (home) {
						const rel = relative(resolve(home), resolve(cwd));
						if (rel === "" || (!rel.startsWith("..") && !rel.startsWith(`..${sep}`) && !rel.startsWith("/"))) {
							cwd = rel === "" ? "~" : `~${sep}${rel}`;
						}
					}

					let line1 = "";
					let lastFg: string | null = null;
					// Drawn like the statusline's append_segment: a left cap in the first
					// segment's colour, then before each later segment an arrow in the
					// previous segment's colour on the new segment's background.
					const appendSeg = (bg: string, fg: string, content: string) => {
						if (lastFg) {
							line1 += `\x1b[38;2;${hex(lastFg)}m\x1b[48;2;${hex(bg)}m${SEP}\x1b[38;2;${hex(C.fg0)}m${BOLD} ${content}`;
						} else {
							line1 += `${RESET}\x1b[38;2;${hex(fg)}m${CAP_L}\x1b[48;2;${hex(bg)}m\x1b[38;2;${hex(C.fg0)}m${BOLD}${content}`;
						}
						lastFg = fg;
					};
					appendSeg(C.darkyellow, C.darkyellow, `${ICON_DIR} ${cwd}`);
					// pi's footer provider watches .git; fall back to a cached
					// query only if it doesn't have the branch yet.
					const branch = footerData.getGitBranch() ?? gitBranch(cwd);
					if (branch) appendSeg(C.darkaqua, C.darkaqua, `${ICON_BRANCH} ${branch}`);
					line1 += lastFg ? `${RESET}\x1b[38;2;${hex(lastFg)}m${CAP_R}${RESET}` : "";

					const sessionName = ctx.sessionManager.getSessionName();
					if (sessionName && lastFg) line1 += plain(C.fg3, `  • ${sessionName}`);

					// --- Line 2: model → effort → context% → token/cost (left-aligned) ---
					const usageTotals = { input: 0, output: 0, cacheRead: 0, cacheWrite: 0, cost: 0 };
					let latestCacheHitRate: number | undefined;
					for (const entry of ctx.sessionManager.getEntries()) {
						if (entry.type !== "message") continue;
						const m = entry.message as AssistantMessage;
						if (!m.usage) continue;
						usageTotals.input += m.usage.input ?? 0;
						usageTotals.output += m.usage.output ?? 0;
						usageTotals.cacheRead += m.usage.cacheRead ?? 0;
						usageTotals.cacheWrite += m.usage.cacheWrite ?? 0;
						usageTotals.cost += m.usage.cost?.total ?? 0;
						const promptTokens = (m.usage.input ?? 0) + (m.usage.cacheRead ?? 0) + (m.usage.cacheWrite ?? 0);
						latestCacheHitRate = promptTokens > 0 ? ((m.usage.cacheRead ?? 0) / promptTokens) * 100 : undefined;
					}

					const model = ctx.model;
					const modelName = `${ICON_MODEL} ${model?.name ?? model?.id ?? "no-model"}`;
					const modelColor = C.orange;

					// Effort segment (lavender), hidden when there's no effort.
					const effortLabel =
						ctx.thinkingLevel === undefined || ctx.thinkingLevel === "off" ? undefined : ctx.thinkingLevel;
					const effortText = effortLabel ? `${ICON_EFFORT} ${effortLabel}` : null;
					const effortColor = C.blue;

					const contextWindow = ctx.getContextUsage()?.contextWindow ?? model?.contextWindow ?? 0;
					const ctxPercent = ctx.getContextUsage()?.percent ?? null;
					// Same thresholds as the statusline: <50 green, <80 yellow, >=80 peach
					const ctxColor = ctxPercent === null ? C.fg3 : ctxPercent >= 80 ? C.orange : ctxPercent >= 50 ? C.yellow : C.green;
					const ctxText =
						ctxPercent === null
							? `${ICON_CTX} ?/${fmtTokens(contextWindow)}`
							: `${ICON_CTX} ${ctxPercent.toFixed(0)}%/${fmtTokens(contextWindow)}`;

					const stats: string[] = [];
					if (usageTotals.input) stats.push(`↑${fmtTokens(usageTotals.input)}`);
					if (usageTotals.output) stats.push(`↓${fmtTokens(usageTotals.output)}`);
					if (usageTotals.cacheRead) stats.push(`R${fmtTokens(usageTotals.cacheRead)}`);
					if (usageTotals.cacheWrite) stats.push(`W${fmtTokens(usageTotals.cacheWrite)}`);
					if ((usageTotals.cacheRead > 0 || usageTotals.cacheWrite > 0) && latestCacheHitRate !== undefined) {
						stats.push(`CH${latestCacheHitRate.toFixed(0)}%`);
					}
					if (usageTotals.cost > 0) stats.push(`${ICON_COST} ${usageTotals.cost.toFixed(3)}`);

					// Build the ordered list of left-aligned segments.
					const segs: { text: string; color: string }[] = [{ text: modelName, color: modelColor }];
					if (effortText) segs.push({ text: effortText, color: effortColor });
					segs.push({ text: ctxText, color: ctxColor });
					if (stats.length) segs.push({ text: stats.join("  "), color: C.fg2 });

					// Join with two-space gaps, truncating from the end first so the
					// model/effort/context survive narrow widths.
					const gap = "  ";
					const widths = segs.map((s) => visibleWidth(s.text));
					const contentW = widths.reduce((a, b) => a + b, 0) + gap.length * (segs.length - 1);
					let line2: string;
					if (contentW <= width) {
						line2 = segs.map((s) => plain(s.color, s.text)).join(gap);
					} else {
						const out: string[] = [];
						let used = 0;
						for (let i = 0; i < segs.length; i++) {
							const segGap = i > 0 ? gap.length : 0;
							if (used + segGap + widths[i] <= width) {
								out.push(plain(segs[i].color, segs[i].text));
								used += segGap + widths[i];
							} else {
								const avail = width - used - segGap - 3; // reserve "..."
								if (avail > 0) {
									out.push(plain(segs[i].color, truncateToWidth(segs[i].text, avail, "...")));
								}
								break; // never show anything past the first truncated segment
							}
						}
						line2 = out.join(gap);
					}

					line1 = truncateToWidth(line1, width, RESET + "...");
					line2 = truncateToWidth(line2, width, "");
					return [line1, line2];
				},
			};
		});
	};

	// Install the footer for every session (including /resume, new sessions, forks).
	pi.on("session_start", (_event, ctx) => {
		install(ctx);
	});

	// Rebind on each turn so the footer always tracks the session's live ctx.
	pi.on("turn_start", (_event, ctx) => {
		install(ctx);
	});

	pi.registerCommand("footer", {
		description: "Toggle Gruvbox powerline footer (default on)",
		handler: async (_args, ctx) => {
			enabled = !enabled;
			install(ctx);
			ctx.ui.notify(enabled ? "Gruvbox powerline footer enabled" : "Default footer restored", "info");
		},
	});
}
