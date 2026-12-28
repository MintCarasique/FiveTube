// Finds the function of YouTube's player that signs video addresses.
// The search follows yt-dlp's EJS (https://github.com/yt-dlp/ejs, Unlicense). EJS parses the whole player at once,
// which takes 130 MB on an iPad 1. Here statements are parsed one by one and their text is copied unchanged.
// From solver.c: count, piece(i), emit(text), progress(0...1). From parser.js: meriyah.
(function () {
    "use strict";
    const isNode = (x) => typeof x === "object" && x !== null && "type" in x;
    const is = (x, type) => !!x && x.type === type;
    const number = (x) => (is(x, "Literal") && typeof x.value === "number" ? x.value : null);

    // Pieces end at ";". A cut in the wrong place does not parse alone, so it is joined with the next one.
    // Most pieces are one function or one "x = ..." with nothing to look for. They are kept without parsing,
    // which makes the work on an iPad 1 several times shorter.
    const simple = /^\s*(?:function\s+[\w$]+\s*\(|(?:var\s+[\w$]+|[\w$]+(?:\.[\w$]+)*)\s*=(?![=>]))/;
    const isSimple = (text) => simple.test(text) && !text.includes(".prototype") && !text.includes('"alr"') &&
        !(text.includes("new ") && /\bnew\s[^;]*,\s*(?:!0|true)\b/.test(text));

    function* statements(wanted) {
        for (let i = 0; i < count; i++) {
            let text = piece(i), body = null;
            if (wanted && !wanted(text)) continue;
            if (!wanted && i > 30 && isSimple(text)) { yield { text, i }; continue; }
            for (let tries = 0; ; tries++) {
                try { body = meriyah.parse(text, { ranges: true }).body; break; }
                catch (e) { if (tries === 3 || i + 1 >= count) throw e; text += piece(++i); }
            }
            for (const node of body) yield { node, text, i };
        }
    }

    // Visits every node below x until visit returns something.
    function search(x, visit) {
        const found = visit(x);
        if (found) return found;
        for (const key in x) {
            const v = x[key];
            if (Array.isArray(v)) { for (const y of v) if (isNode(y)) { const r = search(y, visit); if (r) return r; } }
            else if (isNode(v)) { const r = search(v, visit); if (r) return r; }
        }
        return null;
    }

    const path = (x) => {
        if (is(x, "Identifier")) return x.name;
        if (!is(x, "MemberExpression")) return null;
        const a = path(x.object), b = path(x.property);
        return a && b ? a + "." + b : null;
    };

    // Texts of the player are kept in one table; the function is recognised by the places of three of them.
    function table(node) {
        const values = is(node, "VariableDeclaration") ? node.declarations.map((d) => d.init)
            : is(node, "ExpressionStatement") && is(node.expression, "AssignmentExpression") ? [node.expression.right] : [];
        for (const v of values) {
            let words = null;
            if (is(v, "ArrayExpression") && v.elements.length > 500) words = v.elements.map((e) => (is(e, "Literal") ? e.value : ""));
            else if (is(v, "CallExpression") && is(v.callee, "MemberExpression") && v.callee.property.name === "split" &&
                     is(v.callee.object, "Literal") && v.arguments.length === 1 && is(v.arguments[0], "Literal"))
                words = String(v.callee.object.value).split(v.arguments[0].value);
            if (!words) continue;
            const set = words.indexOf("set"), alr = words.indexOf("alr"), yes = words.indexOf("yes");
            if (set >= 0 && alr >= 0 && yes >= 0) return [set, set ^ alr, alr ^ yes];
        }
        return null;
    }

    function functions(node) {
        const plain = (f) => (is(f, "FunctionExpression") || is(f, "ArrowFunctionExpression")) && !f.async && f.body && Array.isArray(f.body.body);
        if (is(node, "FunctionDeclaration")) return node.async ? [] : [{ name: node.id, body: node.body.body }];
        if (is(node, "VariableDeclaration") && node.declarations.some((d) => is(d.init, "FunctionExpression") && !d.init.async))
            return node.declarations.filter((d) => is(d.id, "Identifier") && plain(d.init)).map((d) => ({ name: d.id, body: d.init.body.body }));
        if (is(node, "ExpressionStatement") && is(node.expression, "AssignmentExpression") && node.expression.operator === "=") {
            const l = node.expression.left, r = node.expression.right;
            if ((is(l, "Identifier") || is(l, "MemberExpression")) && is(r, "FunctionExpression") && plain(r)) return [{ name: l, body: r.body.body }];
        }
        return [];
    }

    // x.set("alr", "yes")
    const plainMark = (s) => is(s, "ExpressionStatement") && is(s.expression, "CallExpression") && is(s.expression.callee, "MemberExpression") &&
        is(s.expression.callee.object, "Identifier") && s.expression.arguments.length === 2 &&
        s.expression.arguments[0].value === "alr" && s.expression.arguments[1].value === "yes";

    // new X(..., true)
    const makesUrl = (x) => is(x, "NewExpression") && x.arguments.length >= 2 &&
        (x.arguments[1].value === true || (is(x.arguments[1], "UnaryExpression") && x.arguments[1].operator === "!" && x.arguments[1].argument.value === 0));

    // A place in the table: T[5], or T[k ^ 5] with a key.
    function place(x) {
        if (number(x) !== null) return { at: x.value, keyed: false };
        if (is(x, "MemberExpression") && x.computed) return place(x.property);
        if (is(x, "BinaryExpression") && x.operator === "^") {
            const n = number(x.right) !== null ? number(x.right) : number(x.left);
            if (n !== null) return { at: n, keyed: true };
        }
        return null;
    }

    // x[set](T[alr], T[yes]) -> the key, or null inside { }
    const hiddenMark = (words) => (x) => {
        if (!is(x, "CallExpression") || !is(x.callee, "MemberExpression") || x.arguments.length < 2) return null;
        const a = place(x.callee.property), b = place(x.arguments[0]), c = place(x.arguments[1]);
        if (!a || !b || !c || (a.at ^ b.at) !== words[1] || (b.at ^ c.at) !== words[2]) return null;
        return { key: a.keyed || b.keyed || c.keyed ? a.at ^ words[0] : null };
    };

    const lastName = (x) => is(x, "Identifier") ? x.name : is(x, "MemberExpression") && is(x.property, "Identifier") ? x.property.name
        : is(x, "SequenceExpression") ? lastName(x.expressions[x.expressions.length - 1]) : null;

    // The first arguments of a call elsewhere in the player that lead to the key.
    function keyArguments(name, key) {
        for (const { node } of statements((text) => text.includes(name))) {
            const r = search(node, (x) => {
                if (!is(x, "CallExpression") || lastName(x.callee) !== name || !x.arguments.length) return null;
                const a = number(x.arguments[0]), b = number(x.arguments[1]);
                if (a !== null && b !== null && ((a ^ b) === key || a + b === key || a - b === key)) return [a, b];
                return a !== null && a === key ? [a] : null;
            });
            if (r) return r;
        }
        return null;
    }

    // "k = T[x] ^ 5" at the start of the function: set T[x] so that k becomes the key.
    function keyAssignment(s, key, text) {
        let v = null;
        if (is(s, "VariableDeclaration")) { const d = s.declarations.find((x) => x.init); v = d && d.init; }
        else if (is(s, "ExpressionStatement") && is(s.expression, "AssignmentExpression")) v = s.expression.right;
        if (!v) return null;
        const source = (x) => text.slice(x.start, x.end);
        if (is(v, "MemberExpression")) return source(v) + " = " + key;
        if (!is(v, "BinaryExpression")) return null;
        const left = is(v.left, "MemberExpression"), m = left ? v.left : v.right, n = number(left ? v.right : v.left);
        if (!is(m, "MemberExpression") || n === null) return null;
        const values = { "%": n > key ? key : key + n, "^": key ^ n, "+": key - n, "-": left ? key + n : n - key, "&": key, "|": key };
        return v.operator in values ? source(m) + " = " + values[v.operator] : null;
    }

    const caller = (name, args, before) => `({sig, n}) => {
  ${before ? before + ";" : ""}
  const url = (${name})(${args ? args.join(", ") + ", " : ""}"https://youtube.com/watch?v=x", "s", sig ? encodeURIComponent(sig) : undefined);
  url.set("n", n);
  const proto = Object.getPrototypeOf(url);
  for (const key of Object.keys(proto).concat(Object.getOwnPropertyNames(proto)))
    if (!["constructor", "set", "get", "clone"].includes(key)) { url[key](); break; }
  const s = url.get("s");
  return { sig: s ? decodeURIComponent(s) : null, n: url.get("n") ?? null };
}`;

    // First pass: what to keep, and the candidates.
    const keep = [], classes = new Set(), callers = [], later = [];
    let words = null, seen = 0;
    for (const { node, text, i } of statements()) {
        if (seen++ < 30) words = words || table(node);
        if (seen % 50 === 0) progress(i / count * 0.9);
        if (!node) { keep.push([i, 0, text.length, null, text.length]); continue; }
        const e = is(node, "ExpressionStatement") ? node.expression : null;
        if (!e || is(e, "AssignmentExpression") || is(e, "Literal")) keep.push([i, node.start, node.end, null, text.length]);
        else if (is(e, "CallExpression")) keep.push([i, node.start, node.end, path(e.callee) || "?", text.length]);
        if (e && is(e, "AssignmentExpression") && is(e.right, "FunctionExpression") && e.right.body.body.some((s) => is(s, "ExpressionStatement") &&
            is(s.expression, "AssignmentExpression") && is(s.expression.left, "MemberExpression") && s.expression.left.property.name === "prototype"))
            classes.add(path(e.left));

        for (const f of functions(node)) {
            const name = text.slice(f.name.start, f.name.end);
            if (f.body.some(plainMark)) { callers.push(caller(name)); continue; }
            if (!words || !f.body.some((s) => search(s, makesUrl))) continue;
            const mark = f.body.reduce((r, s) => r || search(s, hiddenMark(words)), null);
            if (!mark) continue;
            if (mark.key === null) { callers.push(caller(name)); continue; }
            let before = null;
            for (const s of f.body.slice(0, 5)) if ((before = keyAssignment(s, mark.key, text))) break;
            later.push({ name, last: lastName(f.name), key: mark.key, before });
        }
    }
    for (const c of later) {
        const args = c.last ? keyArguments(c.last, c.key) : null;
        if (args) callers.push(caller(c.name, args));
        else if (c.before) callers.push(caller(c.name, null, c.before));
    }
    if (!callers.length) throw new Error("no function found");

    // Second pass: the player without its start-up calls, plus the two functions.
    emit(`(function (_result) {
if (typeof XMLHttpRequest === "undefined") globalThis.XMLHttpRequest = { prototype: {} };
globalThis.location = { hash: "", host: "www.youtube.com", hostname: "www.youtube.com", href: "https://www.youtube.com/watch?v=x",
  origin: "https://www.youtube.com", password: "", pathname: "/watch", port: "", protocol: "https:", search: "?v=x", username: "" };
globalThis.document = Object.create(null);
globalThis.navigator = Object.create(null);
globalThis.self = globalThis.window = globalThis;
(function (${"g"}) {
`);
    let at = -1, text = "";
    for (const [i, start, end, callee, length] of keep) {
        if (callee !== null && !classes.has(callee)) continue;
        if (i !== at) {
            // `i` is the last piece of a joined text.
            at = i;
            text = piece(i);
            for (let j = i - 1; text.length < length; j--) text = piece(j) + text;
        }
        emit(text.slice(start, end) + "\n;");
    }
    const pick = (what) => `_result.${what} = (input) => {
  const results = new Set(); let error;
  for (const f of all) try { results.add(f({ ${what}: input }).${what}); } catch (e) { error = e; }
  if (results.size !== 1) throw error || new Error("ambiguous");
  return results.values().next().value;
};
`;
    emit(`const all = [${callers.join(",\n")}];\n${pick("n")}${pick("sig")}}).call(globalThis, {});\n})`);
    progress(0.95);
})();
