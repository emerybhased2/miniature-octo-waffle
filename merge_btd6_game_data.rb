#!/usr/bin/env ruby
# frozen_string_literal: true

# Merges the ~10k JSON files of Btd6ModHelper/btd6-game-data into a few
# minified files that are easy to load.
#
# Usage:
#   ruby merge_btd6_game_data.rb <repo_dir> [output_dir]
#
# Output (default output_dir: <repo_dir>/../merged):
#   btd6_all.json          everything in one file
#   <Category>.json        one file per top-level folder (Towers, Bloons, ...)
#   <rootfile>.json        the loose root files (textTable.json, ...) are
#                          included in btd6_all.json under their own key
#
# Structure: nested objects keyed by folder / file name (without .json),
# e.g. all["Towers"]["Adora"]["Adora 10"] is the parsed Towers/Adora/Adora 10.json

require 'fileutils'
require 'json'

repo = File.expand_path(ARGV[0] || abort('usage: merge_btd6_game_data.rb <repo_dir> [output_dir]'))
out  = File.expand_path(ARGV[1] || File.join(repo, '..', 'merged'))
FileUtils.mkdir_p(out)

def insert(tree, parts, value)
  parts[0...-1].each { |p| tree = (tree[p] ||= {}) }
  tree[parts.last] = value
end

all = {}
skipped = []
count = 0

Dir.glob('**/*.json', base: repo).sort.each do |rel|
  next if rel.start_with?('.git/')

  begin
    data = JSON.parse(File.read(File.join(repo, rel)))
  rescue JSON::ParserError => e
    skipped << "#{rel}: #{e.message[0, 80]}"
    next
  end
  parts = rel.sub(/\.json\z/, '').split('/')
  insert(all, parts, data)
  count += 1
end

File.write(File.join(out, 'btd6_all.json'), JSON.generate(all))
all.each do |key, value|
  next unless value.is_a?(Hash) && Dir.exist?(File.join(repo, key))

  File.write(File.join(out, "#{key}.json"), JSON.generate(value))
end

puts "Merged #{count} files (#{skipped.size} skipped) into #{out}"
skipped.each { |s| warn "skipped #{s}" }
Dir.children(out).sort.each do |f|
  puts format('  %-28s %8.1f MB', f, File.size(File.join(out, f)) / 1_048_576.0)
end
