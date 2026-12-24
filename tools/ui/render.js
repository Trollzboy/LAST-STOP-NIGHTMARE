/*
	Draws the interface data written by preview.luau as pictures, in a browser.
	Usage: node render.js JOBS.json FONTS
	JOBS.json is a list of { out, width, height, back?, density?, items }.
	FONTS holds the unpacked @fontsource packages: see font_widths.py.
	This is a stand-in for looking at it in Studio: the layout is the game's, the drawing is a browser's.
*/
const fs = require("fs");
const path = require("path");
const { chromium } = require("playwright");

const [jobsFile, fonts] = process.argv.slice(2);
const FAMILIES = {
	Oswald: ["oswald", [400, 500, 600, 700]], Roboto: ["roboto", [400, 500, 700]], RobotoMono: ["roboto-mono", [400, 500, 700]],
	SpecialElite: ["special-elite", [400]], PatrickHand: ["patrick-hand", [400]], Merriweather: ["merriweather", [400, 700]],
	GothamSSm: ["montserrat", [400, 700]], Inconsolata: ["inconsolata", [400]],
};
const data = (file, type) => `data:${type};base64,${fs.readFileSync(file).toString("base64")}`;
const faces = Object.entries(FAMILIES).flatMap(([name, [folder, weights]]) => weights.map((w) =>
	`@font-face{font-family:"${name}";font-weight:${w};src:url(${data(path.join(fonts, folder, "files", `${folder}-latin-${w}-normal.woff2`), "font/woff2")})}`)).join("\n");

const rgba = (c, t) => `rgba(${c[0]},${c[1]},${c[2]},${Math.max(0, 1 - t).toFixed(3)})`;
const escape = (s) => s.replace(/&/g, "&amp;").replace(/</g, "&lt;");
const at = (keys, time) => {
	for (let i = 1; i < keys.length; i++) {
		if (time <= keys[i][0]) {
			const [a, b] = [keys[i - 1], keys[i]];
			const k = b[0] === a[0] ? 0 : (time - a[0]) / (b[0] - a[0]);
			return Array.isArray(a[1]) ? a[1].map((v, n) => v + (b[1][n] - v) * k) : a[1] + (b[1] - a[1]) * k;
		}
	}
	return keys[keys.length - 1][1];
};

function background(item) {
	if (!item.gradient) return `background:${rgba(item.fill, item.t)};`;
	const g = item.gradient;
	const times = [...new Set([...g.colors, ...g.fades].map((k) => k[0]))].sort((a, b) => a - b);
	const stops = times.map((time) => {
		const c = at(g.colors, time).map((v, i) => Math.round((v * item.fill[i]) / 255));
		return `${rgba(c, 1 - (1 - at(g.fades, time)) * (1 - item.t))} ${time * 100}%`;
	});
	return `background:linear-gradient(${90 + g.rotation}deg,${stops.join(",")});`;
}

function html(item) {
	const parts = [];
	const turn = item.rotation ? `transform:rotate(${item.rotation}deg);` : "";
	const box = `left:${item.x}px;top:${item.y}px;width:${item.w}px;height:${item.h}px;border-radius:${item.radius}px;${turn}`;
	const stroke = item.stroke ? `box-shadow:0 0 0 ${item.stroke.thick}px ${rgba(item.stroke.color, item.stroke.t)};` : "";
	if (item.t < 1 || item.stroke) parts.push(`<div class="b" style="${box}${background(item)}${stroke}"></div>`);
	if (item.image) {
		// Only avatars are pictures. A plain figure stands in for them.
		parts.push(`<div class="b" style="${box}overflow:hidden;opacity:${1 - item.image.t}"><svg viewBox="0 0 40 40" width="100%" height="100%"><circle cx="20" cy="16" r="8" fill="#b9a58c"/><path d="M4 42a16 14 0 0 1 32 0z" fill="#6d3a33"/><path d="M11 13a9 9 0 0 1 18 0z" fill="#3b2d26"/></svg></div>`);
	}
	if (item.bar) {
		const b = item.bar;
		parts.push(`<div class="b" style="left:${item.x + item.w - b.thick}px;top:${item.y + item.h * b.from}px;width:${b.thick}px;height:${item.h * b.share}px;border-radius:${b.thick / 2}px;background:${rgba(b.color, b.t)}"></div>`);
	}
	if (item.text) {
		const t = item.text;
		const justify = { Top: "flex-start", Center: "center", Bottom: "flex-end" }[t.alignY];
		const o = t.outline;
		const shadow = o && o.t < 1 ? `text-shadow:${[[1, 0], [-1, 0], [0, 1], [0, -1]].map(([x, y]) => `${x * o.thick}px ${y * o.thick}px 0 ${rgba(o.color, o.t)}`).join(",")};` : "";
		const most = t.truncate ? Math.max(1, Math.floor((t.h + 1) / t.line)) : 99;
		const cut = t.truncate ? "overflow:hidden;text-overflow:ellipsis;" : "";
		const lines = t.lines.slice(0, most).map((l, i) => `<div style="${cut}">${escape(l) || "&nbsp;"}${i === most - 1 && t.lines.length > most ? "…" : ""}</div>`).join("");
		parts.push(`<div class="t" style="left:${t.x}px;top:${t.y}px;width:${t.w}px;height:${t.h}px;${turn}justify-content:${justify};text-align:${t.alignX.toLowerCase()};color:${rgba(t.color, t.t)};font:${t.weight} ${t.em}px/${t.line}px '${t.family}';${shadow}">${lines}</div>`);
	}
	if (!parts.length) return "";
	if (!item.clip) return parts.join("");
	const c = item.clip;
	return `<div style="position:absolute;left:0;top:0;width:100%;height:100%;clip-path:polygon(${c.x}px ${c.y}px,${c.x + c.w}px ${c.y}px,${c.x + c.w}px ${c.y + c.h}px,${c.x}px ${c.y + c.h}px)">${parts.join("")}</div>`;
}

(async () => {
	const jobs = JSON.parse(fs.readFileSync(jobsFile, "utf8"));
	const browser = await chromium.launch();
	const work = async () => {
		for (let job = jobs.shift(); job; job = jobs.shift()) {
			const page = await browser.newPage({ viewport: { width: job.width, height: job.height }, deviceScaleFactor: job.density || 1 });
			const back = job.back ? `background:#0b0d11 url(${data(job.back, "image/png")}) center/cover;` : "background:#23262c;";
			await page.setContent(`<style>${faces}*{margin:0;box-sizing:border-box}body{width:${job.width}px;height:${job.height}px;overflow:hidden;position:relative;${back}}
				.b,.t{position:absolute}.t{display:flex;flex-direction:column;white-space:pre}</style>${job.items.map(html).join("")}`);
			await page.evaluate(() => document.fonts.ready);
			await page.screenshot({ path: job.out });
			await page.close();
		}
	};
	await Promise.all([work(), work(), work()]);
	await browser.close();
})();
