// Kleiner lokaler Server für die Zirkel-App: liefert die Seite aus und reicht KI-Fragen an die Claude-CLI weiter.
// Lauscht nur auf 127.0.0.1, nimmt Fragen nur mit dem Token der ausgelieferten Seite an.
const http = require("http"), fs = require("fs"), path = require("path"), os = require("os"), crypto = require("crypto");
const { spawn } = require("child_process");

const TOKEN = crypto.randomBytes(24).toString("hex");
const HOME = os.homedir();
const CLAUDE = [process.env.ZIRKEL_CLAUDE, path.join(HOME, ".local/bin/claude"), "/usr/local/bin/claude", "/opt/homebrew/bin/claude"]
  .find(p => p && fs.existsSync(p));
const ARBEIT = fs.mkdtempSync(path.join(os.tmpdir(), "zirkel-"));
let laeuft = false, port = 0;

function antworte(res, code, obj){
  const b = JSON.stringify(obj);
  res.writeHead(code, { "Content-Type": "application/json; charset=utf-8", "Cache-Control": "no-store" });
  res.end(b);
}
function frageClaude(system, prompt){
  return new Promise((ok, fehler) => {
    if(!CLAUDE) return fehler(new Error("Claude Code wurde auf diesem Mac nicht gefunden."));
    const env = Object.assign({}, process.env, { PATH: [path.join(HOME, ".local/bin"), "/usr/local/bin", "/opt/homebrew/bin", "/usr/bin", "/bin"].join(":") });
    const p = spawn(CLAUDE, ["-p", "--model", "sonnet", "--tools", "", "--strict-mcp-config", "--disable-slash-commands",
      "--setting-sources", "", "--system-prompt", system, "--output-format", "json"], { cwd: ARBEIT, env });
    let aus = "", err = "";
    const uhr = setTimeout(() => { p.kill("SIGKILL"); fehler(new Error("Die KI hat zu lange gebraucht.")); }, 150000);
    p.stdout.on("data", d => { aus += d; });
    p.stderr.on("data", d => { err += d; });
    p.on("error", e => { clearTimeout(uhr); fehler(e); });
    p.on("close", () => {
      clearTimeout(uhr);
      try{
        const j = JSON.parse(aus);
        if(j.is_error) return fehler(new Error(String(j.result || "Die KI hat einen Fehler gemeldet.").slice(0, 300)));
        ok(String(j.result || ""));
      }catch(e){ fehler(new Error((err || aus || "Keine Antwort von der KI.").trim().slice(0, 300))); }
    });
    p.stdin.end(prompt);
  });
}

const server = http.createServer((req, res) => {
  if(req.headers.host !== "127.0.0.1:" + port) return antworte(res, 403, { error: "falscher Host" });
  if(req.method === "GET" && (req.url === "/" || req.url.startsWith("/?"))){
    const html = fs.readFileSync(path.join(__dirname, "seite.html"), "utf8").replace("__TOKEN__", TOKEN);
    res.writeHead(200, { "Content-Type": "text/html; charset=utf-8", "Cache-Control": "no-store" });
    return res.end(html);
  }
  if(req.method === "POST" && req.url === "/frage"){
    if(req.headers["x-zirkel"] !== TOKEN) return antworte(res, 403, { error: "kein Zugriff" });
    let body = "";
    req.on("data", d => { body += d; if(body.length > 300000) req.destroy(); });
    req.on("end", async () => {
      let j; try{ j = JSON.parse(body); }catch(e){ return antworte(res, 400, { error: "ungültige Anfrage" }); }
      if(typeof j.system !== "string" || typeof j.prompt !== "string") return antworte(res, 400, { error: "ungültige Anfrage" });
      if(laeuft) return antworte(res, 429, { error: "Die KI rechnet noch an der letzten Frage." });
      laeuft = true;
      try{ antworte(res, 200, { text: await frageClaude(j.system, j.prompt) }); }
      catch(e){ antworte(res, 500, { error: e.message }); }
      finally{ laeuft = false; }
    });
    return;
  }
  antworte(res, 404, { error: "nicht gefunden" });
});
server.listen(+process.env.ZIRKEL_PORT || 0, "127.0.0.1", () => {
  port = server.address().port;
  console.log("PORT " + port);
});
// Wenn die App beendet wird (Elternprozess weg), beendet sich auch der Server.
const eltern = process.ppid;
setInterval(() => { if(process.ppid !== eltern) process.exit(0); }, 2000);
process.on("exit", () => { try{ fs.rmSync(ARBEIT, { recursive: true, force: true }); }catch(e){} });
