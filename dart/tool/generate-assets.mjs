import { readFileSync, writeFileSync } from 'node:fs'

const dist = new URL('../../javascript/dist/', import.meta.url)
const read = (path) => readFileSync(new URL(path, dist), 'utf8')

const template = read('src/index.mustache')
const placeholder = /\{\{(\w+)\}\}/g
const names = [...template.matchAll(placeholder)].map((match) => match[1])
if (names.join(',') !== 'title,icon,css,custom_css,messages,script,custom_script') {
  throw new Error('Unexpected placeholders in index.mustache')
}

// JSON string escapes also work in Dart. Escape interpolation and Unicode line
// separators, too, so the Dart compiler sees the original text literally.
const literal = (text) =>
  JSON.stringify(text)
    .replaceAll('$', () => '\\$')
    .replaceAll('\u2028', '\\u2028')
    .replaceAll('\u2029', '\\u2029')

const list = (name, strings) =>
  `const ${name} = <String>[\n${strings.map((text) => `  ${literal(text)},\n`).join('')}];\n`

// Split on Unicode code points to avoid breaking surrogate pairs when callers
// encode each output chunk separately.
const chunks = (text) => text.match(/[\s\S]{1,4096}/gu) ?? []
const source = [
  '// GENERATED CODE - DO NOT MODIFY BY HAND.\n// dart format off\n',
  list('templateParts', template.split(/\{\{\w+\}\}/g)),
  `const icon = ${literal(read('src/icon.url'))};\n`,
  list('css', chunks(read('main.css'))),
  list('script', chunks(read('main.js'))),
].join('\n')

writeFileSync(new URL('../lib/src/assets.g.dart', import.meta.url), source)
