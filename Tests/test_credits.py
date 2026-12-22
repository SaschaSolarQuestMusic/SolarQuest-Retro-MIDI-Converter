from pathlib import Path
root = Path(__file__).resolve().parents[1]
credits = (root / "App/Credits.html").read_text(encoding="utf-8")
body = credits.split("<body>")[1].split("</body>")[0]
readme = (root / "README.md").read_text(encoding="utf-8")
for line in body.splitlines():
    if line and line.replace('<p>', '<p align="center">') not in readme:
        raise SystemExit("Missing README credit: " + line)
for name in ("Sascha Albert Kiddulat", "ChatGPT (Noesis)", "Love, Peace &amp; Unity"):
    if name not in body:
        raise SystemExit("Missing credit: " + name)
print("About panel and README credits match")
