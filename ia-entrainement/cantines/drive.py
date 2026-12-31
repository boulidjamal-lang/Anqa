# Liste un dossier Google Drive public (vue « embeddedfolderview »), dossier par dossier.
import sys, re, html, json, urllib.request
def lire(i):
    u = f"https://drive.google.com/embeddedfolderview?id={i}#list"
    with urllib.request.urlopen(urllib.request.Request(u, headers={"User-Agent": "Mozilla/5.0"}), timeout=60) as r: t = r.read().decode('utf8', 'replace')
    titre = re.search(r'<title>(.*?)</title>', t)
    e = re.findall(r'<div class="flip-entry" id="entry-([^"]+)".*?href="([^"]+)".*?<div class="flip-entry-title">(.*?)</div>', t, re.S)
    return html.unescape(titre.group(1)) if titre else '?', [(x, 'dossier' if '/folders/' in h else 'fichier', html.unescape(n)) for x, h, n in e]
if __name__ == '__main__':
    t, l = lire(sys.argv[1]); print(t, len(l))
    for x in l[:80]: print(x)
