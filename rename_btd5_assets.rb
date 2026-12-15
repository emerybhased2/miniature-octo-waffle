#!/usr/bin/env ruby
# frozen_string_literal: true

# Renames the hash-named assets of a TurboWarp/Scratch-packaged project
# (like the BTD5 demo) using the names stored in its project.json.
#
# Usage:
#   ruby rename_btd5_assets.rb <assets_dir> [output_dir]
#
# <assets_dir> must contain project.json plus the hashed asset files.
# Originals are left untouched; renamed COPIES go to output_dir
# (default: <assets_dir>/../assets_named) as:
#
#   <target name>/costumes/<NNN>_<costume name>.<ext>
#   <target name>/sounds/<NNN>_<sound name>.<ext>
#
# A manifest.json mapping new path -> original hashed file is also written.

require 'fileutils'
require 'json'

def safe(name)
  s = name.to_s.gsub(%r{[/\\:*?"<>|\x00-\x1f]}, '_').strip.sub(/\A\.+/, '_')
  s.empty? ? 'unnamed' : s[0, 100]
end

assets_dir = File.expand_path(ARGV[0] || abort('usage: rename_btd5_assets.rb <assets_dir> [output_dir]'))
out_dir    = File.expand_path(ARGV[1] || File.join(assets_dir, '..', 'assets_named'))
project    = JSON.parse(File.read(File.join(assets_dir, 'project.json')))

manifest = {}
used_dirs = Hash.new(0)
copied = 0
missing = 0

project['targets'].each do |target|
  base = safe(target['name'])
  # Targets with identical names get a numeric suffix so they don't merge
  used_dirs[base] += 1
  base = "#{base}_#{used_dirs[base]}" if used_dirs[base] > 1

  { 'costumes' => target['costumes'], 'sounds' => target['sounds'] }.each do |kind, items|
    (items || []).each_with_index do |item, i|
      src = File.join(assets_dir, item['md5ext'])
      unless File.file?(src)
        missing += 1
        next
      end
      ext  = File.extname(item['md5ext'])
      rel  = File.join(base, kind, format('%03d_%s%s', i, safe(item['name']), ext))
      dest = File.join(out_dir, rel)
      FileUtils.mkdir_p(File.dirname(dest))
      FileUtils.cp(src, dest)
      manifest[rel] = item['md5ext']
      copied += 1
    end
  end
end

File.write(File.join(out_dir, 'manifest.json'), JSON.pretty_generate(manifest))
puts "Copied #{copied} files into #{out_dir} (#{missing} missing)"
puts "Manifest: #{File.join(out_dir, 'manifest.json')}"
