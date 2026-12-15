#!/usr/bin/env ruby
# frozen_string_literal: true

# Builds HTML contact sheets of every image in a Scratch/TurboWarp project and
# (optionally) renders them to PNG with Playwright's Chromium.
#
# Usage:
#   ruby make_contact_sheets.rb <assets_dir> [output_dir] [--per-page N] [--no-render]
#
# Output in output_dir (default <assets_dir>/../contact_sheets):
#   overview.html/.png    first costume of every sprite (one tile per sprite)
#   page_01.html/.png ... all unique images, N per page (default 400), labelled
#
# Rendering needs `node` with the `playwright` package available (as in this
# container). With --no-render only the HTML files are written.

require 'cgi'
require 'fileutils'
require 'json'

args = ARGV.dup
per_page = (i = args.index('--per-page')) ? args.slice!(i, 2).last.to_i : 400
render = !args.delete('--no-render')
assets = File.expand_path(args[0] || abort('usage: make_contact_sheets.rb <assets_dir> [output_dir] [--per-page N] [--no-render]'))
out = File.expand_path(args[1] || File.join(assets, '..', 'contact_sheets'))
FileUtils.mkdir_p(out)
project = JSON.parse(File.read(File.join(assets, 'project.json')))

rel = File.join(assets).then { |a| Pathname.new(a).relative_path_from(Pathname.new(out)).to_s } if defined?(Pathname) || require('pathname')

def page(title, tiles, size, rel)
  cells = tiles.map do |t|
    "<figure><img src=\"#{rel}/#{CGI.escapeHTML(t[:file])}\" width=\"#{size}\" height=\"#{size}\" loading=\"eager\">" \
      "<figcaption>#{CGI.escapeHTML(t[:label][0, 28])}</figcaption></figure>"
  end.join("\n")
  <<~HTML
    <!doctype html><meta charset="utf-8"><title>#{CGI.escapeHTML(title)}</title>
    <style>
      body{margin:0;padding:12px;background:#fff;font:11px/1.2 sans-serif;color:#222;width:1700px}
      h1{font-size:16px;margin:0 0 10px}
      main{display:flex;flex-wrap:wrap;gap:8px}
      figure{margin:0;width:#{size + 10}px;text-align:center}
      img{object-fit:contain;background:#eee;border:1px solid #ccc;display:block;margin:0 auto 2px}
      figcaption{overflow:hidden;white-space:nowrap;text-overflow:ellipsis}
    </style>
    <h1>#{CGI.escapeHTML(title)}</h1><main>#{cells}</main>
  HTML
end

images = %w[svg png jpg]
overview = project['targets'].filter_map do |t|
  c = (t['costumes'] || []).first
  { file: c['md5ext'], label: t['name'] } if c && images.include?(c['dataFormat'])
end

seen = {}
all = []
project['targets'].each do |t|
  (t['costumes'] || []).each do |c|
    next if seen[c['md5ext']] || !images.include?(c['dataFormat'])

    seen[c['md5ext']] = true
    all << { file: c['md5ext'], label: "#{t['name']}/#{c['name']}" }
  end
end

files = []
File.write(File.join(out, 'overview.html'), page("Overview: first costume of each sprite (#{overview.size})", overview, 96, rel))
files << 'overview'
all.each_slice(per_page).with_index(1) do |slice, n|
  name = format('page_%02d', n)
  File.write(File.join(out, "#{name}.html"),
             page("All images #{(n - 1) * per_page + 1}-#{(n - 1) * per_page + slice.size} of #{all.size}", slice, 80, rel))
  files << name
end
puts "Wrote #{files.size} HTML sheets (#{overview.size} sprites, #{all.size} unique images) to #{out}"

if render
  js = <<~JS
    const { chromium } = require('playwright');
    (async () => {
      const b = await chromium.launch();
      const p = await b.newPage({ viewport: { width: 1724, height: 900 } });
      for (const f of process.argv.slice(2)) {
        await p.goto('file://' + f + '.html');
        await p.waitForLoadState('load');
        await p.waitForTimeout(500);
        await p.screenshot({ path: f + '.png', fullPage: true });
        console.log('rendered', f + '.png');
      }
      await b.close();
    })();
  JS
  script = File.join(out, '.render.js')
  File.write(script, js)
  ok = system({ 'NODE_PATH' => `npm root -g`.strip }, 'node', script, *files.map { |f| File.join(out, f) })
  File.delete(script)
  warn 'Rendering failed (HTML sheets are still usable)' unless ok
end
