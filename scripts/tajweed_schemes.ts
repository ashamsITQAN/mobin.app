/**
 * The colourings of the printed tajweed mushafs (quran.ws's schemes) over the words of Mobin's own pages.
 * scripts/tajweed.sh copies this file into the quran-tajweed checkout's scripts/ and runs it there with tsx:
 *
 *   tsx scripts/mobin-schemes.ts <edition.json> <out.json>
 *
 * For every scheme: its legend, and for every ayah what the scheme draws, word by word, exactly as quran.ws's own
 * draws files hold it (packages/core/src/draws.ts): [word, first, last, class], the word counted from 1 in the ayah
 * (۞ and ۩ standing alone are not counted), first and last the code points of that word, both included.
 * Nothing is decided here: applyScheme and drawsOfAyah are quran.ws's.
 */
import { readFileSync, readdirSync, writeFileSync } from 'node:fs'
import { fileURLToPath } from 'node:url'
import { dirname, join, resolve } from 'node:path'

import corpus from '../packages/rules/rules.json' with { type: 'json' }
import { Tajweed } from '../packages/core/src/engine.js'
import { orderedReferences, type Edition } from '../packages/core/src/edition.js'
import { applyScheme, type Scheme } from '../packages/core/src/scheme.js'
import { drawsHeader, drawsOfAyah } from '../packages/core/src/draws.js'
import type { Corpus, Span } from '../packages/core/src/types.js'

const here = dirname(fileURLToPath(import.meta.url))
const schemesDir = join(here, '..', 'packages', 'schemes')
const [editionPath, outPath] = process.argv.slice(2)
if (!editionPath || !outPath) {
  console.error('usage: tsx scripts/mobin-schemes.ts <edition.json> <out.json>')
  process.exit(1)
}
const edition = JSON.parse(readFileSync(resolve(editionPath), 'utf8')) as Edition
const typed = corpus as unknown as Corpus
const engine = new Tajweed(typed)
const references = orderedReferences(edition)
const spans = new Map<string, Span[]>(references.map((reference) => [reference, engine.analyze(edition.ayahs[reference]!)]))

const schemes = []
for (const file of readdirSync(schemesDir).filter((name) => name.endsWith('.json') && name !== 'package.json').sort()) {
  const scheme = JSON.parse(readFileSync(join(schemesDir, file), 'utf8')) as Scheme
  const header = drawsHeader(scheme, { id: edition.id, sha256: '' }, typed.version)
  const classIndex = new Map(header.classes.map((entry, i) => [entry.id, i]))
  const draws: Record<string, number[][]> = {}
  let count = 0
  for (const reference of references) {
    const text = edition.ayahs[reference]!
    const found = drawsOfAyah(text, applyScheme(text, spans.get(reference)!, scheme), classIndex)
    if (found.length) draws[reference] = found.map((d) => [d.word, d.first, d.last, d.classIndex])
    count += found.length
  }
  schemes.push({ id: scheme.id, name: header.name, shortName: header.shortName, printed: header.printed, classes: header.classes, legend: header.legend, missing: header.missing, draws })
  console.log(`${scheme.id}: ${count} draws in ${Object.keys(draws).length} ayahs`)
}
writeFileSync(resolve(outPath), JSON.stringify({ corpusVersion: typed.version, schemes }))
