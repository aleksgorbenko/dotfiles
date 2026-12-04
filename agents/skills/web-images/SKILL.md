---
name: web-images
description: Find and download photos of places, buildings or things into notes. Trigger on "add images to this table", "find a photo of X", "download images for each row", "picture of every temple". Not for icons (use icons) or screenshots (use snapline).
---

- Search: `ddgs images -q "<name> <city> <architect>" -type photo -m 3 -o json`, run 8 searches at once
- Take the top result; download with `curl -sfL -m 30`
- Fallback: Wikipedia `prop=pageimages&pithumbsize=800`, up to 50 `titles` per request
- Shrink: `sips -s format jpeg -s formatOptions 60 -Z 800 <in> --out <slug>.jpg`
- Look at every image once before editing the note; replace logos, signs, wrong buildings
- Obsidian table embed: `![[<slug>.jpg\|300]]`
